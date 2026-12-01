-- Release step for the account-deletion email worker. Its secret stays in Vault.
BEGIN;
CREATE OR REPLACE FUNCTION hocalist.deletion_email_authorize_worker(p_secret text)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
  SELECT EXISTS (SELECT 1 FROM vault.decrypted_secrets
    WHERE name='hocalist_deletion_email_worker_secret'
    AND length(p_secret) BETWEEN 32 AND 256
    AND sha256(convert_to(decrypted_secret,'UTF8'))=sha256(convert_to(p_secret,'UTF8')));
$$;
REVOKE ALL ON FUNCTION hocalist.deletion_email_authorize_worker(text) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION hocalist.deletion_email_authorize_worker(text) TO service_role;
DO $$
BEGIN
  IF to_regprocedure('cron.schedule(text,text,text)') IS NULL OR to_regnamespace('net') IS NULL
    OR to_regclass('vault.decrypted_secrets') IS NULL THEN
    RAISE EXCEPTION 'Deletion email requires pg_cron, pg_net, and Vault';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM vault.decrypted_secrets
    WHERE name='hocalist_deletion_email_worker_secret' AND length(decrypted_secret)>=32) THEN
    PERFORM vault.create_secret(gen_random_uuid()::text || gen_random_uuid()::text,
      'hocalist_deletion_email_worker_secret', 'Hocalist deletion receipts worker');
  END IF;
  PERFORM cron.schedule('hocalist-deletion-receipt-email','*/5 * * * *',$job$
    SELECT net.http_post(
      url:='https://icqwbzswokoulatomgql.supabase.co/functions/v1/hocalist-account-deletion/deliver',
      headers:=jsonb_build_object('Content-Type','application/json','x-hocalist-deletion-worker',s.decrypted_secret),
      body:='{}'::jsonb,timeout_milliseconds:=20000)
    FROM vault.decrypted_secrets s WHERE s.name='hocalist_deletion_email_worker_secret'
      AND EXISTS (SELECT 1 FROM hocalist.deletion_email_receipts WHERE email IS NOT NULL
        AND sent_at IS NULL AND retry_at<=now()
        AND first_attempt_at IS NULL AND created_at>now()-interval '23 hours');
    DELETE FROM hocalist.deletion_email_links WHERE expires_at<now();
    UPDATE hocalist.deletion_email_receipts SET email=NULL WHERE sent_at IS NULL
      AND email IS NOT NULL AND created_at<now()-interval '7 days';
  $job$);
END $$;
COMMIT;
