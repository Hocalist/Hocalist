BEGIN;
SET LOCAL lock_timeout = '5s';

CREATE TABLE hocalist.admin_finance_charge_sources (
  account_id text NOT NULL,
  invoice_id text NOT NULL,
  charge_id text NOT NULL,
  intent_id text NOT NULL,
  PRIMARY KEY (account_id, invoice_id, charge_id),
  FOREIGN KEY (account_id, invoice_id)
    REFERENCES hocalist.admin_finance_subscription_receipts(account_id, invoice_id)
);
CREATE INDEX admin_finance_charge_sources_charge ON hocalist.admin_finance_charge_sources(account_id, charge_id);
CREATE TABLE hocalist.admin_finance_stripe_charge_costs (
  account_id text NOT NULL,
  charge_id text NOT NULL,
  observed_at timestamptz NOT NULL,
  complete boolean NOT NULL,
  items jsonb NOT NULL,
  PRIMARY KEY (account_id, charge_id)
);
ALTER TABLE hocalist.admin_finance_charge_sources ENABLE ROW LEVEL SECURITY;
ALTER TABLE hocalist.admin_finance_stripe_charge_costs ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON hocalist.admin_finance_charge_sources, hocalist.admin_finance_stripe_charge_costs
  FROM PUBLIC, anon, authenticated, service_role;

CREATE FUNCTION hocalist.admin_finance_customer_checkouts()
RETURNS TABLE (id uuid) LANGUAGE sql STABLE SET search_path='' AS $$
  SELECT c.id FROM hocalist.stripe_live_billing_checkouts c
  JOIN auth.users u ON u.id=c.user_id
  WHERE c.finance_cohort='customer' AND u.raw_app_meta_data->>'hocalist_reporting_cohort' IS DISTINCT FROM 'test'
    AND NOT EXISTS (SELECT 1 FROM hocalist.sandbox_reward_credits s WHERE s.buyer_id=u.id)
    AND NOT EXISTS (SELECT 1 FROM hocalist.withdrawal_requests w WHERE w.user_id=u.id AND w.provider='stripe_global_sandbox');
$$;

CREATE FUNCTION hocalist.admin_finance_link_charge_sources(p_account text, p_invoice text, p_sources jsonb)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
  IF jsonb_typeof(p_sources) IS DISTINCT FROM 'array' OR jsonb_array_length(p_sources) NOT BETWEEN 1 AND 100
    OR EXISTS (SELECT 1 FROM jsonb_array_elements(p_sources) AS source
      WHERE coalesce(source->>'charge','') !~ '^ch_[A-Za-z0-9]+$' OR coalesce(source->>'intent','') !~ '^pi_[A-Za-z0-9]+$')
    OR NOT EXISTS (
      SELECT 1 FROM hocalist.admin_finance_subscription_receipts r
      JOIN hocalist.admin_finance_stripe_invoices i USING(account_id,invoice_id)
      JOIN hocalist.admin_finance_customer_checkouts() c ON c.id=r.checkout_id
      WHERE r.account_id=p_account AND r.invoice_id=p_invoice AND i.customer_revenue_minor > 0
    ) THEN
    RAISE EXCEPTION 'invalid_charge_sources' USING ERRCODE='22023';
  END IF;
  INSERT INTO hocalist.admin_finance_charge_sources (account_id,invoice_id,charge_id,intent_id)
  SELECT p_account,p_invoice,source->>'charge',source->>'intent' FROM jsonb_array_elements(p_sources) AS source
  ON CONFLICT DO NOTHING;
  IF EXISTS (
    SELECT 1 FROM jsonb_array_elements(p_sources) AS source
    JOIN hocalist.admin_finance_charge_sources s ON s.account_id=p_account AND s.invoice_id=p_invoice
      AND s.charge_id=source->>'charge' WHERE s.intent_id IS DISTINCT FROM source->>'intent'
  ) THEN RAISE EXCEPTION 'charge_source_conflict' USING ERRCODE='23505'; END IF;
END;
$$;

