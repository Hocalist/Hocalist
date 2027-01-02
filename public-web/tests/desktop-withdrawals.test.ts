import assert from 'node:assert/strict';
import { test } from 'node:test';

test('desktop withdrawals are off by default and a sandbox recipient cannot authorize a live withdrawal', async () => {
  const backend = 'https://icqwbzswokoulatomgql.supabase.co';
  const website = 'https://www.hocalist.com';
  const id = '10000000-0000-4000-8000-000000000001';
  const headersPath = require.resolve('next/headers');
  require(headersPath);
  const headersModule = require.cache[headersPath]!;
  const originalHeaders = headersModule.exports;
  const originalFetch = globalThis.fetch;
  const environment = {
    HOCALIST_SUPABASE_URL: backend,
    HOCALIST_SUPABASE_ANON_KEY: 'synthetic-key',
    HOCALIST_WEBSITE_ORIGIN: website,
    HOCALIST_WEBSITE_FUNCTIONS_URL: undefined,
    HOCALIST_DESKTOP_WITHDRAWALS: undefined as string | undefined,
    VERCEL_ENV: 'production',
  };
  const entries = Object.entries(environment);
  const saved = entries.map(([key]) => [key, process.env[key]]);
  const set = (key: string, value: string | undefined) => {
    if (value === undefined) delete process.env[key];
    else process.env[key] = value;
  };
  const request = (action: 'manage' | 'withdraw') => new Request(website + '/api/dashboard/rewards/withdrawals', {
    method: 'POST', headers: { Origin: website, 'Content-Type': 'application/json' },
    body: JSON.stringify({ action, key: id, amount: 2000 }),
  });
  let recipientMode: 'sandbox' | 'live' | undefined;
  let walletState: 'processing' | 'failed' = 'processing';
  let requests = 0;
  let calls = 0;
  try {
    entries.forEach(([key, value]) => set(key, value));
    headersModule.exports = { cookies: async () => ({ get: (name: string) =>
      name === 'hocalist_site_session' ? { value: 'synthetic-session' } : undefined }) };
    const { GET, POST } = require('../app/api/dashboard/rewards/withdrawals/route') as typeof import('../app/api/dashboard/rewards/withdrawals/route');
    globalThis.fetch = async (input, init) => {
      calls++;
      const url = new URL(String(input));
      assert.equal(url.origin, backend);
      assert.equal(new Headers(init?.headers).get('Authorization'), 'Bearer synthetic-session');
      if (url.pathname === '/auth/v1/user') return Response.json({id});
      if (url.pathname.endsWith('/first_login_agreement')) {
        assert.deepEqual(JSON.parse(String(init?.body)), {p_user:id, p_version:'2027-01-01.1', p_accept:false});
        return Response.json(true);
      }
      if (url.pathname.endsWith('/memberships')) return Response.json([{ user_id: id, role: 'buyer', status: 'active' }]);
      if (url.pathname.endsWith('/withdrawal_status')) {
        const pending = walletState === 'processing';
        return Response.json({
          minimum_minor: 2000, fee_minor: 250, available_minor: pending ? 0 : 2000,
          processing_minor: pending ? 2000 : 0, email_verified: true, phone_verified: true,
          requests: [{ id, amount_minor: 2000, fee_minor: 250, net_minor: 1750, status: walletState,
            created_at: '2026-12-05T00:00:00Z', failure_reason: 'private-provider-details' }],
        });
      }
      if (url.pathname.endsWith('/hocalist-reward-recipient')) {
        const payload = JSON.parse(String(init?.body));
        assert.equal(payload.required_environment, 'live');
        return Response.json(payload.action === 'manage'
          ? { url: 'https://connect.stripe.com/synthetic', environment: recipientMode }
          : { ready: true, saved: true, environment: recipientMode });
      }
      assert.ok(url.pathname.endsWith('/withdrawal_request'));
      requests++;
      return Response.json({ withdrawal_id: id, amount_minor: 2000, fee_minor: 250, net_minor: 1750 });
    };
    assert.deepEqual(await (await GET()).json(), { ok: true, enabled: false });
    assert.equal((await POST(request('withdraw'))).status, 404);
    set('HOCALIST_DESKTOP_WITHDRAWALS', 'live');
    set('VERCEL_ENV', 'preview');
    assert.deepEqual(await (await GET()).json(), { ok: true, enabled: false });
    set('VERCEL_ENV', 'production');
    set('HOCALIST_WEBSITE_FUNCTIONS_URL', 'https://some-other-project.example');
    assert.equal((await POST(request('withdraw'))).status, 404);
    assert.equal(calls, 8); // Four disabled requests, each checking identity and agreement only.
    set('HOCALIST_WEBSITE_FUNCTIONS_URL', undefined);
    assert.equal((await POST(request('withdraw'))).status, 503);
    recipientMode = 'sandbox';
    assert.equal((await POST(request('manage'))).status, 503);
    assert.equal((await POST(request('withdraw'))).status, 503);
    assert.equal(requests, 0);
    const pending = await (await GET()).json();
    assert.equal(pending.recipient, null);
    assert.equal(pending.status.processing, 2000);
    assert.equal(pending.status.requests[0].status, 'processing');
    assert.equal(pending.status.requests[0].failure_reason, undefined);
    walletState = 'failed';
    recipientMode = 'live';
    const failed = await (await GET()).json();
    assert.equal(failed.status.requests[0].status, 'failed');
    assert.equal(failed.status.available, 2000);
    assert.equal(failed.status.processing, 0);
    assert.equal(failed.recipient.ready, true);
    assert.equal((await POST(request('withdraw'))).status, 200);
    assert.equal(requests, 1);
  } finally {
    globalThis.fetch = originalFetch;
    headersModule.exports = originalHeaders;
    saved.forEach(([key, value]) => { if (key) set(key, value); });
  }
});
