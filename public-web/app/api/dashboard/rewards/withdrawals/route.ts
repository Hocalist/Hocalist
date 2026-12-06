import { dashboardCache, dashboardSession } from '../../../../lib/dashboard-session';
import { desktopWithdrawalMode, minorUnits, payoutRecipient, withdrawalStatus } from '../../../../lib/desktop-withdrawals';
import { dashboardAccess, record } from '../../../../lib/marketplace-dashboard';
import { guardFailure, guardMutation, readBoundedJson } from '../../../../lib/website-guard';
import { uuidHint } from '../../../../lib/website-rules';
import { callRpc } from '../../../../lib/website-session';

const error = (status: number, message?: string) => ({ ok: false as const, status, message });

export async function GET() {
  return dashboardSession(async (config, token) => {
    const mode = desktopWithdrawalMode(config);
    if (!mode) return { ok: true as const, enabled: false };
    const access = await dashboardAccess(config, token);
    if (!access.ok) return access;
    if (!access.roles.includes('buyer')) return error(403);
    const [wallet, recipient] = await Promise.all([
      callRpc(config, token, 'withdrawal_status'), payoutRecipient(config, token, 'status', mode),
    ]);
    if (!wallet.ok) return error(wallet.status === 401 ? 401 : 503);
    const status = withdrawalStatus(wallet.data);
    if (!status) return error(503);
    if (!recipient.ok && recipient.status === 401) return recipient;
    return { ok: true as const, enabled: true, status, buyer: access.userId,
      recipient: recipient.ok && 'ready' in recipient ? { ready: recipient.ready, saved: recipient.saved } : null };
  });
}

export async function POST(request: Request) {
  const guard = guardMutation(request, { policy: 'session', maxBytes: 1024 });
  if (!guard.ok) return guardFailure(guard);
  const parsed = await readBoundedJson(request, 1024);
  const input = parsed.ok ? record(parsed.body) : null;
  const action = input?.action;
  const key = uuidHint(input?.key);
  const amount = input?.amount;
  if (action !== 'manage' && (action !== 'withdraw' || !key || !minorUnits(amount) || !amount)) {
    return Response.json({ ok: false }, { status: parsed.ok ? 400 : parsed.status, headers: dashboardCache });
  }
  return dashboardSession(async (config, token) => {
    const mode = desktopWithdrawalMode(config);
    if (!mode) return error(404);
    const access = await dashboardAccess(config, token);
    if (!access.ok) return access;
    if (!access.roles.includes('buyer')) return error(403);
    if (action === 'manage') return payoutRecipient(config, token, 'manage', mode);
    const recipient = await payoutRecipient(config, token, 'status', mode);
    if (!recipient.ok) return error(recipient.status, 'Payout setup could not be verified. Try again.');
    if (!('ready' in recipient) || !recipient.ready) return error(409, 'Complete payout setup first.');
    // Android uses the same RPC. It locks the wallet and binds each operation
    // key to one withdrawal before checking the remaining balance on a replay.
    const result = await callRpc(config, token, 'withdrawal_request', { p_key: key, p_amount_minor: amount });
    if (!result.ok) {
      const reason = result.message.split(/[:\s]/, 1)[0];
      const messages: Record<string, string> = {
        below_minimum: 'The amount is below the withdrawal minimum.',
        insufficient_earned_balance: 'The amount exceeds your available rewards.',
        insufficient_rewards: 'The amount exceeds your available rewards.',
        insufficient_available_rewards: 'The amount exceeds your available rewards.',
        contact_verification_required: 'Verify your email and phone in Hocalist before withdrawing.',
        withdrawal_unavailable: 'Withdrawals are unavailable right now.',
      };
      return error(result.status === 401 ? 401 : result.status === 403 ? 403 :
        result.code === 'P0001' || result.code === '22023' ? 409 : 503, messages[reason]);
    }
    const row = record(result.data);
    const id = uuidHint(row?.withdrawal_id);
    return id && row && row.amount_minor === amount && minorUnits(row.fee_minor) && minorUnits(row.net_minor)
      ? { ok: true as const, id } : error(503);
  });
}
