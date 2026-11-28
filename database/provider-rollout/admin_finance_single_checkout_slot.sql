BEGIN;
SET LOCAL lock_timeout = '5s';

ALTER TABLE hocalist.stripe_live_billing_pilot
  ADD COLUMN checkout_paused boolean NOT NULL DEFAULT false;

CREATE TABLE hocalist.admin_finance_first_invoice_approvals (
  user_id uuid PRIMARY KEY REFERENCES hocalist.stripe_live_billing_pilot(user_id),
  approved_at timestamptz NOT NULL DEFAULT now(),
  account_id text,
  invoice_id text,
  checkout_id uuid REFERENCES hocalist.stripe_live_billing_checkouts(id),
  CHECK ((account_id IS NULL) = (invoice_id IS NULL) AND (invoice_id IS NULL) = (checkout_id IS NULL))
);
ALTER TABLE hocalist.admin_finance_first_invoice_approvals ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON hocalist.admin_finance_first_invoice_approvals FROM PUBLIC, anon, authenticated, service_role;

CREATE FUNCTION hocalist.stripe_live_checkout_paused(p_user uuid)
RETURNS boolean LANGUAGE sql STABLE SET search_path='' AS $$
  SELECT coalesce((SELECT p.checkout_paused FROM hocalist.stripe_live_billing_pilot p WHERE p.user_id=p_user), true);
$$;
REVOKE ALL ON FUNCTION hocalist.stripe_live_checkout_paused(uuid) FROM PUBLIC, anon, authenticated, service_role;

-- Leave existing enrollment, wallet access, and subscription servicing in place.
DO $patch$
DECLARE
  body text;
  marker text;
BEGIN
  body := pg_get_functiondef('hocalist.stripe_live_begin_checkout(uuid,uuid,text,text,bigint,uuid)'::regprocedure);
  marker := 'access := hocalist.stripe_live_pilot_access(p_user);';
  IF strpos(body, marker) = 0 OR strpos(body, 'FOR UPDATE;') = 0 THEN
    RAISE EXCEPTION 'live checkout access source drift';
  END IF;
  EXECUTE replace(body, marker, marker || $guard$
  IF hocalist.stripe_live_checkout_paused(p_user) THEN RAISE EXCEPTION 'billing_access_denied'; END IF;$guard$);

  body := pg_get_functiondef('hocalist.stripe_live_seller_status()'::regprocedure);
  marker := 'hocalist.live_billing_marketplace_enabled(actor) AND hocalist.live_billing_wallet_available(actor)';
  IF (length(body) - length(replace(body, marker, ''))) <> 2 * length(marker) THEN
    RAISE EXCEPTION 'live checkout status source drift';
  END IF;
  EXECUTE replace(body, marker, marker || ' AND NOT hocalist.stripe_live_checkout_paused(actor)');
END;
$patch$;

CREATE OR REPLACE FUNCTION hocalist.admin_finance_customer_checkouts()
RETURNS TABLE (id uuid) LANGUAGE sql STABLE SET search_path='' AS $$
  SELECT c.id
  FROM hocalist.stripe_live_billing_checkouts c
  JOIN auth.users u ON u.id=c.user_id
  WHERE (
      (c.finance_cohort='customer' AND u.raw_app_meta_data->>'hocalist_reporting_cohort' = 'real')
      OR EXISTS (
        SELECT 1 FROM hocalist.admin_finance_first_invoice_approvals a
        WHERE a.user_id=c.user_id AND a.checkout_id=c.id
      )
    )
    AND u.raw_app_meta_data->>'hocalist_reporting_cohort' IS DISTINCT FROM 'test'
    AND NOT EXISTS (SELECT 1 FROM hocalist.sandbox_reward_credits s WHERE s.buyer_id=u.id)
    AND NOT EXISTS (SELECT 1 FROM hocalist.withdrawal_requests w WHERE w.user_id=u.id AND w.provider='stripe_global_sandbox');
$$;

CREATE OR REPLACE FUNCTION hocalist.admin_finance_reconcile_subscription(
  p_account text, p_invoice text, p_checkout uuid, p_membership uuid,
  p_customer text, p_paid_at bigint, p_amount_minor bigint
) RETURNS text LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE
  paid_month date;
  seen hocalist.admin_finance_subscription_receipts%ROWTYPE;
  recorded hocalist.admin_finance_stripe_invoices%ROWTYPE;
  billing_user uuid;
  checkout_cohort text;
  approval hocalist.admin_finance_first_invoice_approvals%ROWTYPE;
