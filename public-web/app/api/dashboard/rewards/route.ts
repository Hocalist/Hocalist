import { dashboardSession } from '../../../lib/dashboard-session';
import { dashboardAccess, record } from '../../../lib/marketplace-dashboard';
import { callRpc } from '../../../lib/website-session';
import { uuidHint } from '../../../lib/website-rules';

const cents = (value: unknown): value is number =>
  typeof value === 'number' && Number.isSafeInteger(value) && value >= 0;

export async function GET() {
  return dashboardSession(async (config, token) => {
    const access = await dashboardAccess(config, token);
    if (!access.ok) return access;
    if (!access.roles.includes('buyer')) return { ok: false as const, status: 403 };
    const result = await callRpc(config, token, 'commercial_reward_wallet');
    if (!result.ok) return { ok: false as const, status: [401, 403].includes(result.status) ? result.status : 503 };
    const wallet = record(result.data);
    if (wallet?.currency !== 'USD' || !cents(wallet.earned_minor) || !cents(wallet.available_minor) ||
        !cents(wallet.held_minor) || !Array.isArray(wallet.items)) return { ok: false as const, status: 503 };
    return { ok: true as const, earned: wallet.earned_minor, available: wallet.available_minor, held: wallet.held_minor,
      items: wallet.items.flatMap(value => {
        const row = record(value);
        const id = uuidHint(row?.id);
        if (!row || !id || !cents(row.amount_minor) || (row.status !== 'earned' && row.status !== 'held')) return [];
        const reversed = cents(row.reversed_minor) ? row.reversed_minor : 0;
        const status = reversed >= row.amount_minor ? 'reversed' : row.status;
        return [{ id, amount: Math.max(0, row.amount_minor - reversed), status,
          title: typeof row.item_title === 'string' ? row.item_title : 'Purchase reward',
          date: typeof row.created_at === 'string' ? row.created_at : null }];
      }) };
  });
}
