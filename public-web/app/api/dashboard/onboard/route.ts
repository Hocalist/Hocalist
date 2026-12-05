import { dashboardSession } from '../../../lib/dashboard-session';
import { dashboardAccess, record } from '../../../lib/marketplace-dashboard';
import { guardFailure, guardMutation, readBoundedJson } from '../../../lib/website-guard';
import { uuidHint } from '../../../lib/website-rules';
import { callRpc } from '../../../lib/website-session';

export async function POST(request: Request) {
  const limit = 2048;
  const guard = guardMutation(request, { policy: 'session', maxBytes: limit });
  if (!guard.ok) return guardFailure(guard);
  const parsed = await readBoundedJson(request, limit);
  const body = parsed.ok ? record(parsed.body) : null;
  const role = body?.role;
  const key = uuidHint(body?.key);
  const name = typeof body?.name === 'string' ? body.name.trim() : '';
  if (!key || (role !== 'buyer' && role !== 'seller') || !name || name.length > 200) {
    return Response.json({ ok: false }, { status: parsed.ok ? 400 : parsed.status,
      headers: { 'Cache-Control': 'private, no-store' } });
  }
  return dashboardSession(async (config, token) => {
    const access = await dashboardAccess(config, token);
    if (access.ok) {
      return access.memberships[role] ? { ok: true as const, role } : { ok: false as const, status: 409 };
    }
    if (!access.setupRequired) return access;
    const result = await callRpc(config, token, 'account_command', {
      p_operation: 'onboard', p_key: key, p_input: { role, display_name: name },
    });
    if (!result.ok) {
      if (result.message.includes('membership_exists')) {
        const current = await dashboardAccess(config, token);
        if (current.ok && current.memberships[role]) return { ok: true as const, role };
      }
      return { ok: false as const, status: result.code === '42501' ? 403 :
        result.code === '22023' ? 400 : result.status === 401 ? 401 : 503 };
    }
    const saved = record(result.data);
    return saved?.role === role && uuidHint(saved.profile_id) ? { ok: true as const, role } :
      { ok: false as const, status: 503 };
  });
}
