BEGIN;
ALTER TABLE hocalist.trusted_meetup_settings_data
  ADD COLUMN username_changes integer NOT NULL DEFAULT 0 CHECK (username_changes BETWEEN 0 AND 3);

CREATE OR REPLACE FUNCTION hocalist.trusted_meetup_username(p_username text DEFAULT NULL) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE me uuid:=auth.uid(); handle text:=hocalist.trusted_meetup_normalize(p_username);
  previous_handle text; changes integer:=0;
BEGIN
  IF NOT coalesce(hocalist.trusted_meetup_available(me),false) THEN RETURN NULL; END IF;
  IF p_username IS NOT NULL THEN
    IF handle !~ '^[a-z0-9_]{3,24}$' THEN
      RAISE EXCEPTION 'Use 3 to 24 letters, numbers, or underscores.';
    END IF;
    PERFORM hocalist.trusted_meetup_lock_contacts(me,NULL);
    SELECT username,username_changes INTO previous_handle,changes
    FROM hocalist.trusted_meetup_settings_data WHERE user_id=me;
    IF previous_handle IS DISTINCT FROM handle THEN
      changes:=coalesce(changes,0)+CASE WHEN previous_handle IS NULL THEN 0 ELSE 1 END;
      IF changes>3 THEN RAISE EXCEPTION 'You have used all three username changes.'; END IF;
      BEGIN
        INSERT INTO hocalist.trusted_meetup_settings_data(user_id,username,username_changes)
        VALUES(me,handle,changes)
        ON CONFLICT(user_id) DO UPDATE SET username=EXCLUDED.username,username_changes=EXCLUDED.username_changes;
      EXCEPTION WHEN unique_violation THEN RAISE EXCEPTION 'That username is already taken.';
      END;
    END IF;
  END IF;
  SELECT username,username_changes INTO previous_handle,changes
  FROM hocalist.trusted_meetup_settings_data WHERE user_id=me;
  RETURN jsonb_build_object('username',previous_handle,'changes_left',3-coalesce(changes,0));
END
$$;
COMMIT;
