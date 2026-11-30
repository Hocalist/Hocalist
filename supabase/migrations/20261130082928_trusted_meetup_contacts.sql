BEGIN;

CREATE TABLE hocalist.trusted_meetup_rollout (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE
);
ALTER TABLE hocalist.trusted_meetup_rollout ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON hocalist.trusted_meetup_rollout FROM PUBLIC,anon,authenticated,service_role;

CREATE FUNCTION hocalist.trusted_meetup_available(p_user uuid) RETURNS boolean
LANGUAGE sql STABLE SET search_path='' AS $$
  SELECT hocalist.notification_recipient_allowed(p_user)
    AND EXISTS(SELECT 1 FROM hocalist.trusted_meetup_rollout WHERE user_id=p_user)
$$;

CREATE TABLE hocalist.trusted_meetup_settings_data (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  code uuid NOT NULL UNIQUE DEFAULT gen_random_uuid(),
  enabled boolean NOT NULL DEFAULT false
);
CREATE TABLE hocalist.trusted_meetup_contacts (
  owner_id uuid NOT NULL REFERENCES hocalist.trusted_meetup_settings_data(user_id) ON DELETE CASCADE,
  contact_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  accepted_at timestamptz,
  PRIMARY KEY (owner_id, contact_id),
  CHECK (owner_id <> contact_id)
);
CREATE INDEX trusted_meetup_contacts_incoming ON hocalist.trusted_meetup_contacts(contact_id);
CREATE TABLE hocalist.trusted_meetup_alerts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  meeting_id uuid NOT NULL REFERENCES hocalist.meetings(id) ON DELETE CASCADE,
  revision_id uuid NOT NULL REFERENCES hocalist.meeting_schedule_revisions(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(),
  expires_at timestamptz NOT NULL,
  stopped_at timestamptz,
  latitude double precision,
  longitude double precision,
  located_at timestamptz
);
CREATE INDEX trusted_meetup_alerts_owner ON hocalist.trusted_meetup_alerts(owner_id, created_at DESC);
CREATE TABLE hocalist.trusted_meetup_recipients (
  alert_id uuid NOT NULL REFERENCES hocalist.trusted_meetup_alerts(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  seen_at timestamptz,
  PRIMARY KEY (alert_id, user_id)
);
CREATE INDEX trusted_meetup_recipients_user ON hocalist.trusted_meetup_recipients(user_id);

ALTER TABLE hocalist.trusted_meetup_settings_data ENABLE ROW LEVEL SECURITY;
ALTER TABLE hocalist.trusted_meetup_contacts ENABLE ROW LEVEL SECURITY;
ALTER TABLE hocalist.trusted_meetup_alerts ENABLE ROW LEVEL SECURITY;
ALTER TABLE hocalist.trusted_meetup_recipients ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON hocalist.trusted_meetup_settings_data,hocalist.trusted_meetup_contacts,
  hocalist.trusted_meetup_alerts,hocalist.trusted_meetup_recipients FROM PUBLIC,anon,authenticated,service_role;

CREATE FUNCTION hocalist.trusted_meetup_name(p_user uuid) RETURNS text
LANGUAGE sql STABLE SET search_path='' AS $$
  SELECT coalesce((
    SELECT nullif(btrim(p.display_name),'')
    FROM hocalist.memberships m JOIN hocalist.role_profiles p ON p.membership_id=m.id
    WHERE m.user_id=p_user AND m.status='active' AND nullif(btrim(p.display_name),'') IS NOT NULL
    ORDER BY m.role LIMIT 1
  ),'Hocalist member')
$$;

CREATE FUNCTION hocalist.trusted_meetup_pair_allowed(p_owner uuid,p_contact uuid) RETURNS boolean
LANGUAGE sql STABLE SET search_path='' AS $$
  SELECT hocalist.trusted_meetup_available(p_owner)
    AND hocalist.trusted_meetup_available(p_contact)
    AND NOT EXISTS (
      SELECT 1 FROM hocalist.conversation_blocks b WHERE b.revoked_at IS NULL AND b.account_wide
        AND ((b.blocker_user_id=p_owner AND b.blocked_user_id=p_contact)
          OR (b.blocker_user_id=p_contact AND b.blocked_user_id=p_owner))
    )
$$;

CREATE FUNCTION hocalist.trusted_meetup_device_ready(p_user uuid) RETURNS boolean
LANGUAGE sql STABLE SET search_path='' AS $$
  SELECT EXISTS(SELECT 1 FROM hocalist.push_devices d WHERE d.user_id=p_user
    AND d.enabled AND d.updated_at>now()-interval '30 days')
$$;

CREATE FUNCTION hocalist.trusted_meetup_recipient_allowed(p_alert uuid,p_user uuid) RETURNS boolean
LANGUAGE sql STABLE SET search_path='' AS $$
  SELECT EXISTS (
    SELECT 1 FROM hocalist.trusted_meetup_alerts a
    JOIN hocalist.trusted_meetup_recipients r ON r.alert_id=a.id AND r.user_id=p_user
    JOIN hocalist.trusted_meetup_contacts c ON c.owner_id=a.owner_id AND c.contact_id=r.user_id
    WHERE a.id=p_alert AND a.stopped_at IS NULL AND a.expires_at>now()
      AND c.accepted_at<=a.created_at AND hocalist.trusted_meetup_pair_allowed(a.owner_id,r.user_id)
  )
$$;

CREATE FUNCTION hocalist.trusted_meetup_settings() RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE me uuid:=auth.uid();
BEGIN
  IF me IS NULL OR NOT hocalist.trusted_meetup_available(me) THEN
    RAISE EXCEPTION 'Trusted contacts are unavailable for this account.';
  END IF;
  INSERT INTO hocalist.trusted_meetup_settings_data(user_id) VALUES(me) ON CONFLICT DO NOTHING;
  RETURN (
    SELECT jsonb_build_object('code',replace(s.code::text,'-',''),'enabled',s.enabled,
      'device_ready',hocalist.trusted_meetup_device_ready(me),
      'contacts',coalesce((
        SELECT jsonb_agg(jsonb_build_object('id',c.contact_id,'name',hocalist.trusted_meetup_name(c.contact_id),
          'status',CASE WHEN c.accepted_at IS NULL THEN 'Pending'
            WHEN hocalist.trusted_meetup_pair_allowed(me,c.contact_id)
              AND hocalist.trusted_meetup_device_ready(c.contact_id) THEN 'Ready'
            ELSE 'Notifications unavailable' END) ORDER BY c.contact_id)
        FROM hocalist.trusted_meetup_contacts c WHERE c.owner_id=me),'[]'::jsonb),
      'invitations',coalesce((
        SELECT jsonb_agg(jsonb_build_object('id',c.owner_id,'name',hocalist.trusted_meetup_name(c.owner_id)))
        FROM hocalist.trusted_meetup_contacts c WHERE c.contact_id=me AND c.accepted_at IS NULL
          AND hocalist.trusted_meetup_pair_allowed(c.owner_id,me)),'[]'::jsonb),
      'accepted',coalesce((
        SELECT jsonb_agg(jsonb_build_object('id',c.owner_id,'name',hocalist.trusted_meetup_name(c.owner_id)))
        FROM hocalist.trusted_meetup_contacts c WHERE c.contact_id=me AND c.accepted_at IS NOT NULL),'[]'::jsonb),
      'alerts',coalesce((
        SELECT jsonb_agg(jsonb_build_object('id',a.id,'sent',a.owner_id=me,'created_at',a.created_at)
          ORDER BY a.created_at DESC)
        FROM (
          SELECT a.id,a.owner_id,a.created_at FROM hocalist.trusted_meetup_alerts a
          WHERE a.owner_id=me AND a.stopped_at IS NULL AND a.expires_at>now()
          UNION ALL
          SELECT a.id,a.owner_id,a.created_at FROM hocalist.trusted_meetup_recipients r
          JOIN hocalist.trusted_meetup_alerts a ON a.id=r.alert_id
          WHERE r.user_id=me AND hocalist.trusted_meetup_recipient_allowed(a.id,me)
          ORDER BY created_at DESC LIMIT 20
        ) a),'[]'::jsonb))
    FROM hocalist.trusted_meetup_settings_data s WHERE s.user_id=me
  );
END
$$;

CREATE FUNCTION hocalist.trusted_meetup_invite(p_code text) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE me uuid:=auth.uid(); recipient uuid;
BEGIN
  IF me IS NULL OR NOT hocalist.trusted_meetup_available(me) THEN
    RAISE EXCEPTION 'Trusted contacts are unavailable for this account.';
  END IF;
  IF p_code ~ '^[a-fA-F0-9]{32}$' THEN
    SELECT user_id INTO recipient FROM hocalist.trusted_meetup_settings_data WHERE code=p_code::uuid;
  END IF;
  IF recipient IS NULL OR recipient=me OR NOT hocalist.trusted_meetup_pair_allowed(me,recipient) THEN
    RAISE EXCEPTION 'Couldn''t invite that contact. Check their Hocalist contact code.';
  END IF;
  INSERT INTO hocalist.trusted_meetup_settings_data(user_id) VALUES(me) ON CONFLICT DO NOTHING;
  PERFORM 1 FROM hocalist.trusted_meetup_settings_data WHERE user_id=me FOR UPDATE;
  IF EXISTS(SELECT 1 FROM hocalist.trusted_meetup_contacts WHERE owner_id=me AND contact_id=recipient) THEN RETURN; END IF;
  IF (SELECT count(*) FROM hocalist.trusted_meetup_contacts WHERE owner_id=me)>=3 THEN
    RAISE EXCEPTION 'You can add up to three contacts.';
  END IF;
  INSERT INTO hocalist.trusted_meetup_contacts(owner_id,contact_id) VALUES(me,recipient);
  PERFORM hocalist.notification_emit(recipient,md5('trusted-invite:'||me::text||':'||recipient::text)::uuid,
    'account_update',me,'Trusted contact invitation','Open Hocalist to review your invitation.',
    'hocalist://trusted-contacts/'||me::text,'{}'::jsonb);
END
$$;

CREATE FUNCTION hocalist.trusted_meetup_contact_action(p_owner uuid,p_contact uuid,p_action text) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE me uuid:=auth.uid();
BEGIN
  IF me IS NULL OR NOT (me=p_owner OR me=p_contact) THEN RAISE EXCEPTION 'Contact unavailable.'; END IF;
  IF p_action='accept' AND me=p_contact AND hocalist.trusted_meetup_pair_allowed(p_owner,me) THEN
    UPDATE hocalist.trusted_meetup_contacts SET accepted_at=now()
    WHERE owner_id=p_owner AND contact_id=me AND accepted_at IS NULL;
  ELSIF p_action='remove' THEN
    DELETE FROM hocalist.trusted_meetup_contacts WHERE owner_id=p_owner AND contact_id=p_contact;
  ELSE
    RAISE EXCEPTION 'Contact unavailable.';
  END IF;
END
$$;

CREATE FUNCTION hocalist.trusted_meetup_enable(p_enabled boolean) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE me uuid:=auth.uid();
BEGIN
  IF me IS NULL OR NOT hocalist.trusted_meetup_available(me) THEN
    RAISE EXCEPTION 'Trusted contacts are unavailable for this account.';
  END IF;
  INSERT INTO hocalist.trusted_meetup_settings_data(user_id) VALUES(me) ON CONFLICT DO NOTHING;
  PERFORM 1 FROM hocalist.trusted_meetup_settings_data WHERE user_id=me FOR UPDATE;
  IF p_enabled AND NOT EXISTS(
    SELECT 1 FROM hocalist.trusted_meetup_contacts c WHERE c.owner_id=me AND c.accepted_at IS NOT NULL
      AND hocalist.trusted_meetup_pair_allowed(me,c.contact_id) AND hocalist.trusted_meetup_device_ready(c.contact_id)
  ) THEN RAISE EXCEPTION 'At least one trusted contact must be ready.'; END IF;
  IF NOT p_enabled THEN
    UPDATE hocalist.trusted_meetup_alerts SET stopped_at=now(),latitude=NULL,longitude=NULL,located_at=NULL
      WHERE owner_id=me AND stopped_at IS NULL AND expires_at>now();
  END IF;
  UPDATE hocalist.trusted_meetup_settings_data SET enabled=p_enabled WHERE user_id=me;
END
$$;

CREATE FUNCTION hocalist.trusted_meetup_windows() RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
  SELECT jsonb_build_object('enabled',hocalist.trusted_meetup_available(auth.uid()) AND coalesce((SELECT enabled FROM hocalist.trusted_meetup_settings_data WHERE user_id=auth.uid()),false),
    'windows',coalesce(jsonb_agg(jsonb_build_object('meeting',m.id,
      'start',r.schedule_instant-interval '1 hour','end',r.schedule_instant+interval '2 hours')),'[]'::jsonb))
  FROM hocalist.meetings m JOIN hocalist.meeting_schedule_revisions r ON r.id=m.accepted_revision_id
  WHERE hocalist.trusted_meetup_available(auth.uid()) AND auth.uid() IN (m.buyer_user_id,m.seller_user_id)
    AND r.schedule_instant BETWEEN now()-interval '2 hours' AND now()+interval '2 hours'
    AND hocalist.meetup_participant_allowed(m.id,auth.uid())
$$;

CREATE FUNCTION hocalist.trusted_meetup_activate(p_meeting uuid) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE
  me uuid:=auth.uid(); a hocalist.trusted_meetup_alerts%ROWTYPE;
  peer uuid; revision uuid; recipient uuid; targets uuid[]; emitted uuid; count_sent int:=0;
BEGIN
  PERFORM 1 FROM hocalist.trusted_meetup_settings_data WHERE user_id=me AND enabled FOR UPDATE;
  IF NOT FOUND OR NOT hocalist.trusted_meetup_available(me) OR NOT hocalist.meetup_participant_allowed(p_meeting,me) THEN
    RAISE EXCEPTION 'The safety alert is unavailable for this meetup.';
  END IF;
  SELECT CASE WHEN m.buyer_user_id=me THEN m.seller_user_id ELSE m.buyer_user_id END,r.id
  INTO peer,revision FROM hocalist.meetings m JOIN hocalist.meeting_schedule_revisions r ON r.id=m.accepted_revision_id
    WHERE m.id=p_meeting AND now() BETWEEN r.schedule_instant-interval '1 hour' AND r.schedule_instant+interval '2 hours';
  IF NOT FOUND THEN RAISE EXCEPTION 'The safety alert is outside the meetup window.'; END IF;
  SELECT * INTO a FROM hocalist.trusted_meetup_alerts WHERE owner_id=me AND meeting_id=p_meeting
    AND stopped_at IS NULL AND expires_at>now() AND created_at>now()-interval '2 minutes'
    ORDER BY created_at DESC LIMIT 1;
  IF FOUND THEN
    RETURN jsonb_build_object('id',a.id,'expires_at',a.expires_at,'duplicate',true);
  END IF;
  SELECT array_agg(c.contact_id) INTO targets FROM hocalist.trusted_meetup_contacts c
  WHERE c.owner_id=me AND c.contact_id<>peer AND c.accepted_at IS NOT NULL
    AND hocalist.trusted_meetup_pair_allowed(me,c.contact_id) AND hocalist.trusted_meetup_device_ready(c.contact_id);
  IF targets IS NULL THEN RAISE EXCEPTION 'No trusted contact is ready for this meetup.'; END IF;
  UPDATE hocalist.trusted_meetup_alerts SET stopped_at=now(),latitude=NULL,longitude=NULL,located_at=NULL
    WHERE owner_id=me AND stopped_at IS NULL AND expires_at>now();
  INSERT INTO hocalist.trusted_meetup_alerts(owner_id,meeting_id,revision_id,expires_at)
    VALUES(me,p_meeting,revision,now()+interval '2 hours') RETURNING * INTO a;
  FOREACH recipient IN ARRAY targets LOOP
    INSERT INTO hocalist.trusted_meetup_recipients(alert_id,user_id) VALUES(a.id,recipient);
    SELECT hocalist.notification_emit(recipient,a.id,'account_update',a.id,'Hocalist safety alert',
      'Open Hocalist to view a trusted contact’s safety alert.',
      'hocalist://safety-alert/'||a.id::text,'{}'::jsonb) INTO emitted;
    IF emitted IS NULL THEN RAISE EXCEPTION 'The safety alert could not be queued.'; END IF;
    count_sent:=count_sent+1;
  END LOOP;
  RETURN jsonb_build_object('id',a.id,'expires_at',a.expires_at,'queued',count_sent);
END
$$;

CREATE FUNCTION hocalist.trusted_meetup_position(p_alert uuid,p_lat double precision,p_lon double precision) RETURNS boolean
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
  IF p_lat IS NULL OR p_lon IS NULL OR p_lat NOT BETWEEN -90 AND 90 OR p_lon NOT BETWEEN -180 AND 180
    THEN RETURN false; END IF;
  UPDATE hocalist.trusted_meetup_alerts a SET latitude=p_lat,longitude=p_lon,located_at=now()
    WHERE a.id=p_alert AND a.owner_id=auth.uid() AND a.stopped_at IS NULL AND a.expires_at>now()
      AND EXISTS(SELECT 1 FROM hocalist.trusted_meetup_recipients r WHERE r.alert_id=a.id
        AND hocalist.trusted_meetup_recipient_allowed(a.id,r.user_id));
  RETURN FOUND;
END
$$;

CREATE FUNCTION hocalist.trusted_meetup_stop(p_alert uuid) RETURNS void
LANGUAGE sql SECURITY DEFINER SET search_path='' AS $$
  UPDATE hocalist.trusted_meetup_alerts SET stopped_at=now(),latitude=NULL,longitude=NULL,located_at=NULL
  WHERE id=p_alert AND owner_id=auth.uid() AND stopped_at IS NULL
$$;

CREATE FUNCTION hocalist.trusted_meetup_ack(p_alert uuid) RETURNS boolean
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
  IF NOT hocalist.trusted_meetup_recipient_allowed(p_alert,auth.uid()) THEN RETURN false; END IF;
  UPDATE hocalist.trusted_meetup_recipients SET seen_at=coalesce(seen_at,now())
  WHERE alert_id=p_alert AND user_id=auth.uid();
  RETURN FOUND;
END
$$;

CREATE FUNCTION hocalist.trusted_meetup_alert_detail(p_alert uuid) RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
  SELECT CASE WHEN a.owner_id=auth.uid() THEN jsonb_build_object('sent',true,'expires_at',a.expires_at,'contacts',
    coalesce((SELECT jsonb_agg(jsonb_build_object('name',hocalist.trusted_meetup_name(r.user_id),'seen_at',r.seen_at))
      FROM hocalist.trusted_meetup_recipients r WHERE r.alert_id=a.id),'[]'::jsonb))
  ELSE jsonb_build_object('sent',false,'name',hocalist.trusted_meetup_name(a.owner_id),'time',s.schedule_instant,
    'place',coalesce(s.place_label,s.place_address),'expires_at',a.expires_at,
    'latitude',CASE WHEN a.located_at>now()-interval '5 minutes' THEN a.latitude END,
    'longitude',CASE WHEN a.located_at>now()-interval '5 minutes' THEN a.longitude END,
    'located_at',a.located_at,'seen_at',r.seen_at) END
  FROM hocalist.trusted_meetup_alerts a JOIN hocalist.meeting_schedule_revisions s ON s.id=a.revision_id
  LEFT JOIN hocalist.trusted_meetup_recipients r ON r.alert_id=a.id AND r.user_id=auth.uid()
  WHERE a.id=p_alert AND a.stopped_at IS NULL AND a.expires_at>now()
    AND ((a.owner_id=auth.uid() AND hocalist.trusted_meetup_available(auth.uid()))
      OR hocalist.trusted_meetup_recipient_allowed(a.id,auth.uid()))
$$;

CREATE FUNCTION hocalist.trusted_meetup_push_delivery_target(p_id uuid,p_lease uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
DECLARE target jsonb; n hocalist.notifications%ROWTYPE;
BEGIN
  target:=hocalist.push_delivery_target(p_id,p_lease);
  IF target IS NULL THEN RETURN NULL; END IF;
  SELECT * INTO n FROM hocalist.notifications WHERE id=(target->>'notification_id')::uuid;
  IF n.kind='account_update' AND n.deep_link='hocalist://safety-alert/'||n.source_id::text THEN
    IF NOT hocalist.trusted_meetup_recipient_allowed(n.source_id,n.user_id) THEN RETURN NULL; END IF;
    RETURN target || jsonb_build_object('safety_alert',true);
  END IF;
  RETURN target;
END
$$;
DO $$
DECLARE f regprocedure;
BEGIN
  FOR f IN SELECT p.oid::regprocedure FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
    WHERE n.nspname='hocalist' AND left(p.proname,15)='trusted_meetup_'
  LOOP EXECUTE format('REVOKE ALL ON FUNCTION %s FROM PUBLIC,anon,authenticated,service_role',f); END LOOP;
END
$$;
GRANT EXECUTE ON FUNCTION hocalist.trusted_meetup_settings(),hocalist.trusted_meetup_invite(text),
  hocalist.trusted_meetup_contact_action(uuid,uuid,text),hocalist.trusted_meetup_enable(boolean),
  hocalist.trusted_meetup_windows(),hocalist.trusted_meetup_activate(uuid),
  hocalist.trusted_meetup_position(uuid,double precision,double precision),hocalist.trusted_meetup_stop(uuid),
  hocalist.trusted_meetup_ack(uuid),hocalist.trusted_meetup_alert_detail(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION hocalist.trusted_meetup_push_delivery_target(uuid,uuid) TO service_role;

COMMIT;
