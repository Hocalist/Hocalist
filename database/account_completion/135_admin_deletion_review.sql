-- Admin review for verified account deletion requests. Approval records a
-- handoff. It does not claim that account data has been erased.
BEGIN;
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '30s';

ALTER TABLE hocalist.account_deletion_requests
  ADD COLUMN approved_for_erasure_at timestamptz,
  ADD COLUMN approved_for_erasure_by uuid,
  ADD CONSTRAINT deletion_erasure_approval_shape CHECK (
    (approved_for_erasure_at IS NULL) = (approved_for_erasure_by IS NULL)
    AND (approved_for_erasure_at IS NULL OR renewals_stopped_at IS NOT NULL)
  );

CREATE INDEX account_deletion_review_order
  ON hocalist.account_deletion_requests (requested_at DESC, id DESC);

CREATE FUNCTION hocalist.account_deletion_current_holds(p_user uuid, p_renewals_stopped boolean)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
DECLARE
  finances jsonb := hocalist.account_deletion_finances(p_user);
  holds jsonb := hocalist.account_lifecycle_holds(p_user);
BEGIN
  IF NOT p_renewals_stopped THEN
    holds := holds || jsonb_build_array(jsonb_build_object('kind','renewals_pending'));
  END IF;
  IF (finances->>'rewards_minor')::bigint > 0 THEN
    holds := holds || jsonb_build_array(jsonb_build_object('kind','earned_rewards'));
  END IF;
  IF (finances->>'credits_minor')::bigint > 0 THEN
    holds := holds || jsonb_build_array(jsonb_build_object('kind','remaining_credits'));
  END IF;
  IF (finances->>'active_meetups')::bigint > 0 THEN
    holds := holds || jsonb_build_array(jsonb_build_object('kind','active_meetups'));
  END IF;
  RETURN holds;
END $$;

CREATE FUNCTION hocalist.admin_deletion_queue(p_after uuid DEFAULT NULL, p_include_cancelled boolean DEFAULT false)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
DECLARE
  anchor_time timestamptz;
  result jsonb;
BEGIN
  PERFORM hocalist.marketplace_assert_admin(auth.uid());
  IF auth.jwt()->>'aal' IS DISTINCT FROM 'aal2' THEN
    RAISE EXCEPTION 'admin_mfa_required' USING ERRCODE='42501';
  END IF;
  IF p_after IS NOT NULL THEN
    SELECT requested_at INTO STRICT anchor_time FROM hocalist.account_deletion_requests WHERE id=p_after;
  END IF;

  WITH page AS MATERIALIZED (
    SELECT d.* FROM hocalist.account_deletion_requests d
    WHERE (p_include_cancelled OR d.status <> 'cancelled')
      AND (p_after IS NULL OR (d.requested_at,d.id)<(anchor_time,p_after))
    ORDER BY d.requested_at DESC,d.id DESC LIMIT 51
  ), visible AS (
    SELECT p.*,
      CASE WHEN p.status='cancelled' THEN '[]'::jsonb ELSE
        hocalist.account_deletion_current_holds(p.user_id,p.renewals_stopped_at IS NOT NULL)
      END AS current_holds
    FROM page p ORDER BY p.requested_at DESC,p.id DESC LIMIT 50
  )
  SELECT jsonb_build_object(
    'rows',coalesce(jsonb_agg(jsonb_build_object(
      'id',v.id,'user_id',v.user_id,'revision',v.revision,
      'requested_at',v.requested_at,'cancelled_at',v.cancelled_at,
      'renewals_stopped_at',v.renewals_stopped_at,'approved_at',v.approved_for_erasure_at,
      'holds',v.current_holds,
      'state',CASE
        WHEN v.status='cancelled' THEN 'cancelled'
        WHEN v.current_holds<>'[]'::jsonb THEN 'blocked'
        WHEN v.approved_for_erasure_at IS NOT NULL THEN 'approved'
        ELSE 'ready'
      END
    ) ORDER BY v.requested_at DESC,v.id DESC),'[]'::jsonb),
    'next_cursor',CASE WHEN (SELECT count(*) FROM page)>50 THEN
      (SELECT id FROM visible ORDER BY requested_at ASC,id ASC LIMIT 1) END
  ) INTO result FROM visible v;
  RETURN result;
END $$;

CREATE FUNCTION hocalist.admin_deletion_approve(p_request uuid,p_expected_revision bigint)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE
  actor uuid := auth.uid();
  target uuid;
  row_data hocalist.account_deletion_requests%ROWTYPE;
  holds jsonb;
BEGIN
  PERFORM hocalist.marketplace_assert_admin(actor);
  IF auth.jwt()->>'aal' IS DISTINCT FROM 'aal2' THEN
    RAISE EXCEPTION 'admin_mfa_required' USING ERRCODE='42501';
  END IF;
  SELECT user_id INTO STRICT target FROM hocalist.account_deletion_requests WHERE id=p_request;

  -- Same order as verified deletion and the withdrawal ledger. Refresh
  -- balances and workflow state before accepting a previously viewed row.
  PERFORM pg_advisory_xact_lock(hashtextextended('hocalist:account_deletion:'||target::text,0));
  PERFORM pg_advisory_xact_lock(hashtextextended('hocalist:reward_ledger:'||target::text,902));
  SELECT * INTO STRICT row_data FROM hocalist.account_deletion_requests WHERE id=p_request FOR UPDATE;
  IF row_data.status='cancelled' THEN RETURN jsonb_build_object('result','cancelled'); END IF;
  holds := hocalist.account_deletion_current_holds(target,row_data.renewals_stopped_at IS NOT NULL);
  IF holds<>'[]'::jsonb THEN RETURN jsonb_build_object('result','blocked'); END IF;
  IF row_data.approved_for_erasure_at IS NOT NULL THEN RETURN jsonb_build_object('result','approved'); END IF;
  IF row_data.revision IS DISTINCT FROM p_expected_revision THEN
    RETURN jsonb_build_object('result','stale');
  END IF;
  UPDATE hocalist.account_deletion_requests
  SET status='requested', holds='[]'::jsonb, revision=revision+1,
    approved_for_erasure_at=now(), approved_for_erasure_by=actor
  WHERE id=p_request;
  RETURN jsonb_build_object('result','approved');
END $$;

REVOKE ALL ON FUNCTION hocalist.account_deletion_current_holds(uuid,boolean),
  hocalist.admin_deletion_queue(uuid,boolean), hocalist.admin_deletion_approve(uuid,bigint)
  FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION hocalist.admin_deletion_queue(uuid,boolean),
  hocalist.admin_deletion_approve(uuid,bigint) TO authenticated;
COMMIT;