BEGIN
  IF p_account IS NULL OR p_account !~ '^acct_[A-Za-z0-9]+$'
    OR p_invoice IS NULL OR p_invoice !~ '^in_[A-Za-z0-9]+$'
    OR p_customer IS NULL OR p_customer !~ '^cus_[A-Za-z0-9]+$'
    OR p_checkout IS NULL OR p_membership IS NULL OR p_paid_at IS NULL OR p_paid_at <= 0
    OR p_paid_at > extract(epoch FROM now()) + 300
    OR p_amount_minor < 0 THEN
    RAISE EXCEPTION 'invalid_subscription_invoice' USING ERRCODE='22023';
  END IF;

  SELECT c.user_id, c.finance_cohort INTO billing_user, checkout_cohort
  FROM hocalist.stripe_live_billing_checkouts c
  JOIN hocalist.stripe_live_billing_pilot p ON p.user_id = c.user_id AND p.stripe_customer_id = p_customer
  WHERE c.id = p_checkout AND c.membership_id = p_membership AND c.kind = 'subscription'
    AND c.stripe_session_id IS NOT NULL;
  IF NOT FOUND THEN RETURN 'unmatched'; END IF;
  IF checkout_cohort <> 'customer' OR NOT EXISTS (
    SELECT 1 FROM hocalist.admin_finance_customer_checkouts() c WHERE c.id=p_checkout
  ) THEN
    SELECT a.* INTO approval
    FROM hocalist.admin_finance_first_invoice_approvals a
    JOIN hocalist.stripe_live_billing_pilot p ON p.user_id=a.user_id AND NOT p.reporting_pilot
    JOIN auth.users u ON u.id=a.user_id
    WHERE a.user_id=billing_user AND p_paid_at >= floor(extract(epoch FROM a.approved_at))
      AND u.raw_app_meta_data->>'hocalist_reporting_cohort' IS DISTINCT FROM 'test'
      AND NOT EXISTS (SELECT 1 FROM hocalist.sandbox_reward_credits s WHERE s.buyer_id=u.id)
      AND NOT EXISTS (SELECT 1 FROM hocalist.withdrawal_requests w WHERE w.user_id=u.id AND w.provider='stripe_global_sandbox')
    FOR UPDATE OF a;
    IF NOT FOUND THEN RETURN 'excluded'; END IF;
    IF approval.invoice_id IS NOT NULL THEN
      IF (approval.account_id, approval.invoice_id, approval.checkout_id) IS DISTINCT FROM
         (p_account, p_invoice, p_checkout) THEN RETURN 'excluded'; END IF;
    ELSE
      IF p_amount_minor IS NULL THEN RETURN 'pending'; END IF;
      IF p_amount_minor = 0 THEN RETURN 'excluded'; END IF;
      UPDATE hocalist.admin_finance_first_invoice_approvals
      SET account_id=p_account, invoice_id=p_invoice, checkout_id=p_checkout WHERE user_id=billing_user;
    END IF;
  END IF;

  paid_month := date_trunc('month', to_timestamp(p_paid_at) AT TIME ZONE 'America/New_York')::date;
  INSERT INTO hocalist.admin_finance_subscription_receipts(account_id, invoice_id, checkout_id, paid_at, paid_month)
  VALUES (p_account, p_invoice, p_checkout, p_paid_at, paid_month)
  ON CONFLICT (account_id, invoice_id) DO NOTHING;
  SELECT r.* INTO STRICT seen FROM hocalist.admin_finance_subscription_receipts r
    WHERE r.account_id = p_account AND r.invoice_id = p_invoice FOR UPDATE;
  IF seen.checkout_id <> p_checkout OR seen.paid_at <> p_paid_at THEN
    RAISE EXCEPTION 'subscription_invoice_conflict' USING ERRCODE='23505';
  END IF;

  IF p_amount_minor IS NOT NULL THEN
    INSERT INTO hocalist.admin_finance_stripe_invoices(account_id, invoice_id, paid_month, customer_revenue_minor)
    VALUES (p_account, p_invoice, paid_month, p_amount_minor)
    ON CONFLICT (account_id, invoice_id) DO NOTHING;
  END IF;
  SELECT r.* INTO recorded FROM hocalist.admin_finance_stripe_invoices r
    WHERE r.account_id = p_account AND r.invoice_id = p_invoice;
  IF NOT FOUND THEN RETURN 'pending'; END IF;
  IF recorded.paid_month <> paid_month OR
    (p_amount_minor IS NOT NULL AND recorded.customer_revenue_minor <> p_amount_minor) THEN
    RAISE EXCEPTION 'subscription_invoice_conflict' USING ERRCODE='23505';
  END IF;
  RETURN 'reconciled';
END;
$$;

NOTIFY pgrst, 'reload schema';
COMMIT;
