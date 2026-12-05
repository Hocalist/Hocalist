import { dashboardCache, dashboardSession } from '../../../lib/dashboard-session';
import { desktopStore } from '../../../lib/dashboard-store';
import { requestCatalogue } from '../../../lib/dashboard-requests';
import { guardFailure, guardMutation, readBoundedJson } from '../../../lib/website-guard';

export async function GET() {
  return dashboardSession((config, token) => requestCatalogue(config, token, 'seller'));
}

export async function POST(request: Request) {
  const limit = 12000;
  const guard = guardMutation(request, { policy: 'session', maxBytes: limit });
  if (!guard.ok) return guardFailure(guard);
  const payload = await readBoundedJson(request, limit);
  if (!payload.ok) return Response.json({ ok: false }, { status: payload.status, headers: dashboardCache });
  return dashboardSession((config, token) => desktopStore(config, token, payload.body));
}
