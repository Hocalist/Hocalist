CREATE TABLE hocalist.meetup_safety_rollout (
  singleton boolean PRIMARY KEY DEFAULT true CHECK (singleton),
  sharing_enabled boolean NOT NULL DEFAULT false,
  pilot_users uuid[] NOT NULL DEFAULT '{}',
  require_vehicles boolean NOT NULL DEFAULT false
);
INSERT INTO hocalist.meetup_safety_rollout DEFAULT VALUES;
ALTER TABLE hocalist.meetup_safety_rollout ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON hocalist.meetup_safety_rollout FROM PUBLIC,anon,authenticated,service_role;

CREATE FUNCTION hocalist.meetup_sharing_available(p_user uuid)
RETURNS boolean LANGUAGE sql STABLE SET search_path='' AS $$
  SELECT coalesce((SELECT sharing_enabled OR p_user=ANY(pilot_users)
    FROM hocalist.meetup_safety_rollout WHERE singleton),false)
$$;

CREATE TABLE hocalist.meetup_vehicle_details (
  user_id uuid PRIMARY KEY REFERENCES hocalist.profiles(id) ON DELETE CASCADE,
  color text NOT NULL CHECK (length(btrim(color)) BETWEEN 1 AND 40),
  make text NOT NULL CHECK (length(btrim(make)) BETWEEN 1 AND 60),
  model text NOT NULL CHECK (length(btrim(model)) BETWEEN 1 AND 60),
  share_vehicle boolean NOT NULL DEFAULT false,
  share_profile boolean NOT NULL DEFAULT false
);

CREATE TABLE hocalist.meetup_safety_shares (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  meeting_id uuid NOT NULL REFERENCES hocalist.meetings(id) ON DELETE CASCADE,
  owner_id uuid NOT NULL REFERENCES hocalist.profiles(id) ON DELETE CASCADE,
  revision_id uuid NOT NULL REFERENCES hocalist.meeting_schedule_revisions(id) ON DELETE CASCADE,
  link_hash bytea NOT NULL UNIQUE,
  expires_at timestamptz NOT NULL,
  live_location boolean NOT NULL DEFAULT false,
  latitude double precision CHECK (latitude BETWEEN -90 AND 90),
  longitude double precision CHECK (longitude BETWEEN -180 AND 180),
  located_at timestamptz,
  UNIQUE (meeting_id, owner_id)
);

ALTER TABLE hocalist.meetup_vehicle_details ENABLE ROW LEVEL SECURITY;
ALTER TABLE hocalist.meetup_safety_shares ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON hocalist.meetup_vehicle_details,hocalist.meetup_safety_shares
  FROM PUBLIC,anon,authenticated,service_role;

CREATE FUNCTION hocalist.meetup_vehicle_details_get() RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
  SELECT jsonb_build_object('color',color,'make',make,'model',model,
    'share_vehicle',share_vehicle,'share_profile',share_profile)
  FROM hocalist.meetup_vehicle_details WHERE user_id=auth.uid()
$$;

CREATE FUNCTION hocalist.meetup_vehicle_details_save(
  p_color text,p_make text,p_model text,p_share_vehicle boolean,p_share_profile boolean
) RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE actor uuid:=auth.uid();
BEGIN
  IF actor IS NULL OR NOT EXISTS(SELECT 1 FROM hocalist.profiles WHERE id=actor) THEN
    RAISE EXCEPTION 'authentication_required' USING ERRCODE='42501';
  END IF;
  IF coalesce(length(btrim(p_color)),0) NOT BETWEEN 1 AND 40 OR
     coalesce(length(btrim(p_make)),0) NOT BETWEEN 1 AND 60 OR
     coalesce(length(btrim(p_model)),0) NOT BETWEEN 1 AND 60 OR
     concat(p_color,p_make,p_model) ~ '[[:cntrl:]]' THEN
    RAISE EXCEPTION 'invalid_vehicle_details' USING ERRCODE='22023';
  END IF;
  INSERT INTO hocalist.meetup_vehicle_details VALUES(
    actor,btrim(p_color),btrim(p_make),btrim(p_model),coalesce(p_share_vehicle,false),coalesce(p_share_profile,false))
  ON CONFLICT(user_id) DO UPDATE SET color=excluded.color,make=excluded.make,model=excluded.model,
    share_vehicle=excluded.share_vehicle,share_profile=excluded.share_profile;
