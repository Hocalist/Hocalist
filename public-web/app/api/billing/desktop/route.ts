import { dashboardCache, dashboardSession } from '../../../lib/dashboard-session';
import { billingObject, desktopBalanceMinor, desktopBillingFunction, desktopBillingMode, desktopBillingReply, desktopBillingRequest } from '../../../lib/desktop-billing';
import { callBillingFunction, callRpc } from '../../../lib/website-session';
import { guardFailure, guardMutation, readBoundedJson, requestOrigin } from '../../../lib/website-guard';

export async function POST(request: Request) {
  const maxBytes = 2048;
  const guard = guardMutation(request, { policy: 'session', maxBytes });
  if (!guard.ok) return guardFailure(guard);
  const mode = desktopBillingMode();
  if (!mode || (mode === 'live' && (guard.origin !== 'https://www.hocalist.com' ||
      requestOrigin(request, true) !== 'https://www.hocalist.com'))) {
    return Response.json({ ok: false }, { status: 404, headers: dashboardCache });
  }
  const parsed = await readBoundedJson(request, maxBytes);
  if (!parsed.ok) return Response.json({ ok: false }, { status: parsed.status, headers: dashboardCache });
  const payload = desktopBillingRequest(parsed.body, mode);
  if (!payload) return Response.json({ ok: false }, { status: 400, headers: dashboardCache });
  const action = billingObject(parsed.body)?.action;

  return dashboardSession(async (config, token) => {
    if (!token) return { ok: false as const, status: 401 };
    if (action === 'wallet' && mode === 'live') {
      const wallet = await callRpc(config, token, 'commercial_credit_wallet');
      if (!wallet.ok) return { ok: false as const, status: wallet.status || 503 };
      const credits = billingObject(wallet.data);
      const balance = desktopBalanceMinor(credits);
      const plan = credits?.pricing_plan;
      const terms = Array.isArray(credits?.plan_terms)
        ? credits.plan_terms.map(billingObject).find(row => row?.plan === plan) : null;
      const benefits = terms && [terms.middle_discount, terms.high_discount, terms.monthly_leads, credits?.complimentary_remaining]
        .every(value => typeof value === 'number' && Number.isSafeInteger(value) && value >= 0)
        ? { plan, middle: Number(terms.middle_discount) / 10, high: Number(terms.high_discount) / 10,
            leads: terms.monthly_leads, remaining: credits?.complimentary_remaining } : null;
      return balance !== null
        ? { ok: true as const, data: { test_mode: false, balance_minor: balance, benefits } }
        : { ok: false as const, status: 502 };
    }
    const result = await callBillingFunction(config, token, desktopBillingFunction(mode), payload);
    if (!result.ok) return {
      ok: false as const,
      status: [400, 401, 403, 404, 409, 422, 429].includes(result.status) ? result.status : 503,
      code: result.code,
    };
    const data = desktopBillingReply(result.data, mode);
    return data ? { ok: true as const, data } : { ok: false as const, status: 502 };
  });
}
