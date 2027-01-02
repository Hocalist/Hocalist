import { dashboardAccess, record, type DashboardRole } from './marketplace-dashboard';
import { uuidHint } from './website-rules';
import { callRpc, functionsBase, type SiteConfig } from './website-session';

export const maxDashboardPhotoBytes = 4 * 1024 * 1024;

export function photoRole(value: unknown): DashboardRole | null {
  return value === 'buyer' || value === 'seller' ? value : null;
}

export function mediaRequest(config: SiteConfig, token: string, params: URLSearchParams, init?: RequestInit) {
  return fetch(`${functionsBase(config)}/hocalist-media?${params}`, {
    ...init,
    method: 'POST',
    headers: { ...init?.headers, apikey: config.anonKey, Authorization: `Bearer ${token}` },
    cache: 'no-store',
    signal: AbortSignal.timeout(30000),
  });
}

export async function readDashboardJpeg(request: Request) {
  if (request.headers.get('content-type') !== 'image/jpeg' || !request.body) return { status: 400 } as const;
  const reader = request.body.getReader();
  const chunks: Uint8Array[] = [];
  let size = 0;
  try {
    for (;;) {
      const part = await reader.read();
      if (part.done) break;
      size += part.value.byteLength;
      if (size > maxDashboardPhotoBytes) {
        await reader.cancel();
        return { status: 413 } as const;
      }
      chunks.push(part.value);
    }
  } catch { return { status: 400 } as const; }
  const body = new Uint8Array(size);
  let offset = 0;
  for (const chunk of chunks) {
    body.set(chunk, offset);
    offset += chunk.byteLength;
  }
  return size >= 4 && body[0] === 255 && body[1] === 216 ? { body } as const : { status: 400 } as const;
}

export async function uploadDashboardPhoto(
  config: SiteConfig, token: string, key: string, purpose: 'offer' | 'profile' | 'store' | 'chat' | 'purchase_review' | 'review',
  body: Uint8Array<ArrayBuffer>,
) {
  try {
    const upload = await mediaRequest(config, token, new URLSearchParams({ action: 'upload' }), {
      headers: { 'Content-Type': 'image/jpeg', 'x-upload-key': key, 'x-media-purpose': purpose }, body,
    });
    if (!upload.ok) return { ok: false as const, status: [400, 401, 403, 413, 429].includes(upload.status) ? upload.status : 503 };
    const mediaId = uuidHint(record(await upload.json())?.id);
    return mediaId ? { ok: true as const, mediaId } : { ok: false as const, status: 503 };
  } catch { return { ok: false as const, status: 503 }; }
}

function avatarResult(result: Awaited<ReturnType<typeof callRpc>>, membership: string) {
  if (!result.ok) {
    return { ok: false as const, status: result.status === 401 ? 401 :
      result.message.includes('revision_conflict') ? 409 : 503 };
  }
  const row = record(result.data);
  const revision = row?.revision;
  const mediaId = uuidHint(row?.image_media_id);
  return row?.membership_id === membership && typeof revision === 'number' &&
    Number.isSafeInteger(revision) && revision > 0 && (row.image_media_id === null || mediaId)
    ? { ok: true as const, revision, mediaId }
    : { ok: false as const, status: 503 };
}

export async function dashboardAvatar(config: SiteConfig, token: string, role: DashboardRole) {
  const access = await dashboardAccess(config, token);
  if (!access.ok) return access;
  const membership = access.memberships[role];
  if (!membership) return { ok: false as const, status: 403 };
  return avatarResult(await callRpc(config, token, 'member_avatar', { p_membership: membership }), membership);
}

export async function saveDashboardAvatar(
  config: SiteConfig, token: string, role: DashboardRole, key: string,
  revision: number, body: Uint8Array<ArrayBuffer> | null,
) {
  const access = await dashboardAccess(config, token);
  if (!access.ok) return access;
  const membership = access.memberships[role];
  if (!membership) return { ok: false as const, status: 403 };
  let mediaId: string | null = null;
  if (body) {
    const uploaded = await uploadDashboardPhoto(config, token, key, 'profile', body);
    if (!uploaded.ok) return uploaded;
    mediaId = uploaded.mediaId;
  }
  return avatarResult(await callRpc(config, token, 'profile_avatar_update', {
    p_role: role, p_key: key, p_expected_revision: revision, p_media_id: mediaId,
  }), membership);
}
