BEGIN;

CREATE TABLE hocalist.trusted_meetup_release (
  singleton boolean PRIMARY KEY DEFAULT true CHECK (singleton),
  enabled boolean NOT NULL DEFAULT false
);
INSERT INTO hocalist.trusted_meetup_release DEFAULT VALUES;
ALTER TABLE hocalist.trusted_meetup_release ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON hocalist.trusted_meetup_release FROM PUBLIC,anon,authenticated,service_role;

CREATE OR REPLACE FUNCTION hocalist.trusted_meetup_available(p_user uuid) RETURNS boolean
LANGUAGE sql STABLE SET search_path='' AS $$
  SELECT hocalist.notification_recipient_allowed(p_user)
    AND (
      EXISTS(SELECT 1 FROM hocalist.trusted_meetup_release WHERE singleton AND enabled)
      OR EXISTS(SELECT 1 FROM hocalist.trusted_meetup_rollout WHERE user_id=p_user)
    )
$$;

COMMIT;
