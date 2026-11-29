BEGIN;
DO $$
DECLARE
  meeting hocalist.meetings;
  actor uuid;
  peer uuid;
  reviewer uuid;
  report jsonb;
  report_id uuid;
  operation text;
  running_call uuid;
  cross_chat uuid;
  listing uuid;
  roles text;
BEGIN
  IF current_database()<>'hocalist_device_qa' THEN RAISE EXCEPTION 'Private database required'; END IF;
  SELECT m.* INTO STRICT meeting FROM hocalist.meetings m
    JOIN auth.users b ON b.id=m.buyer_user_id JOIN auth.users s ON s.id=m.seller_user_id
    WHERE m.status='accepted' AND b.email LIKE '%@hocalist.test' AND s.email LIKE '%@hocalist.test'
      AND EXISTS(SELECT FROM hocalist.conversations c WHERE c.id=m.conversation_id AND c.status='open')
    ORDER BY m.created_at DESC LIMIT 1;
  SELECT id INTO STRICT reviewer FROM auth.users WHERE email LIKE '%@hocalist.test'
    AND id NOT IN(meeting.buyer_user_id,meeting.seller_user_id) LIMIT 1;
  SELECT id INTO STRICT listing FROM hocalist.store_listings WHERE seller_user_id=meeting.seller_user_id LIMIT 1;
  INSERT INTO hocalist.conversations(origin,listing_id) VALUES('store_listing',listing) RETURNING id INTO cross_chat;
  INSERT INTO hocalist.conversation_members(conversation_id,user_id,profile_id,role)
    SELECT cross_chat,user_id,profile_id,role FROM hocalist.conversation_members WHERE conversation_id=meeting.conversation_id;
  UPDATE hocalist.call_settings SET enabled=true WHERE singleton;
  INSERT INTO hocalist.platform_admins(user_id) VALUES(reviewer) ON CONFLICT DO NOTHING;

  FOREACH actor IN ARRAY ARRAY[meeting.buyer_user_id,meeting.seller_user_id] LOOP
    peer:=CASE WHEN actor=meeting.buyer_user_id THEN meeting.seller_user_id ELSE meeting.buyer_user_id END;
    roles:=CASE WHEN actor=meeting.buyer_user_id THEN 'buyer' ELSE 'seller' END;
    operation:=gen_random_uuid()::text;
    PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',peer,'aal','aal1')::text,true);
    PERFORM hocalist.chat_send(meeting.conversation_id,gen_random_uuid()::text,'Private QA evidence for '||roles);
    running_call:=(hocalist.call_command('invite',jsonb_build_object('conversation_id',meeting.conversation_id,
      'key',gen_random_uuid()))#>>'{call,id}')::uuid;
    IF running_call IS NULL THEN RAISE EXCEPTION 'Call must work before blocking'; END IF;

    PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',actor,'aal','aal1')::text,true);
    report:=hocalist.chat_report_and_block(meeting.conversation_id,'safety','Private Report & Block QA '||roles,operation);
    report_id:=(report->>'id')::uuid;
    IF report IS DISTINCT FROM hocalist.chat_report_and_block(meeting.conversation_id,'safety','Private Report & Block QA '||roles,operation)
      OR (hocalist.chat_block_state(meeting.conversation_id)->>'can_message')::boolean
      OR (SELECT state FROM hocalist.calls WHERE id=running_call) IS DISTINCT FROM 'ended'
    THEN RAISE EXCEPTION 'Atomic report, retry, or call termination failed'; END IF;
    BEGIN
      PERFORM hocalist.chat_send(cross_chat,gen_random_uuid()::text,'Must not deliver');
      RAISE EXCEPTION 'Report sender could still message in another conversation';
    EXCEPTION WHEN insufficient_privilege THEN
      IF SQLERRM<>'conversation_blocked' THEN RAISE; END IF;
    END;
    BEGIN
      PERFORM hocalist.admin_chat_report_evidence(report_id);
      RAISE EXCEPTION 'Reporter could access Admin evidence endpoint';
    EXCEPTION WHEN insufficient_privilege THEN NULL;
    END;

    PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',peer,'aal','aal1')::text,true);
    BEGIN
      PERFORM hocalist.chat_send(meeting.conversation_id,gen_random_uuid()::text,'Must not deliver');
      RAISE EXCEPTION 'Counterpart could still send a message';
    EXCEPTION WHEN insufficient_privilege THEN
      IF SQLERRM<>'conversation_blocked' THEN RAISE; END IF;
    END;
    BEGIN
      PERFORM hocalist.call_command('invite',jsonb_build_object('conversation_id',meeting.conversation_id,'key',gen_random_uuid()));
      RAISE EXCEPTION 'Counterpart could still call';
    EXCEPTION WHEN insufficient_privilege THEN
      IF SQLERRM<>'conversation_blocked' THEN RAISE; END IF;
    END;
    BEGIN
      INSERT INTO hocalist.calls(conversation_id,caller_id,callee_id,intent_key)
        VALUES(cross_chat,actor,peer,gen_random_uuid());
      RAISE EXCEPTION 'Call could be created in another conversation';
    EXCEPTION WHEN insufficient_privilege THEN
      IF SQLERRM<>'conversation_blocked' THEN RAISE; END IF;
    END;

    PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',reviewer,'aal','aal1')::text,true);
    BEGIN
      PERFORM hocalist.admin_chat_report_evidence(report_id);
      RAISE EXCEPTION 'Admin without MFA could see evidence';
    EXCEPTION WHEN insufficient_privilege THEN NULL;
    END;
    PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',reviewer,'aal','aal2')::text,true);
    IF NOT EXISTS(SELECT FROM jsonb_array_elements(hocalist.admin_chat_report_evidence(report_id)->'items') m
      WHERE m->>'text'='Private QA evidence for '||roles AND m->>'speaker'='Reported account')
    THEN RAISE EXCEPTION 'Admin did not receive the exact reported evidence'; END IF;
    PERFORM hocalist.support_command('review',gen_random_uuid()::text,jsonb_build_object('case_id',report_id,
      'expected_revision',1,'status','in_review','response','Synthetic private reply for '||roles));

    PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',peer,'aal','aal1')::text,true);
    IF EXISTS(SELECT FROM jsonb_array_elements(hocalist.support_list(100)->'items') c WHERE c->>'id'=report_id::text)
    THEN RAISE EXCEPTION 'Reported account saw the report or reply'; END IF;
    PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',actor,'aal','aal1')::text,true);
    IF NOT EXISTS(SELECT FROM jsonb_array_elements(hocalist.support_list(100)->'items') c
      WHERE c->>'id'=report_id::text AND c->>'response'='Synthetic private reply for '||roles)
    THEN RAISE EXCEPTION 'Reporter did not receive the reply'; END IF;
    PERFORM hocalist.chat_unblock(meeting.conversation_id);
    IF NOT (hocalist.chat_block_state(meeting.conversation_id)->>'can_message')::boolean
      OR (hocalist.chat_report_and_block(meeting.conversation_id,'safety','Private Report & Block QA '||roles,operation)->>'id')::uuid<>report_id
      OR NOT (hocalist.chat_block_state(meeting.conversation_id)->>'can_message')::boolean
    THEN RAISE EXCEPTION 'A retry unexpectedly reapplied an undone block'; END IF;
    RAISE NOTICE '% passed: report, evidence, messages, calls, and private reply',roles;
  END LOOP;
  IF (SELECT status FROM hocalist.meetings WHERE id=meeting.id) IS DISTINCT FROM 'accepted' THEN
    RAISE EXCEPTION 'Report & block changed the meetup';
  END IF;
END $$;
ROLLBACK;
