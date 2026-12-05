import { dashboardCache, dashboardSession } from '../../../lib/dashboard-session';
import { desktopNotifications } from '../../../lib/dashboard-notifications';
import { guardFailure, guardMutation, readBoundedJson } from '../../../lib/website-guard';

export async function GET(request: Request) {
  const cursor = new URL(request.url).searchParams.get('cursor');
  return dashboardSession((config, token) => desktopNotifications(config, token, { type: 'inbox', cursor }));
}

export async function POST(request: Request) {
  const limit = 1600;
  const guard = guardMutation(request, { policy: 'session', maxBytes: limit });
  if (!guard.ok) return guardFailure(guard);
  const body = await readBoundedJson(request, limit);
  if (!body.ok) return Response.json({ ok: false }, { status: body.status, headers: dashboardCache });
  return dashboardSession((config, token) => desktopNotifications(config, token, body.body));
}
