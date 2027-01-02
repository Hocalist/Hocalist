import { cookies } from 'next/headers';
import { firstLoginAgreement } from './first-login';
import { NextResponse } from 'next/server';
import { refreshCookieOptions, sessionCookieOptions } from './website-rules';
import { REFRESH_COOKIE, SESSION_COOKIE, siteConfig, withSessionRefresh, type SiteConfig } from './website-session';

type Outcome = { ok: true } | { ok: false; status: number };
export const dashboardCache = { 'Cache-Control': 'private, no-store' };

export async function dashboardSession<T extends Outcome>(
  run: (config: SiteConfig, token: string) => Promise<T>,
) {
  return sessionBeforeAgreement(async (config, token) => {
    const receipt = await firstLoginAgreement(config, token, false);
    if (!receipt.ok) return receipt;
    if (!receipt.accepted) return { ok: false as const, status: 428 };
    return run(config, token);
  });
}

// Only the agreement endpoints and mobile session bootstrap need access before acceptance.
export async function sessionBeforeAgreement<T extends Outcome>(
  run: (config: SiteConfig, token: string) => Promise<T>,
) {
  const config = siteConfig();
  if (!config) return NextResponse.json({ ok: false }, { status: 503, headers: dashboardCache });
  const store = await cookies();
  const result = await withSessionRefresh(
    config,
    store.get(SESSION_COOKIE)?.value ?? '',
    store.get(REFRESH_COOKIE)?.value ?? '',
    token => run(config, token),
    value => !value.ok && value.status === 401,
  );
  const response = NextResponse.json(result.result, {
    status: result.result.ok ? 200 : result.result.status,
    headers: dashboardCache,
  });
  if (result.refreshed) {
    const { accessToken, refreshToken, expiresIn } = result.refreshed;
    const isProduction = process.env.NODE_ENV === 'production';
    response.cookies.set(SESSION_COOKIE, accessToken, sessionCookieOptions({ expiresIn, isProduction }));
    response.cookies.set(REFRESH_COOKIE, refreshToken, refreshCookieOptions({ isProduction }));
  }
  return response;
}
