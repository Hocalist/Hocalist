-- Release step for the account-deletion email worker. Store the same worker
-- secret in Supabase Vault and in HOCALIST_DELETION_EMAIL_WORKER_SECRET.
BEGIN;
DO $$
BEGIN
  IF to_regprocedure('cron.schedule(text,text,text)') IS NULL OR to_regnamespace('net') IS NULL
    OR to_regclass('vault.decrypted_secrets') IS NULL THEN
    RAISE EXCEPTION 'Deletion email requires pg_cron, pg_net, and Vault';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM vault.decrypted_secrets
    WHERE name='hocalist_deletion_email_worker_secret' AND length(decrypted_secret)>=32) THEN
    RAISE EXCEPTION 'Deletion email worker secret is missing';
  END IF;
  PERFORM cron.schedule('hocalist-deletion-receipt-email','*/5 * * * *',$job$
    SELECT net.http_post(
      url:='https://icqwbzswokoulatomgql.supabase.co/functions/v1/hocalist-account-deletion/deliver',
      headers:=jsonb_build_object('Content-Type','application/json','x-hocalist-deletion-worker',s.decrypted_secret),
      body:='{}'::jsonb,timeout_milliseconds:=20000)
    FROM vault.decrypted_secrets s WHERE s.name='hocalist_deletion_email_worker_secret'
      AND EXISTS (SELECT 1 FROM hocalist.deletion_email_receipts WHERE email IS NOT NULL
        AND sent_at IS NULL AND retry_at<=now()
        AND (first_attempt_at IS NULL OR first_attempt_at>now()-interval '23 hours'));
    DELETE FROM hocalist.deletion_email_links WHERE expires_at<now();
    UPDATE hocalist.deletion_email_receipts SET email=NULL WHERE sent_at IS NULL
      AND email IS NOT NULL AND first_attempt_at<now()-interval '7 days';
  $job$);
END $$;
COMMIT;
