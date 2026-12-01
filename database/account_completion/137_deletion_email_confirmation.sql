BEGIN;
SET LOCAL lock_timeout = '5s';

CREATE TABLE hocalist.deletion_email_links (
  user_id uuid PRIMARY KEY,
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  email text NOT NULL,
  digest text NOT NULL CHECK (digest ~ '^[0-9a-f]{64}$'),
  issued_at timestamptz NOT NULL DEFAULT now(),
  expires_at timestamptz NOT NULL
);
CREATE TABLE hocalist.deletion_email_receipts (
  request_id uuid NOT NULL REFERENCES hocalist.account_deletion_requests(id),
  kind text NOT NULL CHECK (kind IN ('requested','completed')),
  email text,
  created_at timestamptz NOT NULL DEFAULT now(),
  first_attempt_at timestamptz,
  retry_at timestamptz NOT NULL DEFAULT now(),
  sent_at timestamptz,
  PRIMARY KEY (request_id,kind)
);
ALTER TABLE hocalist.deletion_email_links ENABLE ROW LEVEL SECURITY;
ALTER TABLE hocalist.deletion_email_receipts ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON hocalist.deletion_email_links,hocalist.deletion_email_receipts FROM PUBLIC,anon,authenticated,service_role;
CREATE INDEX deletion_email_receipts_due ON hocalist.deletion_email_receipts(retry_at) WHERE sent_at IS NULL;

