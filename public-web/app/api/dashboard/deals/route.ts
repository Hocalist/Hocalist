import { dashboardCache, dashboardSession } from '../../../lib/dashboard-session';
import { desktopDeal } from '../../../lib/dashboard-deals';
import { guardFailure, guardMutation, readBoundedJson } from '../../../lib/website-guard';

export async function POST(request: Request) {
  const limit = 12000;
  const guard = guardMutation(request, { policy: 'session', maxBytes: limit });
  if (!guard.ok) return guardFailure(guard);
  const body = await readBoundedJson(request, limit);
  if (!body.ok) return Response.json({ ok: false }, { status: body.status, headers: dashboardCache });
  return dashboardSession((config, token) => desktopDeal(config, token, body.body));
}