END $$;

CREATE FUNCTION hocalist.require_buyer_vehicle_for_offer() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
  IF EXISTS (SELECT 1 FROM hocalist.meetup_safety_rollout WHERE singleton AND require_vehicles) AND
     NEW.purchase_offer_id IS NOT NULL AND NEW.purchase_offer_id IS DISTINCT FROM OLD.purchase_offer_id AND
     NOT EXISTS(SELECT 1 FROM hocalist.meetup_vehicle_details WHERE user_id=NEW.buyer_user_id) THEN
    RAISE EXCEPTION 'vehicle_details_required' USING ERRCODE='P0001';
  END IF;
  RETURN NEW;
END $$;

CREATE TRIGGER require_buyer_vehicle_for_offer BEFORE UPDATE OF purchase_offer_id ON hocalist.requests
FOR EACH ROW EXECUTE FUNCTION hocalist.require_buyer_vehicle_for_offer();

CREATE FUNCTION hocalist.require_seller_vehicle_for_message() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
  IF EXISTS (SELECT 1 FROM hocalist.meetup_safety_rollout WHERE singleton AND require_vehicles) AND
     NEW.kind IN ('text','attachment') AND EXISTS (
    SELECT 1 FROM hocalist.conversation_members
    WHERE conversation_id=NEW.conversation_id AND user_id=NEW.sender_user_id AND role='seller'
      AND profile_id=NEW.sender_profile_id AND revoked_at IS NULL
  ) AND NOT EXISTS(SELECT 1 FROM hocalist.meetup_vehicle_details WHERE user_id=NEW.sender_user_id) THEN
    RAISE EXCEPTION 'vehicle_details_required' USING ERRCODE='P0001';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER require_seller_vehicle_for_message BEFORE INSERT ON hocalist.conversation_messages
FOR EACH ROW EXECUTE FUNCTION hocalist.require_seller_vehicle_for_message();

CREATE FUNCTION hocalist.meetup_participant_allowed(p_meeting uuid,p_owner uuid)
RETURNS boolean LANGUAGE sql STABLE SET search_path='' AS $$
  SELECT EXISTS(
    SELECT 1 FROM hocalist.meetings m
    JOIN hocalist.meeting_schedule_revisions r ON r.id=m.accepted_revision_id AND r.meeting_id=m.id
    WHERE m.id=p_meeting AND p_owner IN (m.buyer_user_id,m.seller_user_id)
      AND m.status IN ('accepted','reschedule_proposed') AND r.status='accepted'
      AND EXISTS (
        SELECT 1 FROM hocalist.memberships a WHERE a.user_id=p_owner AND a.status='active'
          AND ((p_owner=m.buyer_user_id AND a.role='buyer') OR (p_owner=m.seller_user_id AND a.role='seller'))
      )
      AND NOT EXISTS(
        SELECT 1 FROM hocalist.conversation_blocks b WHERE b.revoked_at IS NULL
          AND (b.conversation_id=m.conversation_id OR b.account_wide)
          AND ((b.blocker_user_id=m.buyer_user_id AND b.blocked_user_id=m.seller_user_id)
            OR (b.blocker_user_id=m.seller_user_id AND b.blocked_user_id=m.buyer_user_id))
      )
  )
$$;

