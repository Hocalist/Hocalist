import { sessionBeforeAgreement } from '../../../lib/dashboard-session';
import { agreementSections, agreementVersion } from '../../../lib/agreement-policy';
import { firstLoginAgreement } from '../../../lib/first-login';
import { dashboardAccess, record } from '../../../lib/marketplace-dashboard';
import { guardFailure, guardMutation, readBoundedJson } from '../../../lib/website-guard';

export async function GET() {
  return sessionBeforeAgreement((config, token) => firstLoginAgreement(config, token, false));
}

export async function POST(request: Request) {
  const guard = guardMutation(request, { policy: 'session', maxBytes: 1024 });
  if (!guard.ok) return guardFailure(guard);
  const parsed = await readBoundedJson(request, 1024);
  const body = parsed.ok ? record(parsed.body) : null;
  const opened = body?.opened;
  if (body?.version !== agreementVersion || body.agreed !== true || !Array.isArray(opened) ||
      opened.length !== agreementSections.length || !agreementSections.every(slug => opened.includes(slug))) {
    return Response.json({ ok: false }, { status: 400 });
  }
  return sessionBeforeAgreement(async (config, token) => {
    const access = await dashboardAccess(config, token);
    if (!access.ok && !access.setupRequired) return access;
    const receipt = await firstLoginAgreement(config, token, true);
    return receipt.ok ? {ok:true as const,accepted:receipt.accepted} : receipt;
  });
}
