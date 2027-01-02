import { dashboardSession, dashboardCache } from '../../../lib/dashboard-session';
import { dashboardAccess, record } from '../../../lib/marketplace-dashboard';
import { callRpc, type SiteConfig } from '../../../lib/website-session';
import { guardFailure, guardMutation, readBoundedJson } from '../../../lib/website-guard';
import { readDashboardJpeg, uploadDashboardPhoto, maxDashboardPhotoBytes, photoRole } from '../../../lib/dashboard-media';
import { uuidHint } from '../../../lib/website-rules';

const fail = (status: number) => ({ok:false as const, status});

async function review(config: SiteConfig, token: string, data: Record<string, unknown>, image?: Uint8Array<ArrayBuffer>) {
  const role = photoRole(data.role);
  const id = uuidHint(data.meeting);
  if (!role || !id) return fail(400);
  const access = await dashboardAccess(config, token);
  if (!access.ok) return access;
  if (!access.memberships[role] || (image && role !== 'buyer')) return fail(403);
  const rpc = (name: string, args: Record<string, unknown>) => callRpc(config, token, name, args);
  const details = await rpc('meeting_detail', {p_meeting:id});
  const meeting = details.ok ? record(details.data) : null;
  if (!meeting || meeting.id !== id || meeting[role+'_user_id'] !== access.userId) return fail(403);
  const request = uuidHint(meeting.request_id);
  if (!request) return fail(409);
  let existing: Record<string, unknown> | null = null;
  let outcome: string | null = null;
  if (role === 'buyer') {
    const status = await rpc('review_status', {p_request:request});
    const row = status.ok ? record(status.data) : null;
    if (!row || row.eligible !== true || row.request_id !== request) return fail(403);
    outcome = uuidHint(row.outcome_id);
    const confirmed = await rpc('commercial_sale_detail', {p_outcome:outcome});
    if (!confirmed.ok || record(confirmed.data)?.meeting_id !== id) return fail(403);
    existing = record(row.review);
  } else {
    const result = await rpc('marketplace_seller_outcomes', {p_limit:200});
    const rows = result.ok ? record(result.data)?.items : null;
    const match = Array.isArray(rows) ? rows.find(row => row.meeting_id === id && row.request_id === request) : null;
    outcome = uuidHint(match?.outcome_id);
    if (!outcome) return fail(403);
    const source=await rpc('marketplace_request',{p_request:request});
    const profile=source.ok?uuidHint(record(source.data)?.buyer_profile_id):null;
    if(!profile) return fail(403);
    const reviews=await rpc('buyer_reviews_read',{p_profile:profile,p_offset:0});
    const eligible=reviews.ok?record(reviews.data)?.eligible:null;
    if(!Array.isArray(eligible) || !eligible.some(row=>row.outcome_id===outcome))return fail(409);
  }
  if (!outcome) return fail(403);
  const key = uuidHint(data.key);
  if (image) return key ? uploadDashboardPhoto(config,token,key,'purchase_review',image) : fail(400);
  if (data.action === 'status') return {ok:true as const, review:existing};
  const rating = data.rating;
  const body = typeof data.body === 'string' ? data.body.trim() : null;
  const photos = data.photos;
  if (data.action !== 'submit' || !key || typeof rating !== 'number' || !Number.isInteger(rating) ||
      rating < 1 || rating > 5 || body === null || body.length > 1500 || !Array.isArray(photos) ||
      photos.length > (role === 'buyer' ? 4 : 0) || photos.some(p => !uuidHint(p)) ||
      new Set(photos).size !== photos.length) return fail(400);
  const editing = data.review !== undefined;
  if (editing && (role !== 'buyer' || !existing || existing.id !== data.review ||
      !Number.isSafeInteger(data.revision))) return fail(409);
  const input = role === 'seller' ? {outcome_id:outcome,rating,body} : {
    ...(editing ? {review_id:data.review,expected_revision:data.revision} : {request_id:request}),
    rating,body,image_media_ids:photos,
  };
  const saved = await rpc(role === 'seller' ? 'buyer_review_submit' : editing ? 'review_update' : 'review_submit',
    {p_key:key,p_input:input});
  if (!saved.ok) return fail(saved.status === 403 ? 403 : 409);
  const result = record(saved.data);
  return result && uuidHint(result.id) ? {ok:true as const, review:result} : fail(503);
}

export async function POST(request: Request) {
  const photo = request.headers.get('content-type') === 'image/jpeg';
  const maxBytes = photo ? maxDashboardPhotoBytes : 12000;
  const guard = guardMutation(request, { policy:'session', json:!photo, maxBytes });
  if (!guard.ok) return guardFailure(guard);
  if (photo) {
    const image = await readDashboardJpeg(request);
    if (!image.body) return Response.json(fail(image.status), {status:image.status,headers:dashboardCache});
    const meeting = request.headers.get('x-meeting-id');
    const key = request.headers.get('x-upload-key');
    return dashboardSession((config,token) => review(config,token,{meeting,key,role:'buyer'},image.body));
  }
  const parsed = await readBoundedJson(request,maxBytes);
  const data = parsed.ok ? record(parsed.body) : null;
  if (!data) return Response.json(fail(400),{status:400,headers:dashboardCache});
  return dashboardSession((config,token) => review(config,token,data));
}
