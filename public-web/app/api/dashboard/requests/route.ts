import { dashboardCache, dashboardSession } from '../../../lib/dashboard-session';
import { loadDashboardRequest, requestCatalogue, saveDashboardRequest } from '../../../lib/dashboard-requests';
import { guardFailure, guardMutation, readBoundedJson } from '../../../lib/website-guard';
import { uuidHint } from '../../../lib/website-rules';

export async function GET(request: Request) {
  const id = new URL(request.url).searchParams.get('id');
  if (id !== null) {
    const validId = uuidHint(id);
    if (!validId) return Response.json({ ok: false }, { status: 400, headers: dashboardCache });
    return dashboardSession((config, token) => loadDashboardRequest(config, token, validId));
  }
  return dashboardSession(requestCatalogue);
}

export async function POST(request: Request) {
  const sizeLimit = 24000;
  const guard = guardMutation(request, { policy: 'session', maxBytes: sizeLimit });
  if (!guard.ok) return guardFailure(guard);
  const body = await readBoundedJson(request, sizeLimit);
  if (!body.ok) return Response.json({ ok: false }, { status: body.status, headers: dashboardCache });
  return dashboardSession((config, token) => saveDashboardRequest(config, token, body.body));
}
