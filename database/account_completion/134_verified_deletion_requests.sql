-- The client can see its own lifecycle receipt. Only the deletion service
-- can begin or finish a request after checking a fresh provider sign-in.
BEGIN;
SET LOCAL lock_timeout = '5s';

ALTER TABLE hocalist.account_deletion_requests
  ADD COLUMN renewals_stopped_at timestamptz;

REVOKE EXECUTE ON FUNCTION hocalist.account_deletion_request(text)
  FROM PUBLIC, anon, authenticated, service_role;

CREATE FUNCTION hocalist.account_deletion_proof_active(p_user uuid,p_session uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
  SELECT EXISTS (SELECT 1 FROM auth.sessions s WHERE s.id=p_session
    AND s.user_id=p_user AND s.created_at>now()-interval '5 minutes'
    AND (s.not_after IS NULL OR s.not_after>now()));
$$;

CREATE FUNCTION hocalist.account_deletion_finances(p_user uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
DECLARE
  credit bigint;
  rewards bigint;
  pending bigint;
  meetups bigint;
  seller uuid;
  customer text;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM hocalist.profiles WHERE id=p_user) THEN
    RAISE EXCEPTION 'account_lifecycle_denied' USING ERRCODE='42501';
  END IF;
  SELECT id INTO seller FROM hocalist.memberships WHERE user_id=p_user AND role='seller';
  SELECT coalesce(sum(balance_minor),0) INTO credit FROM hocalist.credit_batches WHERE user_id=p_user;
  SELECT coalesce(sum(net_minor),0) INTO pending FROM hocalist.withdrawal_requests
    WHERE user_id=p_user AND status='processing';
  SELECT hocalist.withdrawal_available_minor(p_user) INTO rewards;
  SELECT count(*) INTO meetups FROM hocalist.meetings
    WHERE (buyer_user_id=p_user OR seller_user_id=p_user)
      AND status IN ('accepted','reschedule_proposed')
      AND meeting_expires_at>now()
      AND NOT EXISTS (SELECT 1 FROM hocalist.sale_confirmations s WHERE s.meeting_id=meetings.id);
  IF seller IS NOT NULL THEN
    -- Existing Stripe customer ownership is independent of checkout eligibility.
    SELECT stripe_customer_id INTO customer FROM hocalist.stripe_live_billing_pilot
      WHERE user_id=p_user;
  END IF;
  RETURN jsonb_build_object('credits_minor',credit,'rewards_minor',rewards,
    'payouts_minor',pending,'active_meetups',meetups,'customer_id',customer,
    'membership_id',seller);
END $$;

CREATE FUNCTION hocalist.account_deletion_verified(p_user uuid,p_key text,p_request uuid DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE
  item hocalist.account_deletion_requests%ROWTYPE;
  receipt jsonb;
  current_holds jsonb;
  finances jsonb;
BEGIN
  PERFORM pg_advisory_xact_lock(hashtextextended('hocalist:account_deletion:'||p_user::text,0));
  finances := hocalist.account_deletion_finances(p_user);
  IF p_request IS NULL THEN
    PERFORM 1 FROM hocalist.stripe_live_billing_pilot WHERE user_id=p_user FOR UPDATE;
    -- Reuse the established request, idempotency receipt and profile scope.
    PERFORM set_config('request.jwt.claim.sub',p_user::text,true);
    receipt := hocalist.account_deletion_request(p_key);
    SELECT * INTO STRICT item FROM hocalist.account_deletion_requests
      WHERE id=(receipt->>'request_id')::uuid AND user_id=p_user FOR UPDATE;
    IF item.status NOT IN ('requested','blocked') THEN
      RAISE EXCEPTION 'deletion_request_cancelled';
    END IF;
    IF item.renewals_stopped_at IS NULL THEN
      UPDATE hocalist.account_deletion_requests SET status='blocked',
        holds=hocalist.account_lifecycle_holds(p_user)||jsonb_build_array(jsonb_build_object('kind','renewals_pending'))
        WHERE id=item.id RETURNING * INTO item;
    END IF;
  ELSE
    -- Re-read all holds after Stripe confirms billing. Keep financial records
    -- accessible for settlement and forward only a request, never a purge.
    PERFORM pg_advisory_xact_lock(hashtextextended('hocalist:reward_ledger:'||p_user::text,902));
    finances := hocalist.account_deletion_finances(p_user);
    SELECT * INTO STRICT item FROM hocalist.account_deletion_requests
      WHERE id=p_request AND user_id=p_user AND status IN ('requested','blocked') FOR UPDATE;
    current_holds := hocalist.account_lifecycle_holds(p_user);
    IF (finances->>'rewards_minor')::bigint>0 THEN
      current_holds := current_holds||jsonb_build_array(jsonb_build_object('kind','earned_rewards'));
    END IF;
    IF (finances->>'credits_minor')::bigint>0 THEN
      current_holds := current_holds||jsonb_build_array(jsonb_build_object('kind','remaining_credits'));
    END IF;
    IF (finances->>'active_meetups')::bigint>0 THEN
      current_holds := current_holds||jsonb_build_array(jsonb_build_object('kind','active_meetups'));
    END IF;
    UPDATE hocalist.account_deletion_requests SET holds=current_holds,
      status=CASE WHEN current_holds='[]'::jsonb THEN 'requested' ELSE 'blocked' END,
      renewals_stopped_at=coalesce(renewals_stopped_at,now()),revision=revision+1
      WHERE id=item.id RETURNING * INTO item;
  END IF;
  RETURN jsonb_build_object('request_id',item.id,'status',item.status,
    'scope',item.scope,'holds',item.holds,'requested_at',item.requested_at,
    'revision',item.revision,'cancelable',item.renewals_stopped_at IS NOT NULL,
    'renewals_stopped',item.renewals_stopped_at IS NOT NULL);
END $$;

-- An in-flight confirmation cannot be cancelled while Stripe may be writing.
-- Older requests without the new marker retain their existing cancellation.
CREATE FUNCTION hocalist.account_deletion_check_transition()
RETURNS trigger LANGUAGE plpgsql SET search_path='' AS $$
BEGIN
  IF NEW.status='cancelled' AND OLD.holds @> '[{"kind":"renewals_pending"}]'::jsonb THEN
    RAISE EXCEPTION 'deletion_renewals_pending';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER account_deletion_check_transition BEFORE UPDATE OF status
  ON hocalist.account_deletion_requests FOR EACH ROW
  EXECUTE FUNCTION hocalist.account_deletion_check_transition();

-- The checkout function already calls this guard. Retain the seller's existing
-- pause setting and block a new checkout while a verified closure is open.
CREATE OR REPLACE FUNCTION hocalist.stripe_live_checkout_paused(p_user uuid)
RETURNS boolean LANGUAGE sql STABLE SET search_path='' AS $$
  SELECT coalesce((SELECT p.checkout_paused FROM hocalist.stripe_live_billing_pilot p WHERE p.user_id=p_user), true)
    OR EXISTS (SELECT 1 FROM hocalist.account_deletion_requests d
      WHERE d.user_id=p_user AND d.status IN ('requested','blocked'));
$$;

REVOKE ALL ON FUNCTION hocalist.account_deletion_finances(uuid),
  hocalist.account_deletion_proof_active(uuid,uuid),
  hocalist.account_deletion_verified(uuid,text,uuid),
  hocalist.account_deletion_check_transition() FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION hocalist.account_deletion_finances(uuid),
  hocalist.account_deletion_proof_active(uuid,uuid),
  hocalist.account_deletion_verified(uuid,text,uuid) TO service_role;
COMMIT;
