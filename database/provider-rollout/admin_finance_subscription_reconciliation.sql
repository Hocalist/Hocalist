BEGIN;
SET LOCAL lock_timeout = '5s';

-- Existing and legacy writers create pilot checkouts. The future public
-- checkout issuer must explicitly supply customer at creation for eligible sales.
ALTER TABLE hocalist.stripe_live_billing_checkouts
  ADD COLUMN finance_cohort text NOT NULL DEFAULT 'pilot'
  CHECK (finance_cohort IN ('pilot', 'customer'));

CREATE TABLE hocalist.admin_finance_subscription_receipts (
  account_id text NOT NULL,
  invoice_id text NOT NULL,
  checkout_id uuid NOT NULL REFERENCES hocalist.stripe_live_billing_checkouts(id),
  paid_at bigint NOT NULL,
  paid_month date NOT NULL,
  PRIMARY KEY (account_id, invoice_id)
);
ALTER TABLE hocalist.admin_finance_subscription_receipts ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON hocalist.admin_finance_subscription_receipts FROM PUBLIC, anon, authenticated, service_role;

CREATE FUNCTION hocalist.admin_finance_reconcile_subscription(
  p_account text, p_invoice text, p_checkout uuid, p_membership uuid,
  p_customer text, p_paid_at bigint, p_amount_minor bigint
) RETURNS text LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE
  paid_month date;
  seen hocalist.admin_finance_subscription_receipts%ROWTYPE;
  recorded hocalist.admin_finance_stripe_invoices%ROWTYPE;
  cohort text;
  is_test boolean;
BEGIN
  IF p_account IS NULL OR p_account !~ '^acct_[A-Za-z0-9]+$'
    OR p_invoice IS NULL OR p_invoice !~ '^in_[A-Za-z0-9]+$'
    OR p_customer IS NULL OR p_customer !~ '^cus_[A-Za-z0-9]+$'
    OR p_checkout IS NULL OR p_membership IS NULL OR p_paid_at IS NULL OR p_paid_at <= 0
    OR p_paid_at > extract(epoch FROM now()) + 300
    OR p_amount_minor < 0 THEN
    RAISE EXCEPTION 'invalid_subscription_invoice' USING ERRCODE='22023';
  END IF;

  SELECT c.finance_cohort, (
    coalesce(u.raw_app_meta_data->>'hocalist_reporting_cohort' = 'test', false)
    OR EXISTS (SELECT 1 FROM hocalist.sandbox_reward_credits s WHERE s.buyer_id = u.id)
    OR EXISTS (SELECT 1 FROM hocalist.withdrawal_requests w WHERE w.user_id = u.id AND w.provider = 'stripe_global_sandbox')
  ) INTO cohort, is_test
  FROM hocalist.stripe_live_billing_checkouts c
  JOIN hocalist.stripe_live_billing_pilot p ON p.user_id = c.user_id AND p.stripe_customer_id = p_customer
  JOIN auth.users u ON u.id = c.user_id
  WHERE c.id = p_checkout AND c.membership_id = p_membership AND c.kind = 'subscription'
    AND c.stripe_session_id IS NOT NULL;
  IF NOT FOUND THEN RETURN 'unmatched'; END IF;
  IF cohort = 'pilot' OR is_test THEN RETURN 'excluded'; END IF;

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

REVOKE ALL ON FUNCTION hocalist.admin_finance_reconcile_subscription(text,text,uuid,uuid,text,bigint,bigint)
  FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION hocalist.admin_finance_reconcile_subscription(text,text,uuid,uuid,text,bigint,bigint)
  TO service_role;

CREATE OR REPLACE FUNCTION hocalist.admin_finance_overview()
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
DECLARE
  result jsonb;
