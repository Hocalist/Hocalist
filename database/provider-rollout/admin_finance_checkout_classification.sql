BEGIN;
SET LOCAL lock_timeout = '5s';

-- Everyone provisioned before this rollout belonged to the pilot. New access
-- rows are eligible for customer reporting only after the account is marked real.
ALTER TABLE hocalist.stripe_live_billing_pilot
  ADD COLUMN reporting_pilot boolean NOT NULL DEFAULT true;
ALTER TABLE hocalist.stripe_live_billing_pilot
  ALTER COLUMN reporting_pilot SET DEFAULT false;

CREATE FUNCTION hocalist.admin_finance_classify_checkout()
RETURNS trigger LANGUAGE plpgsql SET search_path='' AS $$
BEGIN
  NEW.finance_cohort := CASE WHEN EXISTS (
    SELECT 1
    FROM hocalist.stripe_live_billing_pilot p
    JOIN auth.users u ON u.id=p.user_id
    WHERE p.user_id=NEW.user_id AND NOT p.reporting_pilot
      AND u.raw_app_meta_data->>'hocalist_reporting_cohort' = 'real'
      AND NOT EXISTS (SELECT 1 FROM hocalist.sandbox_reward_credits s WHERE s.buyer_id=u.id)
      AND NOT EXISTS (SELECT 1 FROM hocalist.withdrawal_requests w
        WHERE w.user_id=u.id AND w.provider='stripe_global_sandbox')
  ) THEN 'customer' ELSE 'pilot' END;
  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION hocalist.admin_finance_classify_checkout()
  FROM PUBLIC, anon, authenticated, service_role;
CREATE TRIGGER admin_finance_classify_checkout
  BEFORE INSERT ON hocalist.stripe_live_billing_checkouts
  FOR EACH ROW EXECUTE FUNCTION hocalist.admin_finance_classify_checkout();

