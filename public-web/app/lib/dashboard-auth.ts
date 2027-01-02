import { createHash, randomBytes } from 'node:crypto';
import type { SiteConfig } from './website-session';
import { requestOrigin } from './website-guard';

export type DashboardAuthFlow = 'google' | 'recovery' | 'signup';
export const RESET_COOKIE = 'hocalist_dashboard_reset';
export const authHeaders = { 'Cache-Control': 'private, no-store', 'Referrer-Policy': 'no-referrer' };
export const verifierCookie = (mode: DashboardAuthFlow) => `hocalist_dashboard_${mode}_pkce`;
export const callbackPath = (mode: DashboardAuthFlow) => `/api/dashboard/auth/${mode}/callback`;
export const authCookie = (path: string, maxAge: number) =>
  ({ httpOnly: true, secure: process.env.NODE_ENV === 'production', sameSite: 'lax' as const, path, maxAge });

function privateGooglePreviewOrigin(): string | null {
  if (process.env.HOCALIST_DESKTOP_GOOGLE_QA !== '1' || process.env.VERCEL_ENV !== 'preview') return null;
  const hostname = process.env.VERCEL_URL;
  return hostname && /^hocalist-desktop-preview-[a-z0-9-]+\.vercel\.app$/.test(hostname)
    ? `https://${hostname}`
    : null;
}

export function dashboardAuthOrigin(request: Request, evidence?: string): string | null {
  const production = process.env.NODE_ENV === 'production';
  try {
    const configured = process.env.HOCALIST_WEBSITE_ORIGIN ?? privateGooglePreviewOrigin();
    const current = new URL(evidence ?? requestOrigin(request, production));
    if (current.username || current.password || current.pathname !== '/' || current.search || current.hash) return null;
    // The private, loopback-only mail capture uses a local callback during QA.
    if (process.env.VERCEL_ENV === 'preview' &&
        current.origin === 'http://127.0.0.1:58738' && configured === current.origin) return current.origin;
    if (production) {
      if (!configured || current.origin !== new URL(configured).origin || current.protocol !== 'https:' || current.port) return null;
    } else if (current.protocol !== 'https:' &&
      (current.protocol !== 'http:' || !['127.0.0.1', 'localhost', '[::1]'].includes(current.hostname))) return null;
    return current.origin;
  } catch { return null; }
}

export function authChallenge() {
  const verifier = randomBytes(32).toString('base64url');
  const challenge = createHash('sha256').update(verifier).digest('base64url');
  return { verifier, challenge };
}

export function googleAuthorize(config: SiteConfig, redirect: string, challenge: string) {
  const url = new URL(`${config.url}/auth/v1/authorize`);
  url.search = new URLSearchParams({
    provider: 'google', redirect_to: redirect, code_challenge: challenge, code_challenge_method: 's256',
    prompt: 'select_account',
  }).toString();
  return url.href;
}

async function provider(config: SiteConfig, path: string, body: Record<string, string>, token?: string) {
  try {
    return await fetch(`${config.url}/auth/v1/${path}`, {
      method: token ? 'PUT' : 'POST',
      headers: { apikey: config.anonKey, 'Content-Type': 'application/json',
        ...(token ? { Authorization: `Bearer ${token}` } : {}) },
      body: JSON.stringify(body), cache: 'no-store', signal: AbortSignal.timeout(10000),
    });
  } catch { return null; }
}

export async function requestDashboardRecovery(config: SiteConfig, email: string, redirect: string, challenge: string) {
  const response = await provider(config, `recover?redirect_to=${encodeURIComponent(redirect)}`, {
    email, code_challenge: challenge, code_challenge_method: 's256',
  });
  // Keep the acknowledgement identical when the provider suppresses an email
  // for a missing or rate-limited account.
  return response !== null && response.status < 500;
}

export async function requestDashboardSignup(
  config: SiteConfig, email: string, password: string, redirect: string, challenge: string,
) {
  const response = await provider(config, `signup?redirect_to=${encodeURIComponent(redirect)}`, {
    email, password, code_challenge: challenge, code_challenge_method: 's256',
  });
  if (!response || response.status >= 500) return 503;
  if (response.ok) return 200;
  const result = await response.json().catch(() => null);
  if (result?.code === 'user_already_exists' || result?.code === 'email_exists') return 200;
  if (response.status === 429) return 429;
  return result?.code === 'weak_password' ? 422 : 400;
}

export async function exchangeDashboardCode(config: SiteConfig, code: string, verifier: string) {
  if (!/^[A-Za-z0-9_-]{8,256}$/.test(code) || !/^[A-Za-z0-9_-]{43}$/.test(verifier)) return null;
  const response = await provider(config, 'token?grant_type=pkce', { auth_code: code, code_verifier: verifier });
  if (!response?.ok) return null;
  const data = await response.json().catch(() => null);
  if (typeof data?.access_token !== 'string' || data.access_token.length > 3500 || !data.access_token ||
      typeof data?.refresh_token !== 'string' || data.refresh_token.length > 500 || !data.refresh_token) return null;
  return { accessToken: data.access_token as string, refreshToken: data.refresh_token as string,
    expiresIn: typeof data.expires_in === 'number' ? data.expires_in : 3600 };
}

export async function updateRecoveredPassword(config: SiteConfig, token: string, password: string) {
  return provider(config, 'user', { password }, token);
}
