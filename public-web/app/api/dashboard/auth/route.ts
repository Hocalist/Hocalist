import { NextResponse } from 'next/server';
import { authChallenge, authCookie, authHeaders, callbackPath, dashboardAuthOrigin, googleAuthorize,
  requestDashboardRecovery, requestDashboardSignup, verifierCookie } from '../../../lib/dashboard-auth';
import { record } from '../../../lib/marketplace-dashboard';
import { guardFailure, guardMutation, readBoundedJson } from '../../../lib/website-guard';
import { siteConfig } from '../../../lib/website-session';

export async function POST(request: Request) {
  const limit = 2048;
  const guard = guardMutation(request, { policy: 'public-intake', maxBytes: limit });
  if (!guard.ok) return guardFailure(guard);
  const parsed = await readBoundedJson(request, limit);
  const body = parsed.ok ? record(parsed.body) : null;
  const reply = (status: number) => NextResponse.json({ ok: false }, { status, headers: authHeaders });
  if (!parsed.ok) return reply(parsed.status);
  const mode = body?.mode;
  if (mode !== 'google' && mode !== 'recovery' && mode !== 'signup') return reply(400);
  const origin = dashboardAuthOrigin(request, guard.origin);
  const config = siteConfig();
  if (!origin || !config) return reply(503);
  const path = callbackPath(mode);
  const { verifier, challenge } = authChallenge();
  const redirect = new URL(path, origin).href;
  let response: NextResponse;
  if (mode === 'google') {
    response = NextResponse.json({ ok: true, url: googleAuthorize(config, redirect, challenge) }, { headers: authHeaders });
  } else {
    const email = typeof body?.email === 'string' ? body.email.trim().toLowerCase() : '';
    if (email.length > 254 || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) return reply(400);
    if (mode === 'signup') {
      const password = body?.password;
      if (typeof password !== 'string' || password.length < 8 || password.length > 200) return reply(400);
      const status = await requestDashboardSignup(config, email, password, redirect, challenge);
      if (status !== 200) return reply(status);
    } else if (!await requestDashboardRecovery(config, email, redirect, challenge)) return reply(503);
    response = NextResponse.json({ ok: true }, { headers: authHeaders });
  }
  response.cookies.set(verifierCookie(mode), verifier, authCookie(path, mode === 'google' ? 600 : 1800));
  if (mode==='google') response.cookies.set('hocalist_deletion_return','1',authCookie(path,body?.deletion===true?600:0));
  return response;
}
