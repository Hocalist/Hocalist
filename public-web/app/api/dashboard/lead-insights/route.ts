import { dashboardCache, dashboardSession } from '../../../lib/dashboard-session';
import { dashboardAccess, record } from '../../../lib/marketplace-dashboard';
import { callRpc } from '../../../lib/website-session';
import { uuidHint } from '../../../lib/website-rules';

const validCount = (value: unknown): value is number =>
  typeof value === 'number' && Number.isSafeInteger(value) && value >= 0;

export async function GET(request: Request) {
  const id = uuidHint(new URL(request.url).searchParams.get('request'));
  const customer = uuidHint(new URL(request.url).searchParams.get('customer'));
  if ((!id && !customer) || (id && customer)) return Response.json({ ok: false }, { status: 400, headers: dashboardCache });
  return dashboardSession(async (config, token) => {
    const access = await dashboardAccess(config, token);
    if (!access.ok) return access;
    if (!access.roles.includes('seller')) return { ok: false as const, status: 403 };
    const result = customer
      ? await callRpc(config, token, 'seller_customer_insights', { p_buyer: customer })
      : await callRpc(config, token, 'seller_lead_insights', { p_request: id });
    if (!result.ok) return result.message.includes('insights_plan_required') ?
      { ok: true as const, state: 'locked' as const } :
      { ok: false as const, status: [401, 403, 404].includes(result.status) ? result.status : 503 };
    const row = record(result.data);
    if (!row || (customer ? row.buyer_id !== customer : row.request_id !== id)) return { ok: false as const, status: 503 };
    if (row.history === null) return { ok: true as const, state: 'limited' as const };
    const history = record(row.history);
    if (!validCount(history?.concluded_requests) || !validCount(history.confirmed_purchases) ||
        !validCount(history.ongoing_requests) || history.confirmed_purchases > history.concluded_requests) {
      return { ok: false as const, status: 503 };
    }
    return { ok: true as const, state: 'available' as const, ended: history.concluded_requests,
      confirmed: history.confirmed_purchases, ongoing: history.ongoing_requests,
      reviews: validCount(history.published_reviews) ? history.published_reviews : null,
      last: record(history.last_purchase),
      categories: Array.isArray(history.categories) ? history.categories.flatMap(c => {
        const item = record(c);
        return item && typeof item.label === 'string' && validCount(item.ended) && validCount(item.purchased)
          ? [{ label: item.label, ended: item.ended, purchased: item.purchased }] : [];
      }) : [] };
  });
}
