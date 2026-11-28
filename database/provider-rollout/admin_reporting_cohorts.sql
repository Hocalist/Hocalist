BEGIN;
SET LOCAL lock_timeout = '5s';

CREATE TABLE hocalist.admin_reporting_cohort_history (
  user_id uuid NOT NULL,
  revision integer NOT NULL,
  previous_cohort text NOT NULL,
  cohort text NOT NULL,
  reason text NOT NULL,
  actor_id uuid NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, revision)
);
ALTER TABLE hocalist.admin_reporting_cohort_history ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON hocalist.admin_reporting_cohort_history FROM PUBLIC, anon, authenticated, service_role;

CREATE FUNCTION hocalist.admin_reporting_cohort(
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
  SELECT EXISTS (SELECT 1 FROM hocalist.stripe_live_billing_pilot p WHERE p.user_id=target)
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

REVOKE ALL ON FUNCTION hocalist.admin_reporting_cohort(uuid,text,integer,text)
  FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION hocalist.admin_reporting_cohort(uuid,text,integer,text) TO authenticated;
NOTIFY pgrst, 'reload schema';
COMMIT;
