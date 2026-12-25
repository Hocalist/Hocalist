-- Report live test payments separately from customer revenue. No changes to billing or wallets.
CREATE OR REPLACE VIEW hocalist.admin_finance_pilot_activity AS
WITH test_invoices AS (
  SELECT DISTINCT ON (r.stripe_account_id, r.stripe_object_id)
    r.user_id, r.handled_at, date_trunc('month',to_timestamp(r.stripe_created) AT TIME ZONE 'America/New_York')::date AS month
  FROM hocalist.stripe_live_billing_receipts r
  JOIN hocalist.stripe_live_billing_pilot p ON p.user_id=r.user_id AND p.reporting_pilot
  WHERE r.event_type='invoice.paid' AND r.handling_state='verified'
    AND r.stripe_created <= extract(epoch FROM now())
    AND NOT EXISTS (SELECT 1 FROM hocalist.admin_finance_stripe_invoices i
      WHERE i.account_id=r.stripe_account_id AND i.invoice_id=r.stripe_object_id)
  ORDER BY r.stripe_account_id,r.stripe_object_id,r.handled_at DESC
), payments AS (
  SELECT i.month, c.plan_code,
    CASE WHEN c.trial_days=0 THEN c.amount_minor END AS subscription,
    0::bigint AS deposit, true AS invoice
  FROM test_invoices i
  LEFT JOIN hocalist.stripe_live_subscription_snapshots s ON s.verified_at=i.handled_at
    AND s.membership_id IN (SELECT id FROM hocalist.memberships WHERE user_id=i.user_id)
  LEFT JOIN hocalist.stripe_live_billing_checkouts c ON c.id=s.checkout_id AND c.user_id=i.user_id
    AND c.kind='subscription' AND c.state='settled' AND c.finance_cohort='pilot'
    AND i.handled_at <= c.expires_at AND i.handled_at >= c.expires_at - interval '1 hour'
  UNION ALL
  SELECT date_trunc('month',p.verified_at AT TIME ZONE 'America/New_York')::date,
    NULL, 0, p.amount_minor, false
  FROM hocalist.stripe_live_credit_payments p
  JOIN hocalist.credit_batches b ON b.id=p.wallet_batch_id AND b.live_billing
  JOIN hocalist.stripe_live_billing_pilot a ON a.user_id=b.user_id AND a.reporting_pilot
  WHERE p.verified_at<=now() AND NOT EXISTS
    (SELECT 1 FROM hocalist.admin_finance_customer_checkouts() c WHERE c.id=p.checkout_id)
)
SELECT month, count(*) AS payment_count, count(*) FILTER (WHERE invoice) AS invoice_count,
  count(*) FILTER (WHERE invoice AND subscription IS NULL) AS unresolved,
  coalesce(sum(subscription),0) AS subscriptions, sum(deposit) AS deposits,
  coalesce(sum(subscription) FILTER (WHERE plan_code='pro'),0) AS pro,
  coalesce(sum(subscription) FILTER (WHERE plan_code='elite'),0) AS elite