CREATE FUNCTION hocalist.meetup_share_allowed(p_meeting uuid,p_owner uuid)
RETURNS boolean LANGUAGE sql STABLE SET search_path='' AS $$
  SELECT hocalist.meetup_sharing_available(p_owner) AND hocalist.meetup_participant_allowed(p_meeting,p_owner)
    AND EXISTS(
      SELECT 1 FROM hocalist.meetings m
      JOIN hocalist.meeting_schedule_revisions r ON r.id=m.accepted_revision_id
      WHERE m.id=p_meeting AND r.schedule_date=(now() AT TIME ZONE r.schedule_timezone)::date
        AND NOT EXISTS(SELECT 1 FROM hocalist.sale_confirmations WHERE meeting_id=m.id)
    )
$$;

CREATE FUNCTION hocalist.meetup_share_link_allowed(p_meeting uuid,p_owner uuid,p_live boolean)
RETURNS boolean LANGUAGE sql STABLE SET search_path='' AS $$
  SELECT hocalist.meetup_share_allowed(p_meeting,p_owner)
    OR (p_live AND hocalist.meetup_sharing_available(p_owner)
      AND hocalist.meetup_participant_allowed(p_meeting,p_owner) AND EXISTS (
      SELECT 1 FROM hocalist.sale_confirmations c
      WHERE c.meeting_id=p_meeting AND c.confirmed_at + interval '10 hours' > now()
    ))
$$;

CREATE FUNCTION hocalist.meetup_counterpart_vehicle(p_meeting uuid)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
  SELECT jsonb_build_object('color',v.color,'make',v.make,'model',v.model,
    'visible_until',(r.schedule_date+1)::timestamp AT TIME ZONE r.schedule_timezone)
  FROM hocalist.meetings m
  JOIN hocalist.meeting_schedule_revisions r ON r.id=m.accepted_revision_id
  JOIN hocalist.meetup_vehicle_details v ON v.user_id=CASE
    WHEN auth.uid()=m.buyer_user_id THEN m.seller_user_id ELSE m.buyer_user_id END
  WHERE m.id=p_meeting AND hocalist.meetup_sharing_available(auth.uid())
    AND hocalist.meetup_participant_allowed(m.id,auth.uid())
    AND r.schedule_date=(now() AT TIME ZONE r.schedule_timezone)::date
$$;

CREATE FUNCTION hocalist.meetup_share_create(p_meeting uuid,p_live boolean)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE
  actor uuid:=auth.uid();
  accepted uuid;
  next_midnight timestamptz;
  token text:=encode(extensions.gen_random_bytes(32),'hex');
  share hocalist.meetup_safety_shares%ROWTYPE;
BEGIN
  SELECT m.accepted_revision_id,((r.schedule_date+1)::timestamp AT TIME ZONE r.schedule_timezone)
  INTO accepted,next_midnight
  FROM hocalist.meetings m JOIN hocalist.meeting_schedule_revisions r ON r.id=m.accepted_revision_id
  WHERE m.id=p_meeting AND actor IN (m.buyer_user_id,m.seller_user_id)
  FOR SHARE OF m;
  IF NOT FOUND OR NOT hocalist.meetup_share_allowed(p_meeting,actor) THEN
    RAISE EXCEPTION 'meetup_share_unavailable' USING ERRCODE='42501';
  END IF;
  INSERT INTO hocalist.meetup_safety_shares(meeting_id,owner_id,revision_id,link_hash,expires_at,live_location)
  VALUES(p_meeting,actor,accepted,sha256(convert_to(token,'UTF8')),
    least(now()+interval '2 hours',next_midnight),coalesce(p_live,false))
  ON CONFLICT (meeting_id,owner_id) DO UPDATE SET
    id=excluded.id,revision_id=excluded.revision_id,link_hash=excluded.link_hash,
    expires_at=excluded.expires_at,live_location=excluded.live_location,latitude=null,longitude=null,located_at=null
  RETURNING * INTO share;
  RETURN jsonb_build_object('id',share.id,'token',token,'expires_at',share.expires_at);
END $$;

