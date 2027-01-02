import { NextRequest, NextResponse } from 'next/server';
import { authCookie, authHeaders, callbackPath, dashboardAuthOrigin, exchangeDashboardCode, RESET_COOKIE,
  verifierCookie } from '../../../../../lib/dashboard-auth';
import { dashboardAccess } from '../../../../../lib/marketplace-dashboard';
import { revokeSession } from '../../../../../lib/session-revocation';
import { refreshCookieOptions, sessionCookieOptions } from '../../../../../lib/website-rules';
import { REFRESH_COOKIE, SESSION_COOKIE, siteConfig } from '../../../../../lib/website-session';

export async function GET(request: NextRequest, { params }: { params: Promise<{ mode: string }> }) {
  const { mode } = await params;
  const origin = dashboardAuthOrigin(request);
  if (!origin || (mode !== 'google' && mode !== 'recovery' && mode !== 'signup')) {
    return NextResponse.json({ ok: false }, { status: 400, headers: authHeaders });
  }
  const finish = (path: string) => {
    const response = NextResponse.redirect(new URL(path, origin), { status: 303, headers: authHeaders });
    response.cookies.set(verifierCookie(mode), '', authCookie(callbackPath(mode), 0));
    return response;
  };
  const failed = `/dashboard?auth=${mode}_failed`;
  const code = request.nextUrl.searchParams.get('code');
  const verifier = request.cookies.get(verifierCookie(mode))?.value;
  const config = siteConfig();
  if (!code || !verifier || !config) return finish(failed);
  const exchange = await exchangeDashboardCode(config, code, verifier);
  if (!exchange) return finish(failed);
  // The initiating route issues a separate verifier for each flow, so a code
  // from one flow cannot be exchanged with the other flow's verifier.
  if (mode === 'recovery') {
    const response = finish('/dashboard/reset-password');
    response.cookies.set(RESET_COOKIE, exchange.accessToken, authCookie('/api/dashboard/auth/reset', 600));
    return response;
  }
  const access = await dashboardAccess(config, exchange.accessToken);
  if (!access.ok && !access.setupRequired) {
    await revokeSession(config, exchange.accessToken);
    return finish(access.status === 403 ? '/dashboard?auth=role_required' : failed);
  }
  const deletion=mode==='google' && request.cookies.get('hocalist_deletion_return')?.value==='1';
  const response = finish(deletion?'/dashboard/confirm-deletion?fresh=1':'/dashboard');
  if(deletion)response.cookies.set('hocalist_deletion_return','',authCookie(callbackPath(mode),0));
  const isProduction = process.env.NODE_ENV === 'production';
  response.cookies.set(SESSION_COOKIE, exchange.accessToken, sessionCookieOptions({ expiresIn: exchange.expiresIn, isProduction }));
  response.cookies.set(REFRESH_COOKIE, exchange.refreshToken, refreshCookieOptions({ isProduction }));
  return response;
}
