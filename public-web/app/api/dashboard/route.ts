import { NextResponse } from 'next/server';
import { closeDashboardRequest, dashboardPage, dashboardQuery } from '../../lib/marketplace-dashboard';
import { guardFailure, guardMutation, readBoundedJson } from '../../lib/website-guard';
import { dashboardCache as cache, dashboardSession } from '../../lib/dashboard-session';

export async function GET(request: Request) {
  const query = dashboardQuery(new URL(request.url).searchParams);
  if (!query) return NextResponse.json({ ok: false }, { status: 400, headers: cache });
  return dashboardSession(async (config, token) => {
    const page = await dashboardPage(config, token, query);
    return !page.ok && 'setupRequired' in page && page.setupRequired
      ? { ok: false as const, status: 428 } : page;
  });
}

export async function POST(request: Request) {
  const guard = guardMutation(request, { policy: 'session', maxBytes: 1024 });
  if (!guard.ok) return guardFailure(guard);
  const parsed = await readBoundedJson(request, 1024);
  if (!parsed.ok) return NextResponse.json({ ok: false }, { status: parsed.status, headers: cache });
  return dashboardSession((config, token) => closeDashboardRequest(config, token, parsed.body));
}