FROM payments GROUP BY month;
REVOKE ALL ON hocalist.admin_finance_pilot_activity FROM PUBLIC, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION hocalist.admin_finance_overview()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE report jsonb; result jsonb; no_customer_payments boolean;
BEGIN
 PERFORM hocalist.admin_finance_assert_access();
 report:=hocalist.admin_finance_provider_overview();
 -- Only infer zero when the live records contain no customer subscription activity.
 -- A pending or unreconciled customer invoice must still leave the month incomplete.
 SELECT NOT EXISTS (SELECT 1 FROM hocalist.stripe_live_billing_checkouts
   WHERE finance_cohort='customer' AND kind='subscription')
   AND NOT EXISTS (SELECT 1 FROM hocalist.admin_finance_subscription_receipts)
 INTO no_customer_payments;
 SELECT jsonb_agg(
    m || jsonb_build_object('automaticLedger',true,
      'noCustomerSubscriptions',zero_month.confirmed,
      'testActivity',CASE WHEN a.payment_count IS NULL THEN NULL ELSE jsonb_build_object(
        'count',a.payment_count,'unresolved',a.unresolved,'subscriptions',a.subscriptions,
        'pro',a.pro,'elite',a.elite,'deposits',a.deposits,
        'stripeFees',CASE WHEN m->'totals'->'testPaymentCount'=to_jsonb(a.payment_count)
          THEN m->'totals'->'testStripeFees' END) END,
      'totals',((m->'totals') - 'testPaymentCount' - 'testStripeFees') || jsonb_build_object(
        'subscriptions',CASE WHEN zero_month.confirmed THEN 0 ELSE (m->'totals'->>'subscriptions')::bigint END,
        'targeting',coalesce(l.targeting,0),
        'confirmation',0,'refunds',coalesce(l.refunds,0),'rewardsEarned',coalesce(l.rewards_earned,0)),
      'rewardsPending',coalesce(l.rewards_pending,0),'rewardsRefunded',coalesce(l.rewards_refunded,0),
      'rewardsUnderReview',coalesce(l.rewards_under_review,0),
      'otherCohorts',coalesce((SELECT jsonb_object_agg(c.cohort,to_jsonb(c)-'month'-'cohort')
         FROM hocalist.finance_by_cohort c WHERE c.month=(m->>'month'||'-01')::date AND c.cohort<>'real'),'{}'::jsonb))
    ORDER BY m->>'month') INTO result
 FROM jsonb_array_elements(report->'months') m
 CROSS JOIN LATERAL (
   SELECT no_customer_payments AND NOT EXISTS (
     SELECT 1 FROM hocalist.stripe_live_billing_receipts r
     WHERE r.event_type='invoice.paid'
       AND to_char(to_timestamp(r.stripe_created) AT TIME ZONE 'America/New_York','YYYY-MM')=m->>'month'
       AND NOT EXISTS (SELECT 1 FROM hocalist.stripe_live_billing_pilot p
         WHERE p.user_id=r.user_id AND p.reporting_pilot)
   ) AS confirmed
 ) zero_month
 LEFT JOIN hocalist.admin_finance_pilot_activity a ON a.month=(m->>'month'||'-01')::date
 LEFT JOIN hocalist.finance_by_cohort l ON l.month=(m->>'month'||'-01')::date AND l.cohort='real';
 RETURN report||jsonb_build_object('months',result,'capturedAt',now());
END $function$;

CREATE OR REPLACE FUNCTION hocalist.admin_finance_save_month(p_month date, p_revision integer, p_totals jsonb, p_note text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  current_month date := date_trunc('month', now() AT TIME ZONE 'America/New_York')::date;
  current_revision integer;
  allowed text[] := ARRAY['subscriptions','targeting','confirmation','stripeFees','refunds','rewardsEarned','overhead'];
BEGIN
  PERFORM hocalist.admin_finance_assert_access();
  IF p_month IS NULL OR extract(day FROM p_month) <> 1 OR
     p_month < (current_month - interval '5 months')::date OR p_month > current_month OR
     p_revision IS NULL OR p_revision < 0 OR
     p_note IS NULL OR char_length(btrim(p_note)) NOT BETWEEN 1 AND 240 OR
     coalesce(jsonb_typeof(p_totals), '') <> 'object' OR NOT p_totals ?& allowed THEN
    RAISE EXCEPTION 'invalid_finance_month' USING ERRCODE='22023';
  END IF;
  IF EXISTS (
    SELECT 1 FROM jsonb_each(p_totals) AS entry(key, value)
    WHERE NOT (key = ANY(allowed) OR key IN ('testStripeFees','testPaymentCount'))
       OR (value <> 'null'::jsonb AND (
         jsonb_typeof(value) <> 'number' OR value::text !~ '^[0-9]{1,10}$'
       ))
  ) THEN
    RAISE EXCEPTION 'invalid_finance_totals' USING ERRCODE='22023';
  END IF;
  IF p_totals->'subscriptions' <> 'null'::jsonb THEN
    RAISE EXCEPTION 'finance_subscriptions_require_stripe' USING ERRCODE='22023';
  END IF;

  IF p_totals->>'testStripeFees' IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM hocalist.admin_finance_pilot_activity
    WHERE month=p_month AND to_jsonb(payment_count)=p_totals->'testPaymentCount'
  ) THEN
    RAISE EXCEPTION 'finance_test_payments_changed' USING ERRCODE='40001';
  END IF;
  PERFORM pg_advisory_xact_lock(439924, p_month - date '2000-01-01');
  SELECT coalesce(max(revision), 0) INTO current_revision
  FROM hocalist.admin_finance_month_entries WHERE month = p_month;
  IF current_revision <> p_revision THEN
    RAISE EXCEPTION 'finance_month_changed' USING ERRCODE='40001';
  END IF;
  INSERT INTO hocalist.admin_finance_month_entries(month, revision, totals, note, entered_by)
  VALUES (p_month, current_revision + 1, p_totals, btrim(p_note), auth.uid());
  RETURN jsonb_build_object('revision', current_revision + 1);
END;
$function$;
