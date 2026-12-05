import { NextRequest, NextResponse } from 'next/server';
import { authCookie, authHeaders, RESET_COOKIE, updateRecoveredPassword } from '../../../../lib/dashboard-auth';
import { record } from '../../../../lib/marketplace-dashboard';
import { revokeSession } from '../../../../lib/session-revocation';
import { guardFailure, guardMutation, readBoundedJson } from '../../../../lib/website-guard';
import { siteConfig } from '../../../../lib/website-session';

export async function POST(request: NextRequest) {
  const guard = guardMutation(request, { policy: 'session', maxBytes: 1024 });
  if (!guard.ok) return guardFailure(guard);
  const reply = (ok: boolean, status: number) => NextResponse.json({ ok }, { status, headers: authHeaders });
  const config = siteConfig();
  const token = request.cookies.get(RESET_COOKIE)?.value;
  if (!config) return reply(false, 503);
  if (!token) return reply(false, 401);
  const input = await readBoundedJson(request, 1024);
  const body = input.ok ? record(input.body) : null;
  const password = body?.password;
  if (typeof password !== 'string' || password.length < 8 || password.length > 200) return reply(false, 400);
  const result = await updateRecoveredPassword(config, token, password);
  if (!result?.ok) return reply(false, result?.status === 401 || result?.status === 403 ? 401 : result?.status === 422 ? 422 : 503);
  await revokeSession(config, token);
  const response = reply(true, 200);
  response.cookies.set(RESET_COOKIE, '', authCookie('/api/dashboard/auth/reset', 0));
  return response;
}