CREATE FUNCTION hocalist.deletion_email_issue(p_user uuid,p_digest text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE recipient text;
BEGIN
  PERFORM pg_advisory_xact_lock(hashtextextended('hocalist:account_deletion:'||p_user::text,0));
  IF NOT EXISTS (SELECT 1 FROM hocalist.profiles WHERE id=p_user)
    OR EXISTS (SELECT 1 FROM hocalist.account_deletion_requests WHERE user_id=p_user AND erased_at IS NOT NULL) THEN
    RETURN jsonb_build_object('error','verification_required');
  END IF;
  IF (hocalist.account_deletion_finances(p_user)->>'active_meetups')::bigint>0 THEN
    RETURN jsonb_build_object('error','active_meetups');
  END IF;
  SELECT email INTO recipient FROM auth.users WHERE id=p_user AND email_confirmed_at IS NOT NULL;
  IF coalesce(recipient,'')='' THEN RETURN jsonb_build_object('error','verified_email_required'); END IF;
  IF EXISTS (SELECT 1 FROM hocalist.deletion_email_links WHERE user_id=p_user AND issued_at>now()-interval '60 seconds') THEN
    RETURN jsonb_build_object('error','rate_limited');
  END IF;
  INSERT INTO hocalist.deletion_email_links(user_id,email,digest,expires_at)
    VALUES(p_user,recipient,p_digest,now()+interval '20 minutes')
  ON CONFLICT (user_id) DO UPDATE SET id=gen_random_uuid(),email=excluded.email,
    digest=excluded.digest,issued_at=now(),expires_at=excluded.expires_at;
  RETURN jsonb_build_object('email',recipient);
END $$;

CREATE FUNCTION hocalist.deletion_email_confirm(p_user uuid,p_digest text,p_session uuid,p_aal text,p_preview boolean)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE link hocalist.deletion_email_links%ROWTYPE;
DECLARE result jsonb;
BEGIN
  PERFORM pg_advisory_xact_lock(hashtextextended('hocalist:account_deletion:'||p_user::text,0));
  IF NOT hocalist.account_deletion_proof_active(p_user,p_session) THEN
    RETURN jsonb_build_object('error','verification_required');
  END IF;
  SELECT d.* INTO link FROM hocalist.deletion_email_links d JOIN auth.users u ON u.id=d.user_id
    WHERE d.user_id=p_user AND d.digest=p_digest AND d.expires_at>now()
    AND u.email_confirmed_at IS NOT NULL AND u.email=d.email FOR UPDATE OF d;
  IF NOT FOUND THEN RETURN jsonb_build_object('error','email_link_invalid'); END IF;
  IF NOT EXISTS (SELECT 1 FROM auth.sessions WHERE id=p_session AND user_id=p_user AND created_at>=link.issued_at) THEN
    RETURN jsonb_build_object('error','fresh_sign_in_required');
  END IF;
  IF (hocalist.account_deletion_finances(p_user)->>'active_meetups')::bigint>0 THEN
    RETURN jsonb_build_object('error','active_meetups');
  END IF;
  IF p_preview THEN RETURN jsonb_build_object('ready',true); END IF;
  IF EXISTS (SELECT 1 FROM auth.mfa_factors WHERE user_id=p_user AND factor_type='totp' AND status='verified')
    AND (p_aal IS DISTINCT FROM 'aal2' OR NOT EXISTS (SELECT 1 FROM auth.mfa_amr_claims
      WHERE session_id=p_session AND authentication_method='totp' AND updated_at>now()-interval '5 minutes')) THEN
    RETURN jsonb_build_object('error','authenticator_required');
  END IF;
  DELETE FROM hocalist.deletion_email_links WHERE user_id=p_user;
  result := hocalist.account_deletion_verified(p_user,link.id::text,NULL);
  INSERT INTO hocalist.deletion_email_receipts(request_id,kind,email)
    VALUES((result->>'request_id')::uuid,'requested',link.email) ON CONFLICT DO NOTHING;
  RETURN result || jsonb_build_object('email_operation_key',link.id);
END $$;

CREATE OR REPLACE FUNCTION hocalist.deletion_cancel_active_meetups(p_user uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE item record;
DECLARE cancelled integer:=0;
BEGIN
  PERFORM pg_advisory_xact_lock(hashtextextended('hocalist:account_deletion:'||p_user::text,0));
  PERFORM hocalist.account_deletion_finances(p_user);
  PERFORM set_config('request.jwt.claim.sub',p_user::text,true);
  FOR item IN SELECT m.id,m.revision FROM hocalist.meetings m
    WHERE (m.buyer_user_id=p_user OR m.seller_user_id=p_user)
    AND m.status IN ('accepted','reschedule_proposed') AND m.meeting_expires_at>now()
    ORDER BY m.id FOR UPDATE OF m LOOP
    -- Recheck after acquiring the row lock in case a purchase was confirmed concurrently.
    CONTINUE WHEN EXISTS (SELECT 1 FROM hocalist.sale_confirmations WHERE meeting_id=item.id);
    PERFORM hocalist.meeting_cancel(item.id,item.revision,'account-deletion-cancel:'||item.id::text||':'||item.revision::text);
    cancelled:=cancelled+1;
  END LOOP;
  RETURN jsonb_build_object('cancelled',cancelled);
END $$;

CREATE FUNCTION hocalist.deletion_email_enqueue_completion()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
  IF NEW.erased_at IS NOT NULL AND OLD.erased_at IS NULL THEN
    INSERT INTO hocalist.deletion_email_receipts(request_id,kind,email)
    SELECT NEW.id,'completed',u.email FROM auth.users u
    WHERE u.id=NEW.user_id AND u.email_confirmed_at IS NOT NULL AND u.email IS NOT NULL
    ON CONFLICT DO NOTHING;
    DELETE FROM hocalist.deletion_email_links WHERE user_id=NEW.user_id;
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER deletion_email_on_erasure AFTER UPDATE OF erased_at ON hocalist.account_deletion_requests
  FOR EACH ROW EXECUTE FUNCTION hocalist.deletion_email_enqueue_completion();

CREATE FUNCTION hocalist.deletion_email_claim()
RETURNS jsonb LANGUAGE sql SECURITY DEFINER SET search_path='' AS $$
  WITH due AS (
    SELECT request_id,kind FROM hocalist.deletion_email_receipts
    WHERE sent_at IS NULL AND retry_at<=now() AND email IS NOT NULL
      AND first_attempt_at IS NULL AND created_at>now()-interval '23 hours'
    ORDER BY retry_at,request_id,kind LIMIT 20 FOR UPDATE SKIP LOCKED
  ), leased AS (
    UPDATE hocalist.deletion_email_receipts r
      SET retry_at=now()+interval '2 minutes',first_attempt_at=coalesce(r.first_attempt_at,now())
    FROM due d WHERE r.request_id=d.request_id AND r.kind=d.kind
    RETURNING r.request_id,r.kind,r.email
  ) SELECT coalesce(jsonb_agg(to_jsonb(leased)),'[]'::jsonb) FROM leased;
$$;
CREATE FUNCTION hocalist.deletion_email_sent(p_request uuid,p_kind text)
RETURNS void LANGUAGE sql SECURITY DEFINER SET search_path='' AS $$
  UPDATE hocalist.deletion_email_receipts SET sent_at=now(),email=NULL
  WHERE request_id=p_request AND kind=p_kind AND sent_at IS NULL;
$$;
CREATE FUNCTION hocalist.deletion_email_retry(p_request uuid,p_kind text)
RETURNS void LANGUAGE sql SECURITY DEFINER SET search_path='' AS $$
  UPDATE hocalist.deletion_email_receipts SET first_attempt_at=NULL,retry_at=now()+interval '5 minutes'
  WHERE request_id=p_request AND kind=p_kind AND sent_at IS NULL;
$$;

REVOKE ALL ON FUNCTION hocalist.deletion_email_issue(uuid,text),
  hocalist.deletion_email_confirm(uuid,text,uuid,text,boolean),hocalist.deletion_email_enqueue_completion(),
  hocalist.deletion_email_claim(),hocalist.deletion_email_sent(uuid,text),hocalist.deletion_email_retry(uuid,text),hocalist.deletion_cancel_active_meetups(uuid)
  FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION hocalist.deletion_email_issue(uuid,text),
  hocalist.deletion_email_confirm(uuid,text,uuid,text,boolean),hocalist.deletion_email_claim(),
  hocalist.deletion_email_sent(uuid,text),hocalist.deletion_email_retry(uuid,text),hocalist.deletion_cancel_active_meetups(uuid) TO service_role;
COMMIT;
