BEGIN;

CREATE OR REPLACE FUNCTION hocalist.trusted_meetup_wake_worker() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE secret text; delivery uuid;
BEGIN
  IF NOT hocalist.trusted_meetup_recipient_allowed(NEW.source_id,NEW.user_id) THEN
    RETURN NEW;
  END IF;

  -- Ordinary notification queueing excludes account updates. Queue the validated
  -- safety event here and preserve the existing per-device deduplication.
  INSERT INTO hocalist.push_deliveries(notification_id,device_id,device_revision)
  SELECT NEW.id,d.id,d.revision FROM hocalist.push_devices d
  WHERE d.user_id=NEW.user_id AND d.enabled AND d.updated_at>now()-interval '30 days'
  ON CONFLICT DO NOTHING;

  -- Keep the durable rows if immediate dispatch is unavailable. The scheduled
  -- worker will still see them after commit.
  BEGIN
    IF to_regnamespace('net') IS NULL OR to_regclass('vault.decrypted_secrets') IS NULL THEN RETURN NEW; END IF;
    SELECT decrypted_secret INTO secret FROM vault.decrypted_secrets WHERE name='hocalist_push_worker_secret';
    IF nullif(secret,'') IS NULL THEN RETURN NEW; END IF;
    FOR delivery IN SELECT id FROM hocalist.push_deliveries WHERE notification_id=NEW.id LOOP
      PERFORM net.http_post(
        url:='https://icqwbzswokoulatomgql.supabase.co/functions/v1/hocalist-push-worker',
        headers:=jsonb_build_object('Content-Type','application/json','Authorization','Bearer '||secret),
        body:=jsonb_build_object('safety_delivery',delivery),
        timeout_milliseconds:=10000);
    END LOOP;
  EXCEPTION WHEN OTHERS THEN
    RETURN NEW;
  END;
  RETURN NEW;
END
$$;

COMMIT;
