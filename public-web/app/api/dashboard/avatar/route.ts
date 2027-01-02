import { dashboardAvatar, maxDashboardPhotoBytes, photoRole, readDashboardJpeg, saveDashboardAvatar } from '../../../lib/dashboard-media';
import { dashboardCache, dashboardSession } from '../../../lib/dashboard-session';
import { guardFailure, guardMutation } from '../../../lib/website-guard';
import { uuidHint } from '../../../lib/website-rules';

const invalid = (status: number) => Response.json({ ok: false }, { status, headers: dashboardCache });

export async function GET(request: Request) {
  const role = photoRole(new URL(request.url).searchParams.get('role'));
  if (!role) return invalid(400);
  return dashboardSession((config, token) => dashboardAvatar(config, token, role));
}

export async function DELETE(request: Request) {
  const guard = guardMutation(request, { policy: 'session', json: false, maxBytes: 128 });
  if (!guard.ok) return guardFailure(guard);
  const role = photoRole(request.headers.get('x-profile-role'));
  const key = uuidHint(request.headers.get('x-upload-key'));
  const revision = Number(request.headers.get('x-profile-revision'));
  if (!role || !key || !Number.isSafeInteger(revision) || revision < 1) return invalid(400);
  return dashboardSession((config, token) => saveDashboardAvatar(config, token, role, key, revision, null));
}

export async function POST(request: Request) {
  const guard = guardMutation(request, { policy: 'session', json: false, maxBytes: maxDashboardPhotoBytes });
  if (!guard.ok) return guardFailure(guard);
  const role = photoRole(request.headers.get('x-profile-role'));
  const key = uuidHint(request.headers.get('x-upload-key'));
  const revision = Number(request.headers.get('x-profile-revision'));
  if (!role || !key || !Number.isSafeInteger(revision) || revision < 1) return invalid(400);
  const image = await readDashboardJpeg(request);
  if (!image.body) return invalid(image.status);
  return dashboardSession((config, token) => saveDashboardAvatar(config, token, role, key, revision, image.body));
}
