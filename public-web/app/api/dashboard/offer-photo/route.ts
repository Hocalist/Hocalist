import { dashboardCache, dashboardSession } from '../../../lib/dashboard-session';
import { maxDashboardPhotoBytes, readDashboardJpeg, uploadDashboardPhoto } from '../../../lib/dashboard-media';
import { dashboardAccess } from '../../../lib/marketplace-dashboard';
import { guardFailure, guardMutation } from '../../../lib/website-guard';
import { uuidHint } from '../../../lib/website-rules';

export async function POST(request: Request) {
  const requested = new URL(request.url).searchParams.get('purpose');
  const purpose = requested === 'review' || requested === 'store' ? requested : 'offer';
  const guard = guardMutation(request, { policy: 'session', json: false, maxBytes: maxDashboardPhotoBytes });
  if (!guard.ok) return guardFailure(guard);
  const key = uuidHint(request.headers.get('x-upload-key'));
  if (!key) return Response.json({ ok: false }, { status: 400, headers: dashboardCache });
  const image = await readDashboardJpeg(request);
  if (!image.body) return Response.json({ ok: false }, { status: image.status, headers: dashboardCache });
  return dashboardSession(async (config, token) => {
    const access = await dashboardAccess(config, token);
    if (!access.ok) return access;
    if (!access.roles.includes('seller')) return { ok: false as const, status: 403 };
    if (purpose === 'review' && request.headers.get('x-account-id') !== access.userId) {
      return { ok: false as const, status: 403 };
    }
    return uploadDashboardPhoto(config, token, key, purpose, image.body);
  });
}