BEGIN
  PERFORM hocalist.admin_finance_assert_access();
  WITH bounds AS (
    SELECT date_trunc('month', now() AT TIME ZONE 'America/New_York')::date AS current_month
  ), months AS (
    SELECT (current_month + n * interval '1 month')::date AS month
    FROM bounds CROSS JOIN generate_series(-5, 0) AS s(n)
  ), test_accounts AS (
    SELECT user_id FROM hocalist.stripe_live_billing_pilot
    UNION SELECT buyer_id FROM hocalist.sandbox_reward_credits
    UNION SELECT user_id FROM hocalist.withdrawal_requests WHERE provider = 'stripe_global_sandbox'
  ), accounts AS (
    SELECT u.id, CASE
      WHEN t.user_id IS NOT NULL OR u.raw_app_meta_data->>'hocalist_reporting_cohort' = 'test' THEN 'test'
      WHEN u.raw_app_meta_data->>'hocalist_reporting_cohort' = 'real' THEN 'real'
      ELSE 'unclassified' END AS cohort
    FROM auth.users u LEFT JOIN test_accounts t ON t.user_id = u.id
  ), events AS (
    SELECT 'requests' AS kind, created_at AS occurred_at, buyer_user_id AS buyer_id, NULL::uuid AS seller_id
    FROM hocalist.requests
    UNION ALL SELECT 'offers', created_at, buyer_user_id, seller_user_id FROM hocalist.offers
    UNION ALL SELECT 'confirmations', confirmed_at, buyer_user_id, seller_user_id FROM hocalist.sale_confirmations
  ), activity_counts AS (
    SELECT date_trunc('month', e.occurred_at AT TIME ZONE 'America/New_York')::date AS month,
      e.kind, CASE WHEN b.cohort = 'test' OR s.cohort = 'test' THEN 'test'
        WHEN b.cohort = 'real' AND (e.kind = 'requests' OR s.cohort = 'real') THEN 'real'
        ELSE 'unclassified' END AS cohort, count(*) AS total
    FROM events e
    LEFT JOIN accounts b ON b.id = e.buyer_id
    LEFT JOIN accounts s ON s.id = e.seller_id
    WHERE e.occurred_at >= (SELECT min(month)::timestamp AT TIME ZONE 'America/New_York' FROM months)
      AND e.occurred_at <= now()
    GROUP BY 1,2,3
  ), activity_by_cohort AS (
    SELECT m.month, c.cohort, jsonb_object_agg(k.kind, coalesce(a.total, 0)) AS totals
    FROM months m CROSS JOIN (VALUES ('real'), ('test'), ('unclassified')) c(cohort)
    CROSS JOIN (VALUES ('requests'), ('offers'), ('confirmations')) k(kind)
    LEFT JOIN activity_counts a ON (a.month, a.cohort, a.kind) = (m.month, c.cohort, k.kind)
    GROUP BY 1,2
  ), activity AS (
    SELECT month, jsonb_object_agg(cohort, totals) AS cohorts FROM activity_by_cohort GROUP BY month
  ), deposits AS (
    SELECT date_trunc('month', p.verified_at AT TIME ZONE 'America/New_York')::date AS month,
      sum(p.amount_minor) FILTER (WHERE pilot.user_id IS NULL) AS customer_minor,
      sum(p.amount_minor) FILTER (WHERE pilot.user_id IS NOT NULL) AS pilot_minor
    FROM hocalist.stripe_live_credit_payments p
    JOIN hocalist.credit_batches b ON b.id = p.wallet_batch_id AND b.live_billing
    LEFT JOIN hocalist.stripe_live_billing_pilot pilot ON pilot.user_id = b.user_id
    WHERE p.verified_at >= (SELECT min(month)::timestamp AT TIME ZONE 'America/New_York' FROM months)
      AND p.verified_at <= now()
    GROUP BY 1
  ), payouts AS (
    SELECT date_trunc('month', paid.paid_at AT TIME ZONE 'America/New_York')::date AS month,
      count(*) AS payout_count, count(DISTINCT w.user_id) AS paid_buyers,
      sum(w.net_minor) AS paid_net, sum(w.fee_minor) AS deductions
    FROM hocalist.withdrawal_requests w
    JOIN LATERAL (
      SELECT min(e.created_at) AS paid_at FROM hocalist.withdrawal_events e
      WHERE e.withdrawal_id = w.id AND e.event = 'paid'
    ) paid ON true
    WHERE w.status = 'paid' AND w.provider = 'stripe_global_live'
      AND NOT EXISTS (SELECT 1 FROM accounts a WHERE a.id = w.user_id AND a.cohort = 'test')
      AND paid.paid_at >= (SELECT min(month)::timestamp AT TIME ZONE 'America/New_York' FROM months)
      AND paid.paid_at <= now()
    GROUP BY 1
  ), legacy_observed AS (
    SELECT receipt.stripe_account_id AS account_id, receipt.stripe_object_id AS invoice_id,
      date_trunc('month', to_timestamp(min(receipt.stripe_created)) AT TIME ZONE 'America/New_York')::date AS month,
      bool_or(receipt.handling_state = 'verified') AS verified,
      coalesce(bool_or(a.cohort = 'test'), false) AS test
    FROM hocalist.stripe_live_billing_receipts receipt
    LEFT JOIN accounts a ON a.id = receipt.user_id
    WHERE receipt.event_type = 'invoice.paid' AND left(receipt.stripe_object_id, 3) = 'in_'
      AND receipt.stripe_created <= extract(epoch FROM now())
    GROUP BY 1,2
  ), observed_invoices AS (
    SELECT r.account_id, r.invoice_id, r.paid_month AS month, true AS verified, false AS test
    FROM hocalist.admin_finance_subscription_receipts r
    UNION ALL
    SELECT i.account_id, i.invoice_id, i.month, i.verified, i.test
    FROM legacy_observed i
    WHERE NOT EXISTS (SELECT 1 FROM hocalist.admin_finance_subscription_receipts r
      WHERE (r.account_id, r.invoice_id) = (i.account_id, i.invoice_id))
    AND (NOT i.test OR EXISTS (SELECT 1 FROM hocalist.admin_finance_stripe_invoices r
      WHERE (r.account_id, r.invoice_id) = (i.account_id, i.invoice_id)))
  ), subscriptions AS (
    SELECT coalesce(r.paid_month, i.month) AS month,
      CASE WHEN bool_and(i.verified AND r.invoice_id IS NOT NULL)
        THEN sum(CASE WHEN i.test THEN 0 ELSE r.customer_revenue_minor END) END AS amount
    FROM observed_invoices i LEFT JOIN hocalist.admin_finance_stripe_invoices r USING (account_id, invoice_id)
    GROUP BY 1
  )
  SELECT jsonb_build_object(
    'capturedAt', now(),
    'months', jsonb_agg(jsonb_build_object(
      'month', to_char(m.month, 'YYYY-MM'), 'deposits', coalesce(d.customer_minor, 0),
      'excludedPilotDeposits', coalesce(d.pilot_minor, 0),
      'paidNet', coalesce(p.paid_net, 0), 'paidBuyers', coalesce(p.paid_buyers, 0),
      'payoutCount', coalesce(p.payout_count, 0), 'payoutDeductions', coalesce(p.deductions, 0),
      'activity', a.cohorts, 'revision', coalesce(entry.revision, 0), 'note', entry.note,
      'totals', jsonb_build_object('targeting', null, 'confirmation', null, 'stripeFees', null,
        'refunds', null, 'rewardsEarned', null, 'overhead', null) ||
        coalesce(entry.totals, '{}'::jsonb) || jsonb_build_object('subscriptions', s.amount),
      'subscriptionReconciled', s.amount IS NOT NULL
    ) ORDER BY m.month),
    'processingGross', (SELECT coalesce(sum(w.amount_minor), 0) FROM hocalist.withdrawal_requests w
      WHERE w.provider = 'stripe_global_live' AND w.status = 'processing'
        AND NOT EXISTS (SELECT 1 FROM accounts a WHERE a.id = w.user_id AND a.cohort = 'test')),
    'sandboxPaidPayouts', (SELECT count(*) FROM hocalist.withdrawal_requests
      WHERE provider = 'stripe_global_sandbox' AND status = 'paid')
  ) INTO result
  FROM months m LEFT JOIN deposits d USING (month) LEFT JOIN payouts p USING (month)
  LEFT JOIN activity a USING (month) LEFT JOIN subscriptions s USING (month)
  LEFT JOIN LATERAL (
    SELECT x.revision, x.totals, x.note FROM hocalist.admin_finance_month_entries x
    WHERE x.month = m.month ORDER BY x.revision DESC LIMIT 1
  ) entry ON true;

  RETURN result;
END;
$$;

NOTIFY pgrst, 'reload schema';
COMMIT;