CREATE FUNCTION hocalist.meetup_share_position(p_id uuid,p_lat double precision,p_lon double precision)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
  IF p_lat IS NULL OR p_lat NOT BETWEEN -90 AND 90 OR p_lon IS NULL OR p_lon NOT BETWEEN -180 AND 180 THEN
    RETURN false;
  END IF;
  UPDATE hocalist.meetup_safety_shares s SET latitude=p_lat,longitude=p_lon,located_at=now()
  FROM hocalist.meetings m
  WHERE s.id=p_id AND s.owner_id=auth.uid() AND m.id=s.meeting_id AND m.accepted_revision_id=s.revision_id
    AND s.live_location AND s.expires_at>now() AND hocalist.meetup_share_link_allowed(s.meeting_id,s.owner_id,true);
  RETURN FOUND;
END $$;

CREATE FUNCTION hocalist.meetup_share_stop(p_meeting uuid) RETURNS void
LANGUAGE sql SECURITY DEFINER SET search_path='' AS $$
  DELETE FROM hocalist.meetup_safety_shares WHERE meeting_id=p_meeting AND owner_id=auth.uid()
$$;

CREATE FUNCTION hocalist.meetup_share_active(p_meeting uuid) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
  SELECT EXISTS (
    SELECT 1 FROM hocalist.meetup_safety_shares s JOIN hocalist.meetings m ON m.id=s.meeting_id
    WHERE s.meeting_id=p_meeting AND s.owner_id=auth.uid()
      AND s.revision_id=m.accepted_revision_id AND s.expires_at>now()
      AND hocalist.meetup_share_link_allowed(s.meeting_id,s.owner_id,s.live_location)
  )
$$;

CREATE FUNCTION hocalist.meetup_active_live_shares()
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
  SELECT coalesce(jsonb_agg(jsonb_build_object('id',s.id,'meeting',m.id,'expires_at',s.expires_at,
    'place',coalesce(r.place_label,r.place_address),'time',r.schedule_instant) ORDER BY r.schedule_instant),'[]'::jsonb)
  FROM hocalist.meetup_safety_shares s
  JOIN hocalist.meetings m ON m.id=s.meeting_id AND m.accepted_revision_id=s.revision_id
  JOIN hocalist.meeting_schedule_revisions r ON r.id=s.revision_id
  WHERE s.owner_id=auth.uid() AND s.live_location AND s.expires_at>now()
    AND hocalist.meetup_share_link_allowed(s.meeting_id,s.owner_id,true)
$$;

CREATE FUNCTION hocalist.meetup_share_view(p_token text) RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
  SELECT jsonb_strip_nulls(jsonb_build_object(
    'time',r.schedule_instant,'timezone',r.schedule_timezone,'place',coalesce(r.place_label,r.place_address),
    'expires_at',s.expires_at,'live_location',s.live_location,'updated_at',s.located_at,
    'latitude',CASE WHEN s.located_at>now()-interval '2 minutes' THEN s.latitude END,
    'longitude',CASE WHEN s.located_at>now()-interval '2 minutes' THEN s.longitude END,
    'counterpart_role',peer.role,
    'display_name',CASE WHEN v.share_profile THEN rp.display_name END,
    'vehicle',CASE WHEN v.share_vehicle AND r.schedule_date=(now() AT TIME ZONE r.schedule_timezone)::date
      THEN jsonb_build_object('color',v.color,'make',v.make,'model',v.model) END,
    'photo_owner',CASE WHEN v.share_profile AND rp.image_media_id IS NOT NULL THEN peer.user_id END,
    'photo_media',CASE WHEN v.share_profile THEN rp.image_media_id END
  ))
  FROM hocalist.meetup_safety_shares s
  JOIN hocalist.meetings m ON m.id=s.meeting_id AND m.accepted_revision_id=s.revision_id
  JOIN hocalist.meeting_schedule_revisions r ON r.id=s.revision_id
  LEFT JOIN hocalist.memberships peer ON peer.status='active' AND
    ((s.owner_id=m.buyer_user_id AND peer.user_id=m.seller_user_id AND peer.role='seller')
     OR (s.owner_id=m.seller_user_id AND peer.user_id=m.buyer_user_id AND peer.role='buyer'))
  LEFT JOIN hocalist.role_profiles rp ON rp.membership_id=peer.id
  LEFT JOIN hocalist.meetup_vehicle_details v ON v.user_id=peer.user_id
  WHERE p_token ~ '^[0-9a-f]{64}$' AND s.link_hash=sha256(convert_to(p_token,'UTF8'))
    AND s.expires_at>now() AND hocalist.meetup_share_link_allowed(s.meeting_id,s.owner_id,s.live_location)
