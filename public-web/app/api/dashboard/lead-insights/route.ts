import { dashboardCache, dashboardSession } from '../../../lib/dashboard-session';
import { dashboardAccess, record } from '../../../lib/marketplace-dashboard';
import { callRpc } from '../../../lib/website-session';
import { uuidHint } from '../../../lib/website-rules';

const validCount = (value: unknown): value is number =>
  typeof value === 'number' && Number.isSafeInteger(value) && value >= 0;

export async function GET(request: Request) {
  const id = uuidHint(new URL(request.url).searchParams.get('request'));
  if (!id) return Response.json({ ok: false }, { status: 400, headers: dashboardCache });
  return dashboardSession(async (config, token) => {
    const access = await dashboardAccess(config, token);
    if (!access.ok) return access;
    if (!access.roles.includes('seller')) return { ok: false as const, status: 403 };
    const result = await callRpc(config, token, 'seller_lead_insights', { p_request: id });
    if (!result.ok) return result.message.includes('insights_plan_required') ?
      { ok: true as const, state: 'locked' as const } :
      { ok: false as const, status: [401, 403, 404].includes(result.status) ? result.status : 503 };
    const row = record(result.data);
    if (row?.request_id !== id) return { ok: false as const, status: 503 };
    if (row.history === null) return { ok: true as const, state: 'limited' as const };
    const history = record(row.history);
    if (!validCount(history?.concluded_requests) || !validCount(history.confirmed_purchases) ||
        !validCount(history.ongoing_requests) || history.confirmed_purchases > history.concluded_requests) {
      return { ok: false as const, status: 503 };
    }
    return { ok: true as const, state: 'available' as const, ended: history.concluded_requests,
      confirmed: history.confirmed_purchases, ongoing: history.ongoing_requests };
  });
}
