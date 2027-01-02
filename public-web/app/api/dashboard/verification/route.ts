import { dashboardCache, dashboardSession } from '../../../lib/dashboard-session';
import { dashboardAccess, record } from '../../../lib/marketplace-dashboard';
import { callRpc, type SiteConfig } from '../../../lib/website-session';
import { guardFailure, guardMutation, readBoundedJson } from '../../../lib/website-guard';
import { uuidHint } from '../../../lib/website-rules';

const fail = (status: number) => ({ ok: false as const, status });

async function handle(config: SiteConfig, token: string, input: Record<string, unknown>) {
  const access = await dashboardAccess(config, token);
  if (!access.ok) return access;
  const { role, action } = input;
  if ((role !== 'buyer' && role !== 'seller') || !access.memberships[role]) return fail(403);
  if (action !== 'status' && input.user !== access.userId) return fail(403);

  const rpc = async (name: string, args: Record<string, unknown> = {}) => {
    const result = await callRpc(config, token, name, args);
    if (!result.ok) {
      if (result.status === 401 || result.status === 403) return fail(result.status);
      return fail(result.status >= 500 || !result.status ? 503 : 409);
    }
    return { ok: true as const, user: access.userId, data: result.data };
  };

  if (action === 'vehicle') {
    const fields = [input.color, input.make, input.model];
    if (!fields.every((value, index) => typeof value === 'string' && value.trim().length > 0 &&
        value.trim().length <= (index === 0 ? 40 : 60) && !/[\x00-\x1f\x7f]/.test(value))) return fail(400);
    const year = input.year;
    if (typeof year !== 'number' || !Number.isInteger(year) || year < 1886 ||
        year > new Date().getUTCFullYear() + 2) return fail(400);
    return rpc('meetup_vehicle_details_save_with_year', {
      p_color: String(input.color).trim(), p_make: String(input.make).trim(),
      p_model: String(input.model).trim(), p_model_year: year,
    });
  }
  if (input.section === 'vehicle' && action === 'status') return rpc('meetup_vehicle_details_get');
  if (role !== 'seller') return fail(403);
  if (action === 'status') return rpc('verification_status');

  const key = uuidHint(input.key);
  if (!key) return fail(400);
  const submission = uuidHint(input.submission);
  if (action === 'detach') {
    const media = uuidHint(input.media);
    if (!submission || !media) return fail(400);
    return rpc('review_evidence_detach', { p_key: key, p_input: { submission_id: submission, media_id: media } });
  }
  const photos = input.photos;
  if (!Array.isArray(photos) || photos.length > 8 || photos.some(id => !uuidHint(id)) ||
      new Set(photos).size !== photos.length) return fail(400);
  if (action === 'attach' && submission && photos.length) {
    return rpc('review_evidence_attach', { p_key: key, p_input: { submission_id: submission, media_ids: photos } });
  }
  if (action !== 'submit' || (input.kind !== 'identity' && input.kind !== 'business')) return fail(400);
  const note = typeof input.note === 'string' ? input.note.trim() : '';
  if (note.length < 10 || note.length > 2000) return fail(400);
  // The review queue uses evidence links, created separately from the submission.
  const created = await rpc('verification_submit', {
    p_key: key, p_input: { kind: input.kind, note },
  });
  if (!created.ok || !photos.length) return created;
  const id = uuidHint(record(created.data)?.id);
  if (!id) return fail(503);
  const linked = await rpc('review_evidence_attach', {
    p_key: key, p_input: { submission_id: id, media_ids: photos },
  });
  return linked.ok ? linked : {...linked, reviewCreated: true};
}

export async function POST(request: Request) {
  const maxBytes = 14000;
  const guard = guardMutation(request, { policy: 'session', maxBytes });
  if (!guard.ok) return guardFailure(guard);
  const input = await readBoundedJson(request, maxBytes);
  const data = input.ok ? record(input.body) : null;
  if (!data) return Response.json(fail(400), { status: 400, headers: dashboardCache });
  return dashboardSession((config, token) => handle(config, token, data));
}