$$;

CREATE FUNCTION hocalist.clear_ended_meetup_shares() RETURNS trigger
LANGUAGE plpgsql SET search_path='' AS $$
BEGIN
  IF TG_TABLE_NAME='sale_confirmations' THEN
    UPDATE hocalist.meetup_safety_shares SET expires_at=NEW.confirmed_at + interval '10 hours'
    WHERE meeting_id=NEW.meeting_id AND live_location AND expires_at>NEW.confirmed_at;
    DELETE FROM hocalist.meetup_safety_shares
    WHERE meeting_id=NEW.meeting_id AND (NOT live_location OR expires_at<=NEW.confirmed_at);
  ELSIF NEW.status NOT IN ('accepted','reschedule_proposed') OR NEW.accepted_revision_id IS DISTINCT FROM OLD.accepted_revision_id THEN
    DELETE FROM hocalist.meetup_safety_shares WHERE meeting_id=NEW.id;
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER clear_updated_meetup_shares AFTER UPDATE OF status,accepted_revision_id ON hocalist.meetings
FOR EACH ROW EXECUTE FUNCTION hocalist.clear_ended_meetup_shares();
CREATE TRIGGER clear_completed_meetup_shares AFTER INSERT ON hocalist.sale_confirmations
FOR EACH ROW EXECUTE FUNCTION hocalist.clear_ended_meetup_shares();

REVOKE ALL ON FUNCTION hocalist.meetup_vehicle_details_get(),
  hocalist.meetup_sharing_available(uuid),
  hocalist.meetup_vehicle_details_save(text,text,text,boolean,boolean),
  hocalist.require_buyer_vehicle_for_offer(),hocalist.require_seller_vehicle_for_message(),
  hocalist.meetup_participant_allowed(uuid,uuid),hocalist.meetup_share_allowed(uuid,uuid),
  hocalist.meetup_share_link_allowed(uuid,uuid,boolean),hocalist.meetup_counterpart_vehicle(uuid),
  hocalist.meetup_share_create(uuid,boolean),hocalist.meetup_active_live_shares(),
  hocalist.meetup_share_position(uuid,double precision,double precision),
  hocalist.meetup_share_stop(uuid),hocalist.meetup_share_active(uuid),hocalist.meetup_share_view(text),
  hocalist.clear_ended_meetup_shares() FROM PUBLIC,anon,authenticated,service_role;

GRANT EXECUTE ON FUNCTION hocalist.meetup_vehicle_details_get(),
  hocalist.meetup_vehicle_details_save(text,text,text,boolean,boolean),
  hocalist.meetup_share_create(uuid,boolean),hocalist.meetup_share_position(uuid,double precision,double precision),
  hocalist.meetup_share_stop(uuid),hocalist.meetup_share_active(uuid),
  hocalist.meetup_counterpart_vehicle(uuid),hocalist.meetup_active_live_shares() TO authenticated;
GRANT EXECUTE ON FUNCTION hocalist.meetup_share_view(text) TO service_role;

DO $$
BEGIN
  IF to_regprocedure('cron.schedule(text,text,text)') IS NOT NULL THEN
    PERFORM cron.schedule('hocalist-clear-expired-meetup-shares','*/15 * * * *',
      'DELETE FROM hocalist.meetup_safety_shares WHERE expires_at <= now()');
  END IF;
END $$;
