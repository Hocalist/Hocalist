import { dashboardCache, dashboardSession } from '../../../lib/dashboard-session';
import { dashboardAccess, record } from '../../../lib/marketplace-dashboard';
import { guardFailure, guardMutation, readBoundedJson } from '../../../lib/website-guard';
import { uuidHint } from '../../../lib/website-rules';
import { callRpc } from '../../../lib/website-session';
import { dashboardBuyerHasReplied } from '../../../lib/dashboard-buyer-reply';

export async function POST(request: Request) {
  const guard = guardMutation(request, { policy: 'session', maxBytes: 1024 });
  if (!guard.ok) return guardFailure(guard);
  const parsed = await readBoundedJson(request, 1024);
  const payload = parsed.ok ? record(parsed.body) : null;
  const id = uuidHint(payload?.id);
  const key = uuidHint(payload?.key);
  const action = payload?.action;
  const revision = payload?.revision;
  const terms = uuidHint(payload?.termsRevision);
  const conversation = uuidHint(payload?.conversation);
  if (!id || !key || (action !== 'accept' && action !== 'decline') ||
      typeof revision !== 'number' || !Number.isSafeInteger(revision) || revision < 1) {
    return Response.json({ ok: false }, { status: parsed.ok ? 400 : parsed.status, headers: dashboardCache });
  }
  return dashboardSession(async (config, token) => {
    const access = await dashboardAccess(config, token);
    if (!access.ok) return access;
    if (!access.roles.includes('buyer')) return { ok: false as const, status: 403 };
    if (action === 'accept') {
      const fetched = await callRpc(config, token, 'marketplace_offer', { p_offer: id });
      if (!fetched.ok) return { ok: false as const, status: fetched.status === 401 ? 401 : fetched.status === 403 ? 403 : 503 };
      const offer = record(fetched.data);
      if (!offer || offer.id !== id || offer.buyer_user_id !== access.userId) return { ok: false as const, status: 404 };
      if (offer.status !== 'selected' || !conversation || offer.conversation_id !== conversation) {
        return { ok: false as const, status: 409, message: 'Open Chat with seller to continue with this offer.' };
      }
      if (!await dashboardBuyerHasReplied(config, token, offer, access.userId)) {
        return { ok: false as const, status: 409, message: 'Reply to the seller in this deal before confirming a meetup.' };
      }
      if (!terms || offer.accepted_revision_id !== terms || offer.revision !== revision) {
        return { ok: false as const, status: 409, message: 'The offer changed. Review the latest terms in chat.' };
      }
      const accepted = Array.isArray(offer.revisions) ? offer.revisions.map(record).find(row => row?.id === terms) : null;
      // A price requested by the buyer inherits the schedule. The meeting
      // RPC requires a seller-authored revision for one-step acceptance.
      // Send the inherited time for the seller's confirmation instead.
      if (accepted?.proposed_by_user_id === access.userId) {
        const schedule: Record<string, unknown> = { offer_id: id };
        for (const field of ['schedule_date', 'schedule_time', 'schedule_timezone', 'schedule_occurrence',
          'place_choice', 'place_label', 'place_address', 'place_id', 'place_latitude', 'place_longitude']) {
          if (accepted[field] !== null && accepted[field] !== undefined) schedule[field] = accepted[field];
        }
        const proposed = await callRpc(config, token, 'meeting_propose', {
          p_conversation: conversation, p_input: schedule, p_key: key,
        });
        if (!proposed.ok) return { ok: false as const, status: proposed.status === 401 ? 401 :
          proposed.status === 403 ? 403 : proposed.code === 'P0001' || proposed.code === '22023' ? 409 : 503 };
        const meeting = record(proposed.data);
        return meeting?.buyer_user_id === access.userId && meeting.offer_id === id && meeting.status === 'proposed'
          ? { ok: true as const, meetingStatus: 'proposed' as const } : { ok: false as const, status: 503 };
      }
    }
    const result = action === 'accept'
      ? await callRpc(config, token, 'meeting_accept_offer', {
        p_offer: id, p_expected_offer_revision: revision, p_expected_meeting_revision: null, p_key: key,
      })
      : await callRpc(config, token, 'buyer_decline_offer', {
        p_offer: id, p_expected_revision: revision, p_key: key,
      });
    if (!result.ok) {
      return { ok: false as const, status: result.status === 401 ? 401 : result.status === 403 ? 403 :
        result.code === 'P0001' || result.status === 409 ? 409 : 503 };
    }
    const data = record(result.data);
    const valid = data?.buyer_user_id === access.userId && (action === 'accept'
      ? data.offer_id === id && data.status === 'accepted'
      : data.id === id && data.status === 'declined');
    return valid ? { ok: true as const } : { ok: false as const, status: 503 };
  });
}
