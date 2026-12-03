-- Install disabled. Activation is separate from testing and requires the live
-- worker's existing 64-character bearer in the named Vault entry.
BEGIN;
SET LOCAL lock_timeout = '5s';

CREATE TABLE IF NOT EXISTS hocalist.live_reward_payout_dispatch (
  withdrawal_id uuid PRIMARY KEY REFERENCES hocalist.withdrawal_requests(id),
  last_queued_at timestamptz NOT NULL
);
ALTER TABLE hocalist.live_reward_payout_dispatch ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON hocalist.live_reward_payout_dispatch FROM PUBLIC, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION hocalist.live_reward_payout_dispatch_due()
RETURNS TABLE(withdrawal_id uuid) LANGUAGE sql SET search_path='' AS $$
  WITH due AS (
    SELECT w.id
    FROM hocalist.withdrawal_requests w
    JOIN hocalist.stripe_live_reward_approvals approval ON approval.withdrawal_id=w.id
      AND approval.net_minor=w.net_minor
    LEFT JOIN hocalist.payout_attempts a ON a.withdrawal_id=w.id
    LEFT JOIN hocalist.live_reward_payout_dispatch d ON d.withdrawal_id=w.id
    WHERE w.provider='stripe_global_live' AND w.status='processing'
      AND w.net_minor>0 AND w.amount_minor=w.net_minor+w.fee_minor
      AND (d.last_queued_at IS NULL OR d.last_queued_at<=now()-interval '1 minute')
      AND ((a.provider_key='stripe_global_live' AND a.provider_reference IS NOT NULL
          AND a.state IN ('submitted','outcome_unknown'))
        OR (w.created_at BETWEEN now()-interval '23 hours' AND now()
          AND (a.id IS NULL OR (a.provider_key='stripe_global_live' AND a.state='reserved'
             AND a.provider_reference IS NULL))
          AND hocalist.stripe_live_reward_destination(w.id) IS NOT NULL))
    ORDER BY d.last_queued_at NULLS FIRST, w.created_at, w.id
    LIMIT 5 FOR UPDATE OF w SKIP LOCKED
  )
  INSERT INTO hocalist.live_reward_payout_dispatch AS dispatch(withdrawal_id,last_queued_at)
  SELECT id,now() FROM due
  ON CONFLICT ON CONSTRAINT live_reward_payout_dispatch_pkey DO UPDATE
    SET last_queued_at=excluded.last_queued_at
  RETURNING dispatch.withdrawal_id;
$$;
REVOKE ALL ON FUNCTION hocalist.live_reward_payout_dispatch_due() FROM PUBLIC, anon, authenticated, service_role;

DO $install$
DECLARE job_id bigint;
BEGIN
  PERFORM pg_advisory_xact_lock(hashtextextended('hocalist-live-reward-payout', 0));
  IF EXISTS (SELECT 1 FROM cron.job WHERE jobname='hocalist-live-reward-payout') THEN
    RAISE EXCEPTION 'Live reward payout schedule already exists';
  END IF;
  job_id := cron.schedule('hocalist-live-reward-payout', '* * * * *', $job$
  DO $dispatch$
  DECLARE credential text;
  BEGIN
  SELECT decrypted_secret INTO credential FROM vault.decrypted_secrets
    WHERE name='hocalist_live_reward_worker_secret' AND decrypted_secret ~ '^[a-f0-9]{64}$';
  IF credential IS NULL THEN RETURN; END IF;
  PERFORM net.http_post(
    url:='https://icqwbzswokoulatomgql.supabase.co/functions/v1/hocalist-live-reward-payout',
    headers:=jsonb_build_object('Content-Type','application/json','Authorization','Bearer '||credential),
    body:=jsonb_build_object('withdrawal_id',d.withdrawal_id),timeout_milliseconds:=50000)
  FROM hocalist.live_reward_payout_dispatch_due() d;
  DELETE FROM hocalist.live_reward_payout_dispatch d
    USING hocalist.withdrawal_requests w
    WHERE w.id=d.withdrawal_id AND w.status<>'processing';
  END $dispatch$;
$job$);
  PERFORM cron.alter_job(job_id,active:=false);
  IF NOT EXISTS (SELECT 1 FROM cron.job WHERE jobid=job_id AND NOT active) THEN
    RAISE EXCEPTION 'Live reward payout job was not installed paused';
  END IF;
END $install$;
COMMIT;