CREATE FUNCTION hocalist.admin_finance_charge_costs(
  p_account text, p_charge text, p_intent text, p_hint uuid, p_observed_at timestamptz, p_items jsonb
) RETURNS text LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE
  eligible boolean;
BEGIN
  IF coalesce(p_account,'') !~ '^acct_[A-Za-z0-9]+$' OR coalesce(p_charge,'') !~ '^ch_[A-Za-z0-9]+$'
    OR coalesce(p_intent,'') !~ '^pi_[A-Za-z0-9]+$' OR p_observed_at IS NULL OR p_observed_at > now() + interval '5 minutes' THEN
    RAISE EXCEPTION 'invalid_charge_costs' USING ERRCODE='22023';
  END IF;

  SELECT EXISTS (
    SELECT 1 FROM hocalist.admin_finance_charge_sources s
    JOIN hocalist.admin_finance_subscription_receipts r USING(account_id,invoice_id)
    JOIN hocalist.admin_finance_customer_checkouts() c ON c.id=r.checkout_id
    WHERE s.account_id=p_account AND s.charge_id=p_charge AND s.intent_id=p_intent
  ) OR EXISTS (
    SELECT 1 FROM hocalist.stripe_live_credit_payments p
    JOIN hocalist.admin_finance_customer_checkouts() c ON c.id=p.checkout_id
    JOIN hocalist.credit_batches b ON b.id=p.wallet_batch_id AND b.live_billing
    WHERE p.charge_id=p_charge AND p.payment_intent_id=p_intent
  ) INTO eligible;
  IF NOT eligible THEN
    IF p_hint IS NULL THEN RETURN 'ignored'; END IF;
    IF EXISTS (
      SELECT 1 FROM hocalist.admin_finance_customer_checkouts() c
      JOIN hocalist.stripe_live_billing_checkouts checkout ON checkout.id=c.id
      WHERE c.id=p_hint AND checkout.kind='credit_deposit'
    ) THEN RETURN 'pending'; END IF;
    RETURN 'excluded';
  END IF;

  IF p_items IS NOT NULL THEN
    IF jsonb_typeof(p_items) IS DISTINCT FROM 'array' OR jsonb_array_length(p_items) NOT BETWEEN 1 AND 101
      OR EXISTS (SELECT 1 FROM jsonb_array_elements(p_items) AS item
        WHERE coalesce(item->>'id','') !~ '^txn_[A-Za-z0-9]+$' OR coalesce(item->>'created','') !~ '^[1-9][0-9]{0,9}$'
          OR coalesce(item->>'fee','') !~ '^-?[0-9]{1,12}$' OR coalesce(item->>'refund','') !~ '^[0-9]{1,12}$'
          OR (item->>'created')::bigint > extract(epoch FROM now()) + 300)
      OR (SELECT count(DISTINCT item->>'id') FROM jsonb_array_elements(p_items) AS item) <> jsonb_array_length(p_items) THEN
      RAISE EXCEPTION 'invalid_charge_costs' USING ERRCODE='22023';
    END IF;
  END IF;

  INSERT INTO hocalist.admin_finance_stripe_charge_costs AS existing(account_id,charge_id,observed_at,complete,items)
  VALUES(p_account,p_charge,p_observed_at,p_items IS NOT NULL,coalesce(p_items,'[]'::jsonb))
  ON CONFLICT (account_id,charge_id) DO UPDATE SET
    observed_at=excluded.observed_at, complete=excluded.complete,
    items=CASE WHEN excluded.complete THEN excluded.items ELSE existing.items END
  WHERE existing.observed_at <= excluded.observed_at;
  RETURN CASE WHEN p_items IS NULL THEN 'eligible' ELSE 'recorded' END;
END;
$$;

REVOKE ALL ON FUNCTION hocalist.admin_finance_customer_checkouts(),
  hocalist.admin_finance_link_charge_sources(text,text,jsonb),
  hocalist.admin_finance_charge_costs(text,text,text,uuid,timestamptz,jsonb)
  FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION hocalist.admin_finance_link_charge_sources(text,text,jsonb),
  hocalist.admin_finance_charge_costs(text,text,text,uuid,timestamptz,jsonb) TO service_role;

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
