-- Run only on the isolated Android meetup QA database. All fixture changes roll back.
BEGIN;
-- Production ordinary queueing skips safety alerts. Prove this path is independent.
ALTER TABLE hocalist.notifications DISABLE TRIGGER hocalist_notification_queue_insert;
DO $$
DECLARE
  meeting uuid:='4e52b521-9ef3-43a7-b9fe-11d6b56a5387';
  trusted uuid:='4232efbe-ff89-4480-876d-a93c63b09846';
  stranger uuid:='d33bc69f-9598-44a6-a6da-4ccdf9483550';
  spare uuid:='17e93d85-7c2b-4b2f-a003-b4c2853ba112';
  extra uuid:='dcc13163-33ce-42a7-84f3-64d0deffeb52';
  buyer uuid; seller uuid; sender uuid; peer uuid; revision uuid; code text;
  result jsonb; alert uuid; receipt uuid; lease uuid:=gen_random_uuid(); delivery uuid;
BEGIN
  IF current_database()<>'hocalist_meetup_phone_qa' THEN
    RAISE EXCEPTION 'The isolated meetup QA database is required.';
  END IF;
  IF has_table_privilege('authenticated','hocalist.trusted_meetup_alerts','SELECT')
     OR has_function_privilege('anon','hocalist.trusted_meetup_alert_detail(uuid)','EXECUTE')
     OR has_function_privilege('authenticated','hocalist.trusted_meetup_push_delivery_target(uuid,uuid)','EXECUTE') THEN
    RAISE EXCEPTION 'Overbroad alert privileges';
  END IF;
  SELECT buyer_user_id,seller_user_id,accepted_revision_id INTO STRICT buyer,seller,revision
    FROM hocalist.meetings WHERE id=meeting;
  DELETE FROM hocalist.trusted_meetup_contacts c WHERE c.owner_id IN (buyer,seller,trusted,stranger,spare,extra)
    AND c.contact_id IN (buyer,seller,trusted,stranger,spare,extra);
  DELETE FROM hocalist.trusted_meetup_invite_history c WHERE c.owner_id IN (buyer,seller,trusted,stranger,spare,extra)
    AND c.contact_id IN (buyer,seller,trusted,stranger,spare,extra);
  DELETE FROM hocalist.trusted_meetup_rollout WHERE user_id=stranger;
  PERFORM set_config('request.jwt.claim.sub',stranger::text,true);
  BEGIN
    PERFORM hocalist.trusted_meetup_settings();
    RAISE EXCEPTION 'A user outside the pilot accessed settings' USING ERRCODE='XX000';
  EXCEPTION WHEN raise_exception THEN NULL;
  END;
  INSERT INTO hocalist.trusted_meetup_rollout(user_id)
    SELECT unnest(ARRAY[buyer,seller,trusted,spare,extra]) ON CONFLICT DO NOTHING;
  INSERT INTO hocalist.push_devices(id,user_id,installation_secret_hash,token,platform,enabled)
    SELECT gen_random_uuid(),u,md5(u::text),'synthetic-local-trusted-test-'||u,'android',true
    FROM unnest(ARRAY[trusted,buyer,seller]) AS u;
  PERFORM set_config('request.jwt.claim.sub',trusted::text,true);
  code:=hocalist.trusted_meetup_settings()->>'code';
  FOREACH sender IN ARRAY ARRAY[buyer,seller] LOOP
    peer:=CASE WHEN sender=buyer THEN seller ELSE buyer END;
    PERFORM set_config('request.jwt.claim.sub',sender::text,true);
    PERFORM hocalist.trusted_meetup_invite(code);
    IF hocalist.trusted_meetup_settings()#>>'{contacts,0,status}'<>'Pending' THEN
      RAISE EXCEPTION 'Invitation should remain pending until accepted';
    END IF;
    BEGIN
      PERFORM hocalist.trusted_meetup_enable(true);
      RAISE EXCEPTION 'Pending contacts armed the gesture' USING ERRCODE='XX000';
    EXCEPTION WHEN raise_exception THEN NULL;
    END;
    BEGIN
      PERFORM hocalist.trusted_meetup_contact_action(sender,trusted,'accept');
      RAISE EXCEPTION 'Sender accepted their own invitation' USING ERRCODE='XX000';
    EXCEPTION WHEN raise_exception THEN NULL;
    END;
    PERFORM set_config('request.jwt.claim.sub',trusted::text,true);
    IF NOT EXISTS(SELECT 1 FROM jsonb_array_elements(hocalist.trusted_meetup_settings()->'invitations') i WHERE i->>'id'=sender::text)
      THEN RAISE EXCEPTION 'Invitation missing from contact account'; END IF;
    PERFORM hocalist.trusted_meetup_contact_action(sender,trusted,'accept');
    PERFORM set_config('request.jwt.claim.sub',peer::text,true);
    code:=hocalist.trusted_meetup_settings()->>'code';
    PERFORM set_config('request.jwt.claim.sub',sender::text,true);
    PERFORM hocalist.trusted_meetup_invite(code);
    PERFORM set_config('request.jwt.claim.sub',peer::text,true);
    PERFORM hocalist.trusted_meetup_contact_action(sender,peer,'accept');
    PERFORM set_config('request.jwt.claim.sub',spare::text,true);
    code:=hocalist.trusted_meetup_settings()->>'code';
    PERFORM set_config('request.jwt.claim.sub',sender::text,true);
    PERFORM hocalist.trusted_meetup_invite(code);
    PERFORM set_config('request.jwt.claim.sub',extra::text,true);
    code:=hocalist.trusted_meetup_settings()->>'code';
    PERFORM set_config('request.jwt.claim.sub',sender::text,true);
    BEGIN
      PERFORM hocalist.trusted_meetup_invite(code);
      RAISE EXCEPTION 'More than three contact slots were allowed' USING ERRCODE='XX000';
    EXCEPTION WHEN raise_exception THEN NULL;
    END;
    PERFORM hocalist.trusted_meetup_enable(true);
    UPDATE hocalist.meeting_schedule_revisions SET schedule_instant=now()+interval '3 hours' WHERE id=revision;
    BEGIN
      PERFORM hocalist.trusted_meetup_activate(meeting);
      RAISE EXCEPTION 'Alert created outside the meetup window' USING ERRCODE='XX000';
    EXCEPTION WHEN raise_exception THEN NULL;
    END;
    UPDATE hocalist.meeting_schedule_revisions SET schedule_instant=now()+interval '20 minutes' WHERE id=revision;
    result:=hocalist.trusted_meetup_activate(meeting);
    alert:=(result->>'id')::uuid;
    IF (result->>'queued')::int<>1 OR (hocalist.trusted_meetup_activate(meeting)->>'duplicate')::boolean IS DISTINCT FROM true THEN
      RAISE EXCEPTION 'Wrong recipient count or duplicate gesture dispatched again';
    END IF;
    IF NOT hocalist.trusted_meetup_position(alert,28.5,-81.4) THEN
      RAISE EXCEPTION 'Sender could not update alert location';
    END IF;
    SELECT id INTO STRICT receipt FROM hocalist.notifications WHERE source_id=alert AND user_id=trusted
      AND payload='{}'::jsonb AND title='Hocalist safety alert';
    IF (SELECT count(*) FROM hocalist.notifications WHERE source_id=alert)<>1 THEN
      RAISE EXCEPTION 'Alert was queued for someone other than the ready trusted contact';
    END IF;
    UPDATE hocalist.push_deliveries SET status='sending',lease_token=lease,lease_until=now()+interval '90 seconds'
      WHERE notification_id=receipt RETURNING id INTO STRICT delivery;
    IF (hocalist.trusted_meetup_push_delivery_target(delivery,lease)->>'safety_alert')::boolean IS DISTINCT FROM true THEN
      RAISE EXCEPTION 'Push queue did not recognize the safety alert';
    END IF;
    PERFORM set_config('request.jwt.claim.sub',stranger::text,true);
    IF hocalist.trusted_meetup_alert_detail(alert) IS NOT NULL OR hocalist.trusted_meetup_ack(alert)
       OR hocalist.trusted_meetup_position(alert,1,1) THEN
      RAISE EXCEPTION 'An unrelated account accessed a protected alert';
    END IF;
    PERFORM set_config('request.jwt.claim.sub',peer::text,true);
    IF hocalist.trusted_meetup_alert_detail(alert) IS NOT NULL THEN
      RAISE EXCEPTION 'The meetup counterpart could see the alert';
    END IF;
    PERFORM set_config('request.jwt.claim.sub',trusted::text,true);
    result:=hocalist.trusted_meetup_alert_detail(alert);
    IF (result->>'latitude')::numeric IS DISTINCT FROM 28.5 OR NOT hocalist.trusted_meetup_ack(alert) THEN
      RAISE EXCEPTION 'Accepted contact could not view or acknowledge the alert';
    END IF;
    PERFORM set_config('request.jwt.claim.sub',sender::text,true);
    IF hocalist.trusted_meetup_alert_detail(alert)#>>'{contacts,0,seen_at}' IS NULL THEN
      RAISE EXCEPTION 'Sender cannot see acknowledgment';
    END IF;
    PERFORM hocalist.trusted_meetup_contact_action(sender,trusted,'remove');
    IF hocalist.trusted_meetup_push_delivery_target(delivery,lease) IS NOT NULL THEN
      RAISE EXCEPTION 'Queued push still eligible after revocation';
    END IF;
    PERFORM set_config('request.jwt.claim.sub',trusted::text,true);
    IF hocalist.trusted_meetup_alert_detail(alert) IS NOT NULL THEN
      RAISE EXCEPTION 'Revoked contact still has access';
    END IF;
    PERFORM set_config('request.jwt.claim.sub',sender::text,true);
    PERFORM hocalist.trusted_meetup_stop(alert);
    IF EXISTS(SELECT 1 FROM hocalist.trusted_meetup_alerts a WHERE a.id=alert AND (a.latitude IS NOT NULL OR a.stopped_at IS NULL)) THEN
      RAISE EXCEPTION 'Stopping alerts failed to clear location';
    END IF;
    PERFORM set_config('request.jwt.claim.sub',trusted::text,true);
    code:=hocalist.trusted_meetup_settings()->>'code';
  END LOOP;
END
$$;
ROLLBACK;
