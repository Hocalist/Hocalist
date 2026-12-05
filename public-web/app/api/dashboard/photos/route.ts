import { cookies } from 'next/headers';
import { dashboardCache } from '../../../lib/dashboard-session';
import { mediaRequest } from '../../../lib/dashboard-media';
import { uuidHint } from '../../../lib/website-rules';
import { SESSION_COOKIE, siteConfig } from '../../../lib/website-session';

const headers = { ...dashboardCache, 'X-Content-Type-Options': 'nosniff' };

export async function GET(request: Request) {
  const id = uuidHint(new URL(request.url).searchParams.get('id'));
  if (!id) return new Response(null, { status: 400, headers });
  const token = (await cookies()).get(SESSION_COOKIE)?.value;
  if (!token) return new Response(null, { status: 401, headers });
  const config = siteConfig();
  if (!config) return new Response(null, { status: 503, headers });
  try {
    const photo = await mediaRequest(config, token, new URLSearchParams({ action: 'read', id }));
    if (!photo.ok || photo.headers.get('content-type') !== 'image/jpeg' || !photo.body) {
      return new Response(null, { status: photo.status === 401 ? 401 : 404, headers });
    }
    return new Response(photo.body, { headers: { ...headers, 'Content-Type': 'image/jpeg' } });
  } catch {
    return new Response(null, { status: 503, headers });
  }
}
