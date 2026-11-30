-- Run on the isolated meetup QA database. All fixture changes roll back.
BEGIN;
DO $$
DECLARE owner uuid:='9fb7c5ee-309a-4997-960d-9861c2d0d8b0';
  contact uuid:='4232efbe-ff89-4480-876d-a93c63b09846';
  first_pending uuid:='5b50a52f-44a8-43fe-b720-54c904ecfa18';
  second_pending uuid:='d33bc69f-9598-44a6-a6da-4ccdf9483550';
  extra uuid:='17e93d85-7c2b-4b2f-a003-b4c2853ba112';
  reporter uuid:='dcc13163-33ce-42a7-84f3-64d0deffeb52';
  handle text; who uuid; i int:=0;
BEGIN
  IF current_database()<>'hocalist_meetup_phone_qa' THEN RAISE EXCEPTION 'Expected isolated QA database'; END IF;
  IF has_function_privilege('anon','hocalist.trusted_meetup_lookup(text)','EXECUTE')
    OR has_function_privilege('authenticated','hocalist.trusted_meetup_invite_account(uuid,text)','EXECUTE')
    OR has_table_privilege('authenticated','hocalist.trusted_meetup_invite_history','SELECT')
  THEN RAISE EXCEPTION 'Excessive trusted username privileges'; END IF;
  INSERT INTO hocalist.trusted_meetup_rollout VALUES(owner),(contact),(first_pending),(second_pending),(extra),(reporter)
    ON CONFLICT DO NOTHING;
  FOREACH who IN ARRAY ARRAY[owner,contact,first_pending,second_pending,extra,reporter] LOOP
    i:=i+1;
    PERFORM set_config('request.jwt.claim.sub',who::text,true);
    IF (hocalist.trusted_meetup_username('@Trust_Test_'||i)->>'username') IS DISTINCT FROM 'trust_test_'||i THEN
      RAISE EXCEPTION 'Username normalization failed';
    END IF;
  END LOOP;
  PERFORM set_config('request.jwt.claim.sub',owner::text,true);
  IF hocalist.trusted_meetup_lookup('trust_test') IS NOT NULL
    OR hocalist.trusted_meetup_lookup('trust_test_1') IS NOT NULL
    OR hocalist.trusted_meetup_lookup('@TRUST_TEST_2')->>'id' IS DISTINCT FROM contact::text
  THEN RAISE EXCEPTION 'Exact username lookup is incorrect'; END IF;
  BEGIN
    PERFORM hocalist.trusted_meetup_username('Trust_Test_2');
    RAISE EXCEPTION 'Case-insensitive duplicate handle accepted' USING ERRCODE='XX000';
  EXCEPTION WHEN raise_exception THEN NULL;
  END;
  PERFORM hocalist.trusted_meetup_invite_username(contact,'@trust_test_2');
  IF hocalist.trusted_meetup_settings()->>'slots_used' IS DISTINCT FROM '1' THEN
    RAISE EXCEPTION 'A pending outgoing invite must reserve one slot';
  END IF;
  PERFORM set_config('request.jwt.claim.sub',contact::text,true);
  IF hocalist.trusted_meetup_settings()->>'slots_used' IS DISTINCT FROM '0' THEN
    RAISE EXCEPTION 'Incoming invitation incorrectly reserved a slot';
  END IF;
  PERFORM hocalist.trusted_meetup_contact_action(owner,contact,'accept');
  PERFORM hocalist.trusted_meetup_allow_invites(false);
  IF hocalist.trusted_meetup_settings()->>'slots_used' IS DISTINCT FROM '1'
    OR jsonb_array_length(hocalist.trusted_meetup_settings()->'accepted')<>1 THEN
    RAISE EXCEPTION 'Accepting and pausing did not preserve the connection';
  END IF;
  PERFORM set_config('request.jwt.claim.sub',extra::text,true);
  SELECT replace(code::text,'-','') INTO handle FROM hocalist.trusted_meetup_settings_data WHERE user_id=contact;
  BEGIN
    PERFORM hocalist.trusted_meetup_invite(handle);
    RAISE EXCEPTION 'An older app bypassed the invitation switch' USING ERRCODE='XX000';
  EXCEPTION WHEN raise_exception THEN NULL;
  END;
  FOREACH who IN ARRAY ARRAY[first_pending,second_pending] LOOP
    PERFORM set_config('request.jwt.claim.sub',who::text,true);
    PERFORM hocalist.trusted_meetup_invite_username(owner,'@trust_test_1');
  END LOOP;
  PERFORM set_config('request.jwt.claim.sub',owner::text,true);
  PERFORM hocalist.trusted_meetup_invite_username(extra,'@trust_test_5');
  IF hocalist.trusted_meetup_settings()->>'slots_used' IS DISTINCT FROM '2' THEN
    RAISE EXCEPTION 'Unexpected slots before accepting an invitation';
  END IF;
  PERFORM hocalist.trusted_meetup_contact_action(first_pending,owner,'accept');
  BEGIN
    PERFORM hocalist.trusted_meetup_contact_action(second_pending,owner,'accept');
    RAISE EXCEPTION 'A pending invite exceeded recipient capacity' USING ERRCODE='XX000';
  EXCEPTION WHEN raise_exception THEN NULL;
  END;
  PERFORM set_config('request.jwt.claim.sub',reporter::text,true);
  BEGIN
    PERFORM hocalist.trusted_meetup_invite_username(owner,'@trust_test_1');
    RAISE EXCEPTION 'A full account accepted a new invite' USING ERRCODE='XX000';
  EXCEPTION WHEN raise_exception THEN NULL;
  END;
  PERFORM set_config('request.jwt.claim.sub',owner::text,true);
  PERFORM hocalist.trusted_meetup_contact_action(owner,extra,'remove');
  PERFORM hocalist.trusted_meetup_contact_action(second_pending,owner,'report');
  IF NOT EXISTS(SELECT 1 FROM hocalist.support_cases c WHERE c.reporter_id=owner AND c.body LIKE 'Unwanted Trusted Contacts invitation%') THEN
    RAISE EXCEPTION 'Reported invitation did not create a support case';
  END IF;
  PERFORM set_config('request.jwt.claim.sub',second_pending::text,true);
  BEGIN
    PERFORM hocalist.trusted_meetup_invite_username(owner,'@trust_test_1');
    RAISE EXCEPTION 'Reported sender could reinvite the reporter' USING ERRCODE='XX000';
  EXCEPTION WHEN raise_exception THEN NULL;
  END;
  PERFORM set_config('request.jwt.claim.sub',reporter::text,true);
  PERFORM hocalist.trusted_meetup_invite_username(owner,'@trust_test_1');
  IF (SELECT count(*) FROM hocalist.notifications n WHERE n.user_id=owner
    AND n.deep_link='hocalist://trusted-contacts/'||reporter::text)<>1 THEN
    RAISE EXCEPTION 'New invite did not queue exactly one inbox notification';
  END IF;
END $$;
ROLLBACK;
