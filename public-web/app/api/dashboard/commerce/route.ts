import { dashboardSession, dashboardCache } from '../../../lib/dashboard-session';
import { desktopCommerce } from '../../../lib/dashboard-commerce';
import { guardFailure, guardMutation, readBoundedJson } from '../../../lib/website-guard';

export async function POST(request: Request) {
  const limit = 4096;
  const guard = guardMutation(request, { policy: 'session', maxBytes: limit });
  if (!guard.ok) return guardFailure(guard);
  const body = await readBoundedJson(request, limit);
  if (!body.ok) return Response.json({ ok: false }, { status: body.status, headers: dashboardCache });
  return dashboardSession((config, token) => desktopCommerce(config, token, body.body));
}
