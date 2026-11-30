BEGIN;

CREATE FUNCTION hocalist.trusted_meetup_push_claim(p_delivery uuid) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE lease uuid:=gen_random_uuid();
BEGIN
  UPDATE hocalist.push_deliveries q
  SET status='sending',attempts=q.attempts+1,lease_token=lease,
    lease_until=clock_timestamp()+interval '90 seconds'
  FROM hocalist.notifications n
  WHERE q.id=p_delivery AND n.id=q.notification_id AND q.attempts<8 AND q.available_at<=now()
    AND (q.status='pending' OR (q.status='sending' AND q.lease_until<clock_timestamp()))
    AND n.kind='account_update' AND n.deep_link='hocalist://safety-alert/'||n.source_id::text
    AND hocalist.trusted_meetup_recipient_allowed(n.source_id,n.user_id);
  IF NOT FOUND THEN RETURN NULL; END IF;
  RETURN jsonb_build_object('id',p_delivery,'lease',lease);
END
$$;
REVOKE ALL ON FUNCTION hocalist.trusted_meetup_push_claim(uuid) FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION hocalist.trusted_meetup_push_claim(uuid) TO service_role;

CREATE FUNCTION hocalist.trusted_meetup_wake_worker() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE secret text; delivery uuid;
BEGIN
  IF to_regnamespace('net') IS NULL OR to_regclass('vault.decrypted_secrets') IS NULL THEN RETURN NEW; END IF;
  SELECT decrypted_secret INTO secret FROM vault.decrypted_secrets WHERE name='hocalist_push_worker_secret';
  IF nullif(secret,'') IS NULL THEN RETURN NEW; END IF;
  -- pg_net starts these requests after the inbox and queue transaction commits.
  FOR delivery IN SELECT id FROM hocalist.push_deliveries WHERE notification_id=NEW.id LOOP
    PERFORM net.http_post(
      url:='https://icqwbzswokoulatomgql.supabase.co/functions/v1/hocalist-push-worker',
      headers:=jsonb_build_object('Content-Type','application/json','Authorization','Bearer '||secret),
      body:=jsonb_build_object('safety_delivery',delivery),
      timeout_milliseconds:=10000);
  END LOOP;
  RETURN NEW;
EXCEPTION WHEN OTHERS THEN
  -- Keep the notification queued for the scheduled worker if the wake-up fails.
  RETURN NEW;
END
$$;
REVOKE ALL ON FUNCTION hocalist.trusted_meetup_wake_worker() FROM PUBLIC,anon,authenticated,service_role;

-- PostgreSQL runs matching triggers alphabetically, so the push queue rows exist first.
CREATE TRIGGER zz_trusted_meetup_wake_worker
  AFTER INSERT ON hocalist.notifications FOR EACH ROW
  WHEN (NEW.kind='account_update' AND NEW.deep_link='hocalist://safety-alert/'||NEW.source_id::text)
  EXECUTE FUNCTION hocalist.trusted_meetup_wake_worker();

DO $$
BEGIN
  IF to_regprocedure('cron.schedule(text,text,text)') IS NOT NULL THEN
    PERFORM cron.schedule('hocalist-clear-expired-trusted-location','*/15 * * * *',
      $job$UPDATE hocalist.trusted_meetup_alerts SET latitude=NULL,longitude=NULL,located_at=NULL
        WHERE expires_at<=now() AND located_at IS NOT NULL$job$);
  END IF;
END
$$;

COMMIT;
