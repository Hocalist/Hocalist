import { dashboardCache, dashboardSession } from '../../../lib/dashboard-session';
import { record } from '../../../lib/marketplace-dashboard';
import { callRpc } from '../../../lib/website-session';
import { guardFailure, guardMutation, readBoundedJson } from '../../../lib/website-guard';
import { uuidHint } from '../../../lib/website-rules';

async function run(action: 'list' | 'save' | 'remove', id?: string) {
  return dashboardSession(async (config, token) => {
    const result = await callRpc(config, token, 'dashboard_saved_seller_action', {
      p_action: action, p_offer: action === 'save' ? id : null, p_seller: action === 'remove' ? id : null,
    });
    if (!result.ok) return { ok: false as const, status: result.status === 401 ? 401 : result.status === 403 ? 403 : 503 };
    const data = record(result.data);
    if (action === 'list' && Array.isArray(data?.items)) return { ok: true as const, items: data.items.flatMap(value => {
      const row = record(value);
      const id = uuidHint(row?.id);
      const profile = uuidHint(row?.profile_id);
      if (!id || !profile || typeof row?.name !== 'string') return [];
      return [{ id, profile, name: row.name, avatar: uuidHint(row.avatar),
        lastPurchase: typeof row.last_purchase === 'string' ? row.last_purchase : null,
        purchaseKind: typeof row.purchase_kind === 'string' ? row.purchase_kind : null }];
    }) };
    return typeof data?.saved === 'boolean' ? { ok: true as const, saved: data.saved } : { ok: false as const, status: 503 };
  });
}

export function GET() { return run('list'); }

export async function POST(request: Request) {
  const guarded = guardMutation(request, { policy: 'session', maxBytes: 512 });
  if (!guarded.ok) return guardFailure(guarded);
  const body = await readBoundedJson(request, 512);
  const value = body.ok ? record(body.body) : null;
  const id = uuidHint(value?.id);
  const action = value?.action;
  return id && (action === 'save' || action === 'remove') ? run(action, id) :
    Response.json({ ok: false }, { status: body.ok ? 400 : body.status, headers: dashboardCache });
}
