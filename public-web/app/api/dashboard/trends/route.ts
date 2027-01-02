import { dashboardSession } from '../../../lib/dashboard-session';
import { dashboardAccess, record } from '../../../lib/marketplace-dashboard';
import { callRpc } from '../../../lib/website-session';

export async function GET() {
  return dashboardSession(async (config, token) => {
    const access = await dashboardAccess(config, token);
    if (!access.ok) return access;
    if (!access.memberships.buyer) return { ok: false as const, status: 403 };
    const result = await callRpc(config, token, 'hocatrends_trends', { p_limit: 10 });
    const rows = result.ok ? record(result.data)?.items : null;
    if (!Array.isArray(rows)) return { ok: false as const, status: 503 };
    return { ok: true as const, topics: rows.flatMap(row => {
      const topic = record(row);
      return typeof topic?.label === 'string' ? [{
        id: topic.listing_id,
        label: topic.label, activity: typeof topic.activity_copy === 'string' ? topic.activity_copy : '',
        price: typeof topic.price_label === 'string' ? topic.price_label : null,
      }] : [];
    }) };
  });
}
