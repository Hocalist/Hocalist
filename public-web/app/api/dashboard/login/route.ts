import { NextResponse } from 'next/server';
import { dashboardAccess } from '../../../lib/marketplace-dashboard';
import { guardFailure, guardMutation, readBoundedJson } from '../../../lib/website-guard';
import { parseLoginBody, refreshCookieOptions, sessionCookieOptions } from '../../../lib/website-rules';
import { REFRESH_COOKIE, SESSION_COOKIE, signInWithPassword, siteConfig } from '../../../lib/website-session';
import { revokeSession } from '../../../lib/session-revocation';

export async function POST(request: Request) {
  const guard = guardMutation(request, { policy: 'session' });
  if (!guard.ok) return guardFailure(guard);
  const config = siteConfig();
  const headers = { 'Cache-Control': 'private, no-store' };
  const fail = (message: string, status: number) => NextResponse.json({ message }, { status, headers });
  if (!config) return fail('Dashboard sign-in is unavailable.', 503);
  const body = await readBoundedJson(request, 4096);
  if (!body.ok) return fail('Could not read the sign-in details.', body.status);
  const parsed = parseLoginBody(body.body);
  if (!parsed.ok) return fail(parsed.message, 400);
  const signed = await signInWithPassword(config, parsed.value.email, parsed.value.password);
  if (!signed.ok) return fail(signed.message, 401);
  const access = await dashboardAccess(config, signed.accessToken);
  if (!access.ok && !access.setupRequired) {
    await revokeSession(config, signed.accessToken);
    return fail(access.status === 403
      ? 'Sign in with an active Hocalist buyer or seller account.'
      : 'Could not verify your Hocalist account.', access.status);
  }
  const response = NextResponse.json({ ok: true }, { headers });
  const isProduction = process.env.NODE_ENV === 'production';
  response.cookies.set(SESSION_COOKIE, signed.accessToken, sessionCookieOptions({
    expiresIn: signed.expiresIn, isProduction,
  }));
  response.cookies.set(REFRESH_COOKIE, signed.refreshToken, refreshCookieOptions({ isProduction }));
  return response;
}
