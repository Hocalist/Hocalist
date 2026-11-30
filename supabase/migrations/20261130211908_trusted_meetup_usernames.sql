BEGIN;

ALTER TABLE hocalist.trusted_meetup_settings_data
  ADD COLUMN username text UNIQUE CHECK (username IS NULL OR username ~ '^[a-z0-9_]{3,24}$'),
  ADD COLUMN allow_invites boolean NOT NULL DEFAULT true;

CREATE TABLE hocalist.trusted_meetup_invite_history (
  owner_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  contact_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  invited_at timestamptz NOT NULL DEFAULT now(),
  reported boolean NOT NULL DEFAULT false,
  PRIMARY KEY (owner_id,contact_id)
);
CREATE TABLE hocalist.trusted_meetup_lookup_budget (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  minute timestamptz NOT NULL,
  attempts integer NOT NULL
);
ALTER TABLE hocalist.trusted_meetup_invite_history ENABLE ROW LEVEL SECURITY;
ALTER TABLE hocalist.trusted_meetup_lookup_budget ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON hocalist.trusted_meetup_invite_history,hocalist.trusted_meetup_lookup_budget FROM PUBLIC,anon,authenticated,service_role;

CREATE FUNCTION hocalist.trusted_meetup_normalize(p_username text) RETURNS text
LANGUAGE sql IMMUTABLE SET search_path='' AS $$
  SELECT lower(regexp_replace(btrim(p_username),'^@',''))
$$;

CREATE FUNCTION hocalist.trusted_meetup_slot_count(p_user uuid) RETURNS integer
LANGUAGE sql STABLE SET search_path='' AS $$
  SELECT count(*)::int FROM (
    SELECT contact_id AS other_id FROM hocalist.trusted_meetup_contacts WHERE owner_id=p_user
    UNION
    SELECT owner_id FROM hocalist.trusted_meetup_contacts WHERE contact_id=p_user AND accepted_at IS NOT NULL
  ) peers
$$;

CREATE FUNCTION hocalist.trusted_meetup_lock_contacts(p_first uuid,p_second uuid) RETURNS void
LANGUAGE sql SET search_path='' AS $$
  SELECT FROM hocalist.profiles WHERE id IN (p_first,p_second) ORDER BY id FOR UPDATE
$$;

CREATE FUNCTION hocalist.trusted_meetup_username(p_username text DEFAULT NULL) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE me uuid:=auth.uid(); handle text:=hocalist.trusted_meetup_normalize(p_username);
BEGIN
  IF NOT coalesce(hocalist.trusted_meetup_available(me),false) THEN RETURN NULL; END IF;
  IF p_username IS NOT NULL THEN
    IF handle !~ '^[a-z0-9_]{3,24}$' THEN
      RAISE EXCEPTION 'Use 3 to 24 letters, numbers, or underscores.';
    END IF;
    PERFORM hocalist.trusted_meetup_lock_contacts(me,NULL);
    BEGIN
      INSERT INTO hocalist.trusted_meetup_settings_data(user_id,username) VALUES(me,handle)
      ON CONFLICT(user_id) DO UPDATE SET username=EXCLUDED.username;
    EXCEPTION WHEN unique_violation THEN RAISE EXCEPTION 'That username is already taken.';
    END;
  END IF;
  RETURN jsonb_build_object('username',(SELECT username FROM hocalist.trusted_meetup_settings_data WHERE user_id=me));
END
$$;

