BEGIN;
SET LOCAL lock_timeout='5s';

CREATE TABLE hocalist.chat_report_evidence (
  case_id uuid PRIMARY KEY REFERENCES hocalist.support_cases(id) ON DELETE CASCADE,
  conversation_id uuid NOT NULL,
  reporter_id uuid NOT NULL,
  counterpart_id uuid NOT NULL,
  messages jsonb NOT NULL
);
ALTER TABLE hocalist.chat_report_evidence ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON hocalist.chat_report_evidence FROM PUBLIC,anon,authenticated,service_role;
ALTER TABLE hocalist.conversation_blocks ADD COLUMN account_wide boolean NOT NULL DEFAULT false;
CREATE INDEX conversation_blocks_report_pair ON hocalist.conversation_blocks
  (least(blocker_user_id,blocked_user_id),greatest(blocker_user_id,blocked_user_id))
  WHERE account_wide AND revoked_at IS NULL;

CREATE FUNCTION hocalist.lock_report_block_pair(a uuid,b uuid) RETURNS void
LANGUAGE sql SET search_path='' AS $$
  SELECT pg_advisory_xact_lock(hashtextextended('report-block:'||least(a,b)||':'||greatest(a,b),0))
$$;

CREATE FUNCTION hocalist.report_block_check_pair(a uuid,b uuid) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
  PERFORM hocalist.lock_report_block_pair(a,b);
  IF EXISTS (
    SELECT 1 FROM hocalist.conversation_blocks
    WHERE account_wide AND revoked_at IS NULL AND least(blocker_user_id,blocked_user_id)=least(a,b)
      AND greatest(blocker_user_id,blocked_user_id)=greatest(a,b)
  ) THEN RAISE EXCEPTION 'conversation_blocked' USING ERRCODE='42501';
  END IF;
END $$;

CREATE FUNCTION hocalist.report_block_enforce_message() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE peer uuid;
BEGIN
  IF NEW.kind NOT IN ('text','attachment') THEN RETURN NEW; END IF;
  FOR peer IN SELECT user_id FROM hocalist.conversation_members
    WHERE conversation_id=NEW.conversation_id AND user_id<>NEW.sender_user_id AND revoked_at IS NULL
    ORDER BY user_id
  LOOP
    PERFORM hocalist.report_block_check_pair(NEW.sender_user_id,peer);
  END LOOP;
  RETURN NEW;
END $$;
CREATE TRIGGER report_block_enforce_message BEFORE INSERT ON hocalist.conversation_messages
FOR EACH ROW EXECUTE FUNCTION hocalist.report_block_enforce_message();

CREATE FUNCTION hocalist.report_block_enforce_call() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
  IF NEW.state IN ('ringing','accepted') THEN
    PERFORM hocalist.report_block_check_pair(NEW.caller_id,NEW.callee_id);
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER report_block_enforce_call BEFORE INSERT OR UPDATE OF state ON hocalist.calls
FOR EACH ROW EXECUTE FUNCTION hocalist.report_block_enforce_call();

CREATE FUNCTION hocalist.chat_report_and_block(p_conversation uuid,p_reason text,p_body text,p_key text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE actor uuid := auth.uid(); member hocalist.conversation_members; peer uuid;
  peer_count integer; receipt jsonb; report_id uuid; evidence jsonb;
BEGIN
  PERFORM hocalist.support_assert_user();
  IF p_reason IS NULL OR p_reason NOT IN ('safety','deal') OR length(btrim(coalesce(p_body,''))) NOT BETWEEN 10 AND 3900
    OR length(coalesce(p_key,'')) NOT BETWEEN 1 AND 150 THEN
    RAISE EXCEPTION 'invalid_report' USING ERRCODE='22023';
  END IF;
  SELECT * INTO member FROM hocalist.chat_assert_participant(p_conversation,actor);
  SELECT (array_agg(user_id))[1],count(*) INTO peer,peer_count FROM hocalist.conversation_members
    WHERE conversation_id=p_conversation AND user_id<>actor AND revoked_at IS NULL;
  IF peer_count<>1 THEN RAISE EXCEPTION 'conversation_access_denied' USING ERRCODE='42501'; END IF;
  PERFORM hocalist.lock_report_block_pair(actor,peer);

  receipt:=hocalist.support_command('create','report-block:'||p_key,jsonb_build_object(
    'reason_code',p_reason,'body',btrim(p_body)||E'\n\nConversation reference: '||p_conversation));
  report_id:=(receipt->>'id')::uuid;
  IF EXISTS (SELECT 1 FROM hocalist.chat_report_evidence WHERE case_id=report_id) THEN RETURN receipt; END IF;

  SELECT coalesce(jsonb_agg(jsonb_build_object('speaker',CASE WHEN sender_user_id=actor THEN 'Reporter' ELSE 'Reported account' END,
    'text',text,'sent_at',sent_at,'has_attachment',kind='attachment') ORDER BY seq),'[]'::jsonb)
    INTO evidence FROM (
      SELECT m.sender_user_id,m.text,m.sent_at,m.seq,m.kind FROM hocalist.conversation_messages m
      WHERE m.conversation_id=p_conversation AND m.sender_user_id IN (actor,peer) AND m.kind IN ('text','attachment')
        AND m.sent_at>=greatest(member.joined_at,now()-interval '7 days')
      ORDER BY m.seq DESC LIMIT 12
    ) recent;
  INSERT INTO hocalist.chat_report_evidence VALUES(report_id,p_conversation,actor,peer,evidence);
  PERFORM hocalist.chat_block(p_conversation,'safety');
  UPDATE hocalist.conversation_blocks SET account_wide=true WHERE conversation_id=p_conversation
    AND blocker_user_id=actor AND blocked_user_id=peer AND revoked_at IS NULL;
  UPDATE hocalist.calls SET state='ended'
    WHERE state IN ('ringing','accepted') AND least(caller_id,callee_id)=least(actor,peer)
      AND greatest(caller_id,callee_id)=greatest(actor,peer);
  RETURN receipt;
END $$;

CREATE FUNCTION hocalist.admin_chat_report_evidence(p_case_id uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
BEGIN
  PERFORM hocalist.marketplace_assert_admin(auth.uid());
  IF coalesce(auth.jwt()->>'aal','')<>'aal2' THEN RAISE EXCEPTION 'admin_mfa_required' USING ERRCODE='42501'; END IF;
  RETURN coalesce((SELECT jsonb_build_object('items',messages) FROM hocalist.chat_report_evidence
    WHERE case_id=p_case_id),jsonb_build_object('items','[]'::jsonb));
END $$;

REVOKE ALL ON FUNCTION hocalist.lock_report_block_pair(uuid,uuid),hocalist.report_block_check_pair(uuid,uuid),
  hocalist.report_block_enforce_message(),hocalist.report_block_enforce_call(),
  hocalist.chat_report_and_block(uuid,text,text,text),hocalist.admin_chat_report_evidence(uuid)
  FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION hocalist.chat_report_and_block(uuid,text,text,text),hocalist.admin_chat_report_evidence(uuid) TO authenticated;
NOTIFY pgrst,'reload schema';
COMMIT;
