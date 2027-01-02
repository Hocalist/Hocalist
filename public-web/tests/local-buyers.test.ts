import assert from 'node:assert/strict';
import { test } from 'node:test';
import { GET } from '../app/api/local-buyers/route';

test('public buyer directory returns only the approved fields and never forwards upstream errors', async t => {
  const url = process.env.HOCALIST_SUPABASE_URL;
  const key = process.env.HOCALIST_SUPABASE_ANON_KEY;
  process.env.HOCALIST_SUPABASE_URL = 'https://example.invalid';
  process.env.HOCALIST_SUPABASE_ANON_KEY = 'test-key';
  t.after(() => {
    if (url === undefined) delete process.env.HOCALIST_SUPABASE_URL;
    else process.env.HOCALIST_SUPABASE_URL = url;
    if (key === undefined) delete process.env.HOCALIST_SUPABASE_ANON_KEY;
    else process.env.HOCALIST_SUPABASE_ANON_KEY = key;
  });

  const safe = { category: 'Mowers & trimmers', kind: 'product', posted: 29000000, radius: 5 };
  const privateFields = { budget_max_minor: 30000, address_line1: 'Private street',
    postal_code: '12345', phone: '555-0100', email: 'buyer@example.invalid',
    description: 'Private description', buyer_user_id: 'private-id', latitude: 1, longitude: 2 };
  let response = Response.json([{ ...safe, ...privateFields }]);
  t.mock.method(globalThis, 'fetch', async () => response);
  const result = await GET();
  assert.equal(result.status, 200);
  assert.equal(result.headers.get('Cache-Control'), 'no-store');
  assert.deepEqual(await result.json(), [safe]);

  response = Response.json([{ ...safe, category: '555-0100' }]);
  assert.equal((await GET()).status, 503);
  response = Response.json(privateFields, { status: 403 });
  assert.deepEqual(await (await GET()).json(), { error: 'Requests temporarily unavailable' });
});
