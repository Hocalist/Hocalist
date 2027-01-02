import { HOCALIST_SCHEMA, siteConfig } from '../../lib/website-session';
import type { BuyerRequest } from '../../local-buyers/types';

export const dynamic = 'force-dynamic';
const headers = { 'Cache-Control': 'no-store', 'X-Robots-Tag': 'noindex' };

// Project individual fields even if a later database change adds columns.
function project(row: BuyerRequest): BuyerRequest {
  const { category, kind, posted, radius } = row;
  if ((kind !== 'product' && kind !== 'service') ||
      !Number.isSafeInteger(posted) || posted < 0 ||
      ![1, 2, 5, 10, null].includes(radius) ||
      typeof category !== 'string' || !/^[\p{L} &’\-]+$/u.test(category) || category.length > 60) {
    throw new Error('Unexpected directory row');
  }
  return { category, kind, posted, radius };
}

export async function GET() {
  const config = siteConfig();
  if (config) {
    try {
      const response = await fetch(config.url + '/rest/v1/rpc/public_local_buyers', {
        headers: { apikey: config.anonKey, 'Accept-Profile': HOCALIST_SCHEMA },
        cache: 'no-store',
        redirect: 'error',
        signal: AbortSignal.timeout(8000),
      });
      if (response.ok) {
        const rows: BuyerRequest[] = await response.json();
        return Response.json(rows.map(project), { headers });
      }
    } catch {
      // Do not forward database errors or malformed data to visitors.
    }
  }
  return Response.json({ error: 'Requests temporarily unavailable' }, { headers, status: 503 });
}