CREATE FUNCTION hocalist.trusted_meetup_lookup(p_username text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE me uuid:=auth.uid(); handle text:=hocalist.trusted_meetup_normalize(p_username);
  recipient uuid; calls integer; avatar uuid;
BEGIN
  IF NOT coalesce(hocalist.trusted_meetup_available(me),false) OR handle IS NULL
     OR handle !~ '^[a-z0-9_]{3,24}$' THEN RETURN NULL; END IF;
  INSERT INTO hocalist.trusted_meetup_lookup_budget(user_id,minute,attempts)
    VALUES(me,date_trunc('minute',now()),1)
  ON CONFLICT(user_id) DO UPDATE SET minute=EXCLUDED.minute,
    attempts=CASE WHEN trusted_meetup_lookup_budget.minute=EXCLUDED.minute
      THEN least(31,trusted_meetup_lookup_budget.attempts+1) ELSE 1 END
  RETURNING attempts INTO calls;
  IF calls>30 THEN RETURN NULL; END IF;
  SELECT user_id INTO recipient FROM hocalist.trusted_meetup_settings_data WHERE username=handle;
  IF recipient IS NULL OR recipient=me OR NOT hocalist.trusted_meetup_pair_allowed(me,recipient) THEN RETURN NULL; END IF;
  IF to_regprocedure('hocalist.media_read_profile(uuid,uuid)') IS NOT NULL THEN
    SELECT rp.image_media_id INTO avatar FROM hocalist.role_profiles rp
    JOIN hocalist.memberships m ON m.id=rp.membership_id
    WHERE m.user_id=recipient AND m.status='active'
      AND nullif(btrim(rp.display_name),'') IS NOT NULL
    ORDER BY m.role LIMIT 1;
    IF avatar IS NOT NULL AND NOT hocalist.media_read_profile(me,avatar) THEN avatar:=NULL; END IF;
  END IF;
  RETURN jsonb_build_object('id',recipient,'username',handle,'name',hocalist.trusted_meetup_name(recipient),'avatar',avatar);
END
$$;

CREATE FUNCTION hocalist.trusted_meetup_allow_invites(p_allowed boolean) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE me uuid:=auth.uid();
BEGIN
  IF NOT coalesce(hocalist.trusted_meetup_available(me),false) OR p_allowed IS NULL THEN
    RAISE EXCEPTION 'Trusted contacts are unavailable for this account.';
  END IF;
  PERFORM hocalist.trusted_meetup_lock_contacts(me,NULL);
  INSERT INTO hocalist.trusted_meetup_settings_data(user_id,allow_invites) VALUES(me,p_allowed)
  ON CONFLICT(user_id) DO UPDATE SET allow_invites=EXCLUDED.allow_invites;
END
$$;

CREATE FUNCTION hocalist.trusted_meetup_invite_account(p_recipient uuid,p_username text DEFAULT NULL) RETURNS void
LANGUAGE plpgsql SET search_path='' AS $$
DECLARE me uuid:=auth.uid(); recipient hocalist.trusted_meetup_settings_data%ROWTYPE;
  gate_message text:='This person isn’t accepting Trusted Contacts invitations right now.';
BEGIN
  IF NOT coalesce(hocalist.trusted_meetup_available(me),false) OR p_recipient IS NULL OR p_recipient=me THEN
    RAISE EXCEPTION '%',gate_message;
  END IF;
  PERFORM hocalist.trusted_meetup_lock_contacts(me,p_recipient);
  SELECT * INTO recipient FROM hocalist.trusted_meetup_settings_data WHERE user_id=p_recipient;
  IF NOT FOUND OR NOT hocalist.trusted_meetup_pair_allowed(me,p_recipient)
    OR (p_username IS NOT NULL AND recipient.username IS DISTINCT FROM hocalist.trusted_meetup_normalize(p_username)) THEN
    RAISE EXCEPTION '%',gate_message;
  END IF;
  IF EXISTS(SELECT 1 FROM hocalist.trusted_meetup_contacts WHERE owner_id=me AND contact_id=p_recipient) THEN RETURN; END IF;
  IF NOT recipient.allow_invites OR hocalist.trusted_meetup_slot_count(p_recipient)>=3
    OR EXISTS(SELECT 1 FROM hocalist.trusted_meetup_invite_history WHERE owner_id=me AND contact_id=p_recipient
      AND (reported OR invited_at>now()-interval '24 hours')) THEN RAISE EXCEPTION '%',gate_message; END IF;
  IF hocalist.trusted_meetup_slot_count(me)>=3 THEN RAISE EXCEPTION 'All three trusted contact slots are occupied.'; END IF;
  INSERT INTO hocalist.trusted_meetup_settings_data(user_id) VALUES(me) ON CONFLICT DO NOTHING;
  INSERT INTO hocalist.trusted_meetup_contacts(owner_id,contact_id) VALUES(me,p_recipient);
  INSERT INTO hocalist.trusted_meetup_invite_history(owner_id,contact_id) VALUES(me,p_recipient)
    ON CONFLICT(owner_id,contact_id) DO UPDATE SET invited_at=now();
  PERFORM hocalist.notification_emit(p_recipient,gen_random_uuid(),'account_update',me,'Trusted contact invitation',
    'Open Hocalist to review your invitation.','hocalist://trusted-contacts/'||me::text,'{}'::jsonb);
END
$$;

CREATE FUNCTION hocalist.trusted_meetup_invite_username(p_contact uuid,p_username text) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
  IF p_username IS NULL THEN RAISE EXCEPTION 'Enter a Hocalist username.'; END IF;
  PERFORM hocalist.trusted_meetup_invite_account(p_contact,p_username);
END
$$;

CREATE OR REPLACE FUNCTION hocalist.trusted_meetup_invite(p_code text) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE recipient uuid;
BEGIN
  IF p_code ~ '^[a-fA-F0-9]{32}$' THEN
    SELECT user_id INTO recipient FROM hocalist.trusted_meetup_settings_data WHERE code=p_code::uuid;
  END IF;
  PERFORM hocalist.trusted_meetup_invite_account(recipient);
END
$$;

CREATE OR REPLACE FUNCTION hocalist.trusted_meetup_contact_action(p_owner uuid,p_contact uuid,p_action text) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE me uuid:=auth.uid(); connection hocalist.trusted_meetup_contacts%ROWTYPE;
BEGIN
  IF me IS NULL OR p_owner IS NULL OR p_contact IS NULL OR NOT (me=p_owner OR me=p_contact)
    THEN RAISE EXCEPTION 'Contact unavailable.'; END IF;
  PERFORM hocalist.trusted_meetup_lock_contacts(p_owner,p_contact);
  SELECT * INTO connection FROM hocalist.trusted_meetup_contacts WHERE owner_id=p_owner AND contact_id=p_contact;
  IF NOT FOUND THEN RETURN; END IF;
  IF p_action='accept' AND me=p_contact AND hocalist.trusted_meetup_pair_allowed(p_owner,me) THEN
    IF connection.accepted_at IS NOT NULL THEN RETURN; END IF;
    IF hocalist.trusted_meetup_slot_count(me)>=3 THEN
      RAISE EXCEPTION 'Remove a trusted contact before accepting another invitation.';
    END IF;
    UPDATE hocalist.trusted_meetup_contacts SET accepted_at=now() WHERE owner_id=p_owner AND contact_id=me;
  ELSIF p_action='remove' THEN
    DELETE FROM hocalist.trusted_meetup_contacts WHERE owner_id=p_owner AND contact_id=p_contact;
  ELSIF p_action='report' AND me=p_contact AND connection.accepted_at IS NULL THEN
    PERFORM hocalist.support_command('create','trusted-invite:'||p_owner::text,
      jsonb_build_object('reason_code','safety','body','Unwanted Trusted Contacts invitation from '||
        hocalist.trusted_meetup_name(p_owner)||'. Inviter account: '||p_owner::text));
    INSERT INTO hocalist.trusted_meetup_invite_history(owner_id,contact_id,reported) VALUES(p_owner,p_contact,true)
      ON CONFLICT(owner_id,contact_id) DO UPDATE SET reported=true;
    DELETE FROM hocalist.trusted_meetup_contacts WHERE owner_id=p_owner AND contact_id=p_contact;
  ELSE
    RAISE EXCEPTION 'Contact unavailable.';
  END IF;
END
$$;

ALTER FUNCTION hocalist.trusted_meetup_settings() RENAME TO trusted_meetup_settings_base;
REVOKE ALL ON FUNCTION hocalist.trusted_meetup_settings_base() FROM PUBLIC,anon,authenticated,service_role;
CREATE FUNCTION hocalist.trusted_meetup_settings() RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE me uuid:=auth.uid(); data jsonb;
BEGIN
  data:=hocalist.trusted_meetup_settings_base();
  RETURN data || (SELECT jsonb_build_object('username',username,'allow_invites',allow_invites,
    'slots_used',hocalist.trusted_meetup_slot_count(me)) FROM hocalist.trusted_meetup_settings_data WHERE user_id=me);
END
$$;

REVOKE ALL ON FUNCTION hocalist.trusted_meetup_normalize(text),hocalist.trusted_meetup_slot_count(uuid),
  hocalist.trusted_meetup_lock_contacts(uuid,uuid),hocalist.trusted_meetup_username(text),hocalist.trusted_meetup_lookup(text),
  hocalist.trusted_meetup_allow_invites(boolean),hocalist.trusted_meetup_invite_account(uuid,text),
  hocalist.trusted_meetup_invite_username(uuid,text),hocalist.trusted_meetup_settings()
FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION hocalist.trusted_meetup_username(text),hocalist.trusted_meetup_lookup(text),
  hocalist.trusted_meetup_allow_invites(boolean),hocalist.trusted_meetup_invite_username(uuid,text),
  hocalist.trusted_meetup_settings() TO authenticated;

COMMIT;
