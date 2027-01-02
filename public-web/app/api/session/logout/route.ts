import { NextRequest } from "next/server";
import { revokeSession } from "../../../lib/session-revocation";
import { siteConfig, refreshSession, callRpc } from "../../../lib/website-session";
import { uuidHint } from "../../../lib/website-rules";
import { NextResponse } from "next/server";
import { guardFailure, guardMutation } from "../../../lib/website-guard";
import { REFRESH_COOKIE, SESSION_COOKIE } from "../../../lib/website-session";

// Revoke the provider session before clearing local credentials.
export async function POST(request: Request) {
  const guard = guardMutation(request, { policy: "session", json: false, maxBytes: 512 });
  if (!guard.ok) return guardFailure(guard);
  // Read only the cookie headers. Re-wrapping Next's incoming request body can
  // cross its bundled Request implementations and throw before revocation.
  const store = new NextRequest(request.url, { headers: request.headers }).cookies;
  const config = siteConfig();
  let access = store.get(SESSION_COOKIE)?.value;
  const refresh = store.get(REFRESH_COOKIE)?.value;
  if (refresh) {
    if (!config) return NextResponse.json({ error: 'logout_unavailable' }, { status: 503 });
    const rotated = await refreshSession(config, refresh);
    if (!rotated.ok && rotated.state === 'unavailable') return NextResponse.json({ error: 'logout_unavailable' }, { status: 503 });
    if (rotated.ok) access = rotated.accessToken;
  }
  const device=uuidHint(store.get('hocalist_browser_alert')?.value);
  if (device && config && access) await callRpc(config,access,'browser_alert_remove',{p_id:device});
  if (access && (!config || !await revokeSession(config, access))) {
    return NextResponse.json({ error: 'logout_unavailable' }, { status: 503 });
  }
  const response = NextResponse.json({ ok: true });
  for (const name of [SESSION_COOKIE, REFRESH_COOKIE, 'hocalist_browser_alert']) {
    response.cookies.set(name, "", { httpOnly: true, sameSite: "lax", path: "/", maxAge: 0 });
  }
  return response;
}