CREATE OR REPLACE FUNCTION hocalist.admin_reporting_cohort(
  p_membership uuid, p_cohort text DEFAULT NULL, p_expected integer DEFAULT NULL, p_reason text DEFAULT NULL
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE
  target uuid;
  current_cohort text;
  revision integer;
  locked boolean;
BEGIN
  PERFORM hocalist.admin_finance_assert_access();
  SELECT m.user_id INTO target FROM hocalist.memberships m WHERE m.id = p_membership;
  IF target IS NULL THEN RAISE EXCEPTION 'reporting_account_missing' USING ERRCODE='22023'; END IF;
  IF p_cohort IS NOT NULL THEN
    IF p_cohort NOT IN ('real','test','unclassified') OR p_expected IS NULL OR p_expected < 0
       OR char_length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 240 THEN
      RAISE EXCEPTION 'invalid_reporting_cohort' USING ERRCODE='22023';
    END IF;
    PERFORM 1 FROM auth.users u WHERE u.id = target FOR UPDATE;
  END IF;

  SELECT CASE u.raw_app_meta_data->>'hocalist_reporting_cohort'
      WHEN 'real' THEN 'real' WHEN 'test' THEN 'test' ELSE 'unclassified' END
    INTO current_cohort FROM auth.users u WHERE u.id = target;
  IF NOT FOUND THEN RAISE EXCEPTION 'reporting_account_missing' USING ERRCODE='22023'; END IF;
  SELECT coalesce(max(h.revision), 0) INTO revision FROM hocalist.admin_reporting_cohort_history h WHERE h.user_id=target;
  SELECT EXISTS (SELECT 1 FROM hocalist.stripe_live_billing_pilot p WHERE p.user_id=target AND p.reporting_pilot)
    OR EXISTS (SELECT 1 FROM hocalist.sandbox_reward_credits s WHERE s.buyer_id=target)
    OR EXISTS (SELECT 1 FROM hocalist.withdrawal_requests w WHERE w.user_id=target AND w.provider='stripe_global_sandbox')
    INTO locked;

  IF p_cohort IS NULL THEN
    RETURN jsonb_build_object('cohort', CASE WHEN locked THEN 'test' ELSE current_cohort END, 'revision', revision, 'locked', locked);
  END IF;
  IF locked THEN RAISE EXCEPTION 'reporting_test_account_locked' USING ERRCODE='42501'; END IF;
  IF p_expected <> revision THEN RAISE EXCEPTION 'reporting_cohort_changed' USING ERRCODE='40001'; END IF;
  IF p_cohort <> current_cohort THEN
    UPDATE auth.users u SET raw_app_meta_data = CASE WHEN p_cohort='unclassified'
      THEN coalesce(u.raw_app_meta_data,'{}'::jsonb) - 'hocalist_reporting_cohort'
      ELSE jsonb_set(coalesce(u.raw_app_meta_data,'{}'::jsonb), '{hocalist_reporting_cohort}', to_jsonb(p_cohort)) END
      WHERE u.id=target;
    revision := revision + 1;
    INSERT INTO hocalist.admin_reporting_cohort_history(user_id,revision,previous_cohort,cohort,reason,actor_id)
    VALUES(target,revision,current_cohort,p_cohort,btrim(p_reason),auth.uid());
  END IF;
  RETURN jsonb_build_object('cohort',p_cohort,'revision',revision,'locked',false);
END;
$$;

CREATE OR REPLACE FUNCTION hocalist.admin_finance_customer_checkouts()
RETURNS TABLE (id uuid) LANGUAGE sql STABLE SET search_path='' AS $$
  SELECT c.id FROM hocalist.stripe_live_billing_checkouts c
  JOIN auth.users u ON u.id=c.user_id
  WHERE c.finance_cohort='customer' AND u.raw_app_meta_data->>'hocalist_reporting_cohort' = 'real'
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
  matched_checkout uuid;
BEGIN
  IF p_account IS NULL OR p_account !~ '^acct_[A-Za-z0-9]+$'
    OR p_invoice IS NULL OR p_invoice !~ '^in_[A-Za-z0-9]+$'
    OR p_customer IS NULL OR p_customer !~ '^cus_[A-Za-z0-9]+$'
    OR p_checkout IS NULL OR p_membership IS NULL OR p_paid_at IS NULL OR p_paid_at <= 0
    OR p_paid_at > extract(epoch FROM now()) + 300
    OR p_amount_minor < 0 THEN
    RAISE EXCEPTION 'invalid_subscription_invoice' USING ERRCODE='22023';
  END IF;

  SELECT c.id INTO matched_checkout
  FROM hocalist.stripe_live_billing_checkouts c
  JOIN hocalist.stripe_live_billing_pilot p ON p.user_id = c.user_id AND p.stripe_customer_id = p_customer
  WHERE c.id = p_checkout AND c.membership_id = p_membership AND c.kind = 'subscription'
    AND c.stripe_session_id IS NOT NULL;
  IF NOT FOUND THEN RETURN 'unmatched'; END IF;
  IF NOT EXISTS (SELECT 1 FROM hocalist.admin_finance_customer_checkouts() c WHERE c.id=matched_checkout)
    THEN RETURN 'excluded'; END IF;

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
    SELECT user_id FROM hocalist.stripe_live_billing_pilot WHERE reporting_pilot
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
      sum(p.amount_minor) FILTER (WHERE eligible.id IS NOT NULL) AS customer_minor,
      sum(p.amount_minor) FILTER (WHERE eligible.id IS NULL AND pilot.user_id IS NOT NULL) AS pilot_minor
    FROM hocalist.stripe_live_credit_payments p
    JOIN hocalist.credit_batches b ON b.id = p.wallet_batch_id AND b.live_billing
    LEFT JOIN hocalist.admin_finance_customer_checkouts() eligible ON eligible.id=p.checkout_id
    LEFT JOIN hocalist.stripe_live_billing_pilot pilot ON pilot.user_id=b.user_id AND pilot.reporting_pilot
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
      NOT coalesce(bool_and(a.cohort = 'real'), false) AS test
    FROM hocalist.stripe_live_billing_receipts receipt
    LEFT JOIN accounts a ON a.id = receipt.user_id
    WHERE receipt.event_type = 'invoice.paid' AND left(receipt.stripe_object_id, 3) = 'in_'
      AND receipt.stripe_created <= extract(epoch FROM now())
    GROUP BY 1,2
  ), observed_invoices AS (
    SELECT r.account_id, r.invoice_id, r.paid_month AS month, true AS verified, false AS test
    FROM hocalist.admin_finance_subscription_receipts r
    JOIN hocalist.admin_finance_customer_checkouts() c ON c.id=r.checkout_id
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
  ), eligible_invoices AS (
    SELECT r.account_id,r.invoice_id,r.paid_month
    FROM hocalist.admin_finance_subscription_receipts r
    JOIN hocalist.admin_finance_customer_checkouts() c ON c.id=r.checkout_id
    LEFT JOIN hocalist.admin_finance_stripe_invoices i USING(account_id,invoice_id)
    WHERE i.customer_revenue_minor > 0 OR i.invoice_id IS NULL
  ), eligible_charges AS (
    SELECT s.charge_id, i.paid_month, false AS credit_deposit
    FROM eligible_invoices i JOIN hocalist.admin_finance_charge_sources s USING(account_id,invoice_id)
    UNION
    SELECT p.charge_id, date_trunc('month',p.verified_at AT TIME ZONE 'America/New_York')::date, true
    FROM hocalist.stripe_live_credit_payments p
    JOIN hocalist.admin_finance_customer_checkouts() c ON c.id=p.checkout_id
    JOIN hocalist.credit_batches b ON b.id=p.wallet_batch_id AND b.live_billing
  ), pending_cost_months AS (
    SELECT i.paid_month AS month FROM eligible_invoices i WHERE NOT EXISTS (
      SELECT 1 FROM hocalist.admin_finance_charge_sources s WHERE (s.account_id,s.invoice_id)=(i.account_id,i.invoice_id))
    UNION
    SELECT e.paid_month FROM eligible_charges e WHERE NOT EXISTS (
      SELECT 1 FROM hocalist.admin_finance_stripe_charge_costs c WHERE c.charge_id=e.charge_id AND c.complete)
    UNION
    SELECT date_trunc('month',c.observed_at AT TIME ZONE 'America/New_York')::date
    FROM hocalist.admin_finance_stripe_charge_costs c WHERE NOT c.complete AND EXISTS (
      SELECT 1 FROM eligible_charges e WHERE e.charge_id=c.charge_id)
  ), unique_cost_items AS (
    SELECT DISTINCT ON (c.account_id,item->>'id') item, EXISTS (
      SELECT 1 FROM eligible_charges e WHERE e.charge_id=c.charge_id AND e.credit_deposit
    ) AS credit_deposit
    FROM hocalist.admin_finance_stripe_charge_costs c CROSS JOIN LATERAL jsonb_array_elements(c.items) AS item
    WHERE EXISTS (SELECT 1 FROM eligible_charges e WHERE e.charge_id=c.charge_id)
    ORDER BY c.account_id,item->>'id',c.observed_at DESC
  ), stripe_cost_totals AS (
    SELECT date_trunc('month',to_timestamp((item->>'created')::bigint) AT TIME ZONE 'America/New_York')::date AS month,
      sum((item->>'fee')::bigint) AS fees,
      sum((item->>'refund')::bigint) FILTER (WHERE NOT credit_deposit) AS refunds,
      sum((item->>'refund')::bigint) FILTER (WHERE credit_deposit) AS credit_refunds
    FROM unique_cost_items GROUP BY 1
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
        coalesce(entry.totals, '{}'::jsonb) || jsonb_build_object('subscriptions', s.amount,
        'stripeFees', CASE WHEN pending.month IS NULL THEN coalesce(cost.fees,0) END),
      'subscriptionReconciled', s.amount IS NOT NULL,
      'stripeRefunds', CASE WHEN pending.month IS NULL THEN coalesce(cost.refunds,0) END,
      'stripeCreditRefunds', CASE WHEN pending.month IS NULL THEN coalesce(cost.credit_refunds,0) END
    ) ORDER BY m.month),
    'processingGross', (SELECT coalesce(sum(w.amount_minor), 0) FROM hocalist.withdrawal_requests w
      WHERE w.provider = 'stripe_global_live' AND w.status = 'processing'
        AND NOT EXISTS (SELECT 1 FROM accounts a WHERE a.id = w.user_id AND a.cohort = 'test')),
    'sandboxPaidPayouts', (SELECT count(*) FROM hocalist.withdrawal_requests
      WHERE provider = 'stripe_global_sandbox' AND status = 'paid')
  ) INTO result
  FROM months m LEFT JOIN deposits d USING (month) LEFT JOIN payouts p USING (month)
  LEFT JOIN activity a USING (month) LEFT JOIN subscriptions s USING (month)
  LEFT JOIN pending_cost_months pending USING(month) LEFT JOIN stripe_cost_totals cost USING(month)
  LEFT JOIN LATERAL (
    SELECT x.revision, x.totals, x.note FROM hocalist.admin_finance_month_entries x
    WHERE x.month = m.month ORDER BY x.revision DESC LIMIT 1
  ) entry ON true;

  RETURN result;
END;
$$;

NOTIFY pgrst, 'reload schema';
COMMIT;
