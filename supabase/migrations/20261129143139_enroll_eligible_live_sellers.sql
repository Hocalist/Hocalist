CREATE TABLE hocalist.stripe_live_seller_rollout (
  singleton boolean PRIMARY KEY DEFAULT true CHECK (singleton),
  enabled_at timestamptz
);
ALTER TABLE hocalist.stripe_live_seller_rollout ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON hocalist.stripe_live_seller_rollout FROM PUBLIC, anon, authenticated;
INSERT INTO hocalist.stripe_live_seller_rollout (singleton) VALUES (true);

CREATE FUNCTION hocalist.stripe_live_enroll_eligible_seller(p_user uuid)
RETURNS void
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  cutoff timestamptz;
BEGIN
  SELECT r.enabled_at INTO cutoff FROM hocalist.stripe_live_seller_rollout r WHERE r.singleton;
  IF cutoff IS NULL OR cutoff > now() OR p_user IS NULL OR
    EXISTS (SELECT 1 FROM hocalist.stripe_live_billing_pilot p WHERE p.user_id=p_user) THEN RETURN;
  END IF;

  -- Match the wallet and entitlement code's per-seller lock order.
  PERFORM 1 FROM hocalist.profiles WHERE id=p_user FOR UPDATE;
  IF NOT FOUND THEN RETURN; END IF;

  UPDATE auth.users u
  SET raw_app_meta_data = jsonb_set(coalesce(u.raw_app_meta_data,'{}'::jsonb), '{hocalist_reporting_cohort}', '"real"'::jsonb)
  WHERE u.id=p_user
    AND (u.raw_app_meta_data->>'hocalist_reporting_cohort' = 'real' OR
      (u.raw_app_meta_data->>'hocalist_reporting_cohort' IS NULL AND u.created_at >= cutoff))
    AND EXISTS (SELECT 1 FROM hocalist.memberships m WHERE m.user_id=p_user AND m.role='seller' AND m.status='active')
    AND NOT EXISTS (SELECT 1 FROM hocalist.memberships m WHERE m.user_id=p_user AND m.status IN ('restricted','disabled'))
    AND NOT EXISTS (SELECT 1 FROM hocalist.sandbox_reward_credits s WHERE s.buyer_id=p_user)
    AND NOT EXISTS (SELECT 1 FROM hocalist.withdrawal_requests w WHERE w.user_id=p_user AND w.provider='stripe_global_sandbox')
    AND NOT EXISTS (SELECT 1 FROM hocalist.credit_batches b WHERE b.user_id=p_user AND b.live_billing IS DISTINCT FROM true)
    AND NOT EXISTS (SELECT 1 FROM hocalist.stripe_test_customers c JOIN hocalist.memberships m ON m.id=c.membership_id WHERE m.user_id=p_user)
    AND NOT EXISTS (SELECT 1 FROM hocalist.stripe_live_billing_pilot p WHERE p.user_id=p_user);
  IF NOT FOUND THEN RETURN; END IF;

  INSERT INTO hocalist.stripe_live_billing_pilot(user_id, enabled, marketplace_enabled, reporting_pilot)
  VALUES (p_user, true, true, false) ON CONFLICT (user_id) DO NOTHING;
END;
$function$;

REVOKE ALL ON FUNCTION hocalist.stripe_live_enroll_eligible_seller(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION hocalist.stripe_live_enroll_eligible_seller(uuid) TO service_role;
