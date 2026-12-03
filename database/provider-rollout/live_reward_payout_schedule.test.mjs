import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { test } from 'node:test';
import { PGlite } from '../../public-web/node_modules/@electric-sql/pglite/dist/index.js';

const sql = await readFile(new URL('./live_reward_payout_schedule.sql', import.meta.url), 'utf8');
const setup = `
  CREATE SCHEMA hocalist;
  CREATE SCHEMA cron;
  CREATE SCHEMA vault;
  CREATE SCHEMA net;
  CREATE ROLE anon; CREATE ROLE authenticated; CREATE ROLE service_role;
  CREATE TABLE cron.job(jobid bigint GENERATED ALWAYS AS IDENTITY, jobname text, schedule text, command text, active boolean DEFAULT true);
  CREATE FUNCTION cron.schedule(n text,s text,c text) RETURNS bigint LANGUAGE sql AS
    'INSERT INTO cron.job(jobname,schedule,command) VALUES(n,s,c) RETURNING jobid';
  CREATE FUNCTION cron.alter_job(j bigint,active boolean) RETURNS void LANGUAGE sql AS
    'UPDATE cron.job SET active=$2 WHERE jobid=j';
  CREATE TABLE vault.decrypted_secrets(name text,decrypted_secret text);
  CREATE TABLE net.sent(url text, body jsonb);
  CREATE FUNCTION net.http_post(url text, headers jsonb, body jsonb, timeout_milliseconds integer) RETURNS void LANGUAGE sql AS
    'INSERT INTO net.sent VALUES(url, body)';
  CREATE TABLE hocalist.withdrawal_requests(id uuid PRIMARY KEY, provider text, status text,
    created_at timestamptz, amount_minor int, fee_minor int, net_minor int, destination_ready boolean);
  CREATE TABLE hocalist.stripe_live_reward_approvals(withdrawal_id uuid PRIMARY KEY, net_minor int);
  CREATE TABLE hocalist.payout_attempts(id uuid PRIMARY KEY, withdrawal_id uuid, provider_key text, provider_reference text, state text);
  CREATE FUNCTION hocalist.stripe_live_reward_destination(p uuid) RETURNS jsonb LANGUAGE sql AS
    'SELECT ''{}''::jsonb FROM hocalist.withdrawal_requests WHERE id=p AND destination_ready';
`;
const id = n => `00000000-0000-4000-8000-${String(n).padStart(12, '0')}`;

test('paused rollout dispatches only bound live withdrawals when explicitly enabled with a credential', async () => {
  const db = new PGlite();
  try {
    await db.exec(setup);
    await db.exec(sql);
    const { rows: [job] } = await db.query('SELECT * FROM cron.job');
    assert.equal(job.active, false);
    assert.match(job.command, /hocalist-live-reward-payout/);
    const seed = async (n, { provider='stripe_global_live', status='processing', hours=1, ready=true, approval=1750 } = {}) => {
      await db.query(`INSERT INTO hocalist.withdrawal_requests VALUES ($1,$2,$3,now()-$4::int*interval '1 hour',2000,250,1750,$5)`,
        [id(n), provider, status, hours, ready]);
      if (approval !== null) await db.query('INSERT INTO hocalist.stripe_live_reward_approvals VALUES ($1,$2)', [id(n), approval]);
    };
    await seed(1);
    await seed(2, {provider:'stripe_global_sandbox'});
    await seed(3, {ready:false});
    await seed(4, {hours:25});
    await seed(5, {hours:25, ready:false});
    await seed(6, {approval:null});
    await seed(7, {approval:1751});
    await seed(8, {status:'paid'});
    await db.query("INSERT INTO hocalist.payout_attempts VALUES ($1,$2,'stripe_global_live','poi_pending','submitted')", [id(15), id(5)]);

    // Running the job body in the local database simulates one scheduled tick.
    await db.exec(job.command);
    assert.deepEqual((await db.query('SELECT * FROM net.sent')).rows, []);
    assert.deepEqual((await db.query('SELECT * FROM hocalist.live_reward_payout_dispatch')).rows, []);
    await db.query('INSERT INTO vault.decrypted_secrets VALUES ($1,$2)', ['hocalist_live_reward_worker_secret', 'a'.repeat(64)]);
    await db.exec(job.command);
    await db.exec(job.command);
    const { rows } = await db.query('SELECT body FROM net.sent ORDER BY body');
    assert.deepEqual(rows.map(row => row.body.withdrawal_id), [id(1), id(5)]);
    assert.equal((await db.query("SELECT has_function_privilege('authenticated','hocalist.live_reward_payout_dispatch_due()','EXECUTE') AS allowed")).rows[0].allowed, false);
  } finally {
    await db.close();
  }
});
