import { dashboardSession } from '../../../lib/dashboard-session';
import { dashboardAccess, record } from '../../../lib/marketplace-dashboard';
import { callRpc } from '../../../lib/website-session';
import { uuidHint } from '../../../lib/website-rules';

const cents = (value: unknown): value is number =>
  typeof value === 'number' && Number.isSafeInteger(value) && value >= 0;

// A cent is 5,000 micro-HC. Keep fractional cents for display, but use
// the server's spendable whole-cent balance for the withdrawal minimum.
function amount(micro: unknown, minor: unknown) {
  if (cents(micro)) return micro / 5000;
  return typeof minor === 'number' && Number.isFinite(minor) && minor >= 0 ? minor : null;
}

export async function GET() {
  return dashboardSession(async (config, token) => {
    const access = await dashboardAccess(config, token);
    if (!access.ok) return access;
    if (!access.roles.includes('buyer')) return { ok: false as const, status: 403 };
    const result = await callRpc(config, token, 'commercial_reward_wallet');
    if (!result.ok) return { ok: false as const, status: [401, 403].includes(result.status) ? result.status : 503 };
    const wallet = record(result.data);
    if (wallet?.currency !== 'USD' || !cents(wallet.available_minor) || !Array.isArray(wallet.items))
      return { ok: false as const, status: 503 };
    const earned = amount(wallet.earned_micro_hc, wallet.earned_minor);
    const held = amount(wallet.held_micro_hc, wallet.held_minor);
    const pending = amount(wallet.pending_micro_hc, wallet.pending_minor);
    if (earned === null || held === null) return { ok: false as const, status: 503 };
    return { ok: true as const, earned, available: wallet.available_minor, held, pending,
      items: wallet.items.flatMap(value => {
        const row = record(value);
        const id = uuidHint(row?.id);
        if (!row || !id || !cents(row.amount_minor) || (row.status !== 'earned' && row.status !== 'held')) return [];
        const gross = amount(row.amount_micro_hc, row.amount_minor) ?? row.amount_minor;
        const reversed = amount(row.reversed_micro_hc, row.reversed_minor) ?? 0;
        const status = row.invoice_state === 'withdrawal_review' ? 'withdrawal_review' :
          row.invoice_state === 'reversed' || reversed >= gross ? 'reversed' :
          row.invoice_state === 'review' ? 'review' : row.invoice_state === 'pending' ? 'pending' : row.status;
        return [{ id, amount: status === 'reversed' ? 0 : Math.max(0, gross - reversed), status,
          pending: amount(row.pending_micro_hc, null), available: amount(row.available_micro_hc, null),
          release: status === 'pending' && typeof row.available_at === 'string' && Number.isFinite(Date.parse(row.available_at))
            ? row.available_at : null,
          title: typeof row.item_title === 'string' ? row.item_title : 'Purchase reward',
          date: typeof row.created_at === 'string' ? row.created_at : null }];
      }) };
  });
}
