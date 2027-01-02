import assert from 'node:assert/strict';
import { test } from 'node:test';
import { GET } from '../app/api/local-buyers/route';
import { samples } from '../app/local-buyers/types';

test('the buyer directory serves only the ten fictional examples without a live connection', async t => {
  const fetch = t.mock.method(globalThis, 'fetch', () => { throw new Error('Unexpected live read'); });
  const result = GET();
  assert.equal(result.status, 200);
  assert.equal(result.headers.get('Cache-Control'), 'no-store');
  const rows = await result.json();
  assert.deepEqual(rows, samples);
  assert.equal(rows.length, 10);
  assert.equal(new Set(rows.map((row: { name: string }) => row.name)).size, 10);
  assert.equal(fetch.mock.callCount(), 0);
  for (const row of rows) {
    assert.deepEqual(Object.keys(row).sort(), ['category', 'index', 'kind', 'minutes', 'name', 'radius', 'summary']);
    assert.match(row.kind, /^(product|service)$/);
    assert.ok([1, 2, 5, 10].includes(row.radius));
  }
});
