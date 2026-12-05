CREATE FUNCTION hocalist.notify_support_case_update()
RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  event record;
  notification_id uuid;
BEGIN
  IF NOT hocalist.notification_recipient_allowed(NEW.reporter_id) THEN
    RETURN NEW;
  END IF;

  FOR event IN
    SELECT *
    FROM (VALUES
      ('reply', 'Support replied to your report',
        'Open Hocalist to read the reply in your support case.',
        OLD.response IS DISTINCT FROM NEW.response AND NULLIF(btrim(NEW.response), '') IS NOT NULL),
      ('resolved', 'Your support report was resolved',
        'Open Hocalist to view the resolution in your support case.',
        OLD.status IS DISTINCT FROM NEW.status AND NEW.status = 'resolved')
    ) AS updates(code, title, body, applies)
    WHERE applies
  LOOP
    notification_id := hocalist.notification_emit(
      NEW.reporter_id,
      md5('support:case:' || NEW.id::text || ':' || NEW.revision::text || ':' || event.code)::uuid,
      'account_update',
      NEW.id,
      event.title,
      event.body,
      'hocalist://support-case/' || NEW.id::text,
      jsonb_build_object('support_event', event.code)
    );

    -- The regular queue trigger opts out of account_update events. Queue only
    -- the support notifications produced here for the reporter's active devices.
    IF notification_id IS NOT NULL THEN
      INSERT INTO hocalist.push_deliveries(notification_id, device_id, device_revision)
      SELECT notification_id, d.id, d.revision
      FROM hocalist.push_devices d
      WHERE d.user_id = NEW.reporter_id AND d.enabled
        AND d.updated_at > now() - interval '30 days'
      ON CONFLICT DO NOTHING;
    END IF;
  END LOOP;
  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION hocalist.notify_support_case_update()
  FROM PUBLIC, anon, authenticated, service_role;

CREATE TRIGGER notify_support_case_update
  AFTER UPDATE OF response, status ON hocalist.support_cases
  FOR EACH ROW
  WHEN (OLD.response IS DISTINCT FROM NEW.response OR OLD.status IS DISTINCT FROM NEW.status)
  EXECUTE FUNCTION hocalist.notify_support_case_update();
