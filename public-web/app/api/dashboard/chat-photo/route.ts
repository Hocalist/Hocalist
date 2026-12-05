import { dashboardCache, dashboardSession } from '../../../lib/dashboard-session';
import { desktopDeal } from '../../../lib/dashboard-deals';
import { maxDashboardPhotoBytes, photoRole, readDashboardJpeg, uploadDashboardPhoto } from '../../../lib/dashboard-media';
import { guardFailure, guardMutation } from '../../../lib/website-guard';
import { uuidHint } from '../../../lib/website-rules';

export async function POST(request: Request) {
  const guard = guardMutation(request, { policy: 'session', json: false, maxBytes: maxDashboardPhotoBytes });
  if (!guard.ok) return guardFailure(guard);
  const invalid = (status: number) => Response.json({ ok: false }, { status, headers: dashboardCache });
  const id = uuidHint(request.headers.get('x-chat-conversation'));
  const offer = uuidHint(request.headers.get('x-chat-offer'));
  const key = uuidHint(request.headers.get('x-upload-key'));
  const role = photoRole(request.headers.get('x-chat-role'));
  if (!id || !offer || !key || !role) return invalid(400);
  const image = await readDashboardJpeg(request);
  if (!image.body) return invalid(image.status);
  return dashboardSession(async (config, token) => {
    const access = await desktopDeal(config, token, { action: 'chatUpload', id, offer, role });
    if (!access.ok) return access;
    return uploadDashboardPhoto(config, token, key, 'chat', image.body);
  });
}
