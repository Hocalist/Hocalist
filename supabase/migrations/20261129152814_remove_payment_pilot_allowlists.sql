SET LOCAL lock_timeout = '5s';

CREATE OR REPLACE FUNCTION hocalist.stripe_live_enroll_eligible_seller(p_user uuid)
RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
  launched_at timestamptz;
BEGIN
  SELECT enabled_at INTO launched_at FROM hocalist.stripe_live_seller_rollout WHERE singleton;
  IF launched_at IS NULL OR launched_at > now() OR p_user IS NULL THEN RETURN; END IF;

  PERFORM 1 FROM hocalist.profiles WHERE id=p_user FOR UPDATE;
  IF NOT FOUND THEN RETURN; END IF;

  IF NOT EXISTS (
    SELECT 1 FROM auth.users u WHERE u.id=p_user
      AND (u.raw_app_meta_data->>'hocalist_reporting_cohort') IS DISTINCT FROM 'test'
      AND EXISTS (SELECT 1 FROM hocalist.memberships m WHERE m.user_id=u.id AND m.role='seller' AND m.status='active')
      AND NOT EXISTS (SELECT 1 FROM hocalist.memberships m WHERE m.user_id=u.id AND m.status IN ('restricted','disabled'))
      AND NOT EXISTS (SELECT 1 FROM hocalist.sandbox_reward_credits s WHERE s.buyer_id=u.id)
      AND NOT EXISTS (SELECT 1 FROM hocalist.withdrawal_requests w WHERE w.user_id=u.id AND w.provider='stripe_global_sandbox')
      AND NOT EXISTS (SELECT 1 FROM hocalist.credit_batches b WHERE b.user_id=u.id AND b.live_billing IS DISTINCT FROM true)
      AND NOT EXISTS (SELECT 1 FROM hocalist.stripe_test_customers c JOIN hocalist.memberships m ON m.id=c.membership_id WHERE m.user_id=u.id)
  ) THEN RETURN; END IF;

  -- Preserve historical reporting classifications for prelaunch accounts.
  UPDATE auth.users
  SET raw_app_meta_data=jsonb_set(coalesce(raw_app_meta_data,'{}'::jsonb), '{hocalist_reporting_cohort}', '"real"'::jsonb)
  WHERE id=p_user AND created_at >= launched_at AND raw_app_meta_data->>'hocalist_reporting_cohort' IS NULL;

  INSERT INTO hocalist.stripe_live_billing_pilot(user_id,enabled,marketplace_enabled,reporting_pilot)
  VALUES (p_user,true,true,false)
  ON CONFLICT (user_id) DO NOTHING;
END;
$function$;

-- The request switch remains separate from the exact-withdrawal approval used
-- by the payout worker. Sandbox rewards keep their existing test path.
CREATE OR REPLACE FUNCTION hocalist.stripe_live_reward_pilot_access(p_user uuid)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $function$
  SELECT jsonb_build_object('enabled',
    (EXISTS (SELECT 1 FROM hocalist.stripe_live_reward_pilot WHERE buyer_id=p_user)
      OR EXISTS (SELECT 1 FROM hocalist.withdrawal_policy WHERE singleton AND live_pilot_requests_enabled))
    AND EXISTS (SELECT 1 FROM auth.users u WHERE id=p_user
      AND (u.raw_app_meta_data->>'hocalist_reporting_cohort') IS DISTINCT FROM 'test')
    AND NOT EXISTS (SELECT 1 FROM hocalist.sandbox_reward_credits WHERE buyer_id=p_user)
    AND NOT EXISTS (SELECT 1 FROM hocalist.withdrawal_requests WHERE user_id=p_user AND provider='stripe_global_sandbox')
    AND EXISTS (SELECT 1 FROM hocalist.memberships WHERE user_id=p_user AND role='buyer' AND status='active')
    AND NOT EXISTS (SELECT 1 FROM hocalist.memberships WHERE user_id=p_user AND status IN ('restricted','disabled')));
$function$;

-- The live finance webhook already verifies the invoice and subscription with
-- Stripe. Accept a bound native subscription alongside a hosted session.
DO $migration$
DECLARE
  source text;
  hosted text := 'AND c.stripe_session_id IS NOT NULL;';
BEGIN
  source := pg_get_functiondef(
    'hocalist.admin_finance_reconcile_subscription(text,text,uuid,uuid,text,bigint,bigint)'::regprocedure
  );
  IF (length(source) - length(replace(source,hosted,''))) <> length(hosted) THEN
    RAISE EXCEPTION 'stripe_finance_subscription_source_changed';
  END IF;
  EXECUTE replace(source,hosted, 'AND (c.stripe_session_id IS NOT NULL OR (c.channel=''native'' AND c.native_subscription_id IS NOT NULL));');
END;
$migration$;
