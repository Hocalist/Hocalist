import { dashboardCache, dashboardSession } from '../../../lib/dashboard-session';
import { dashboardAccess, record } from '../../../lib/marketplace-dashboard';
import { guardFailure, guardMutation, readBoundedJson } from '../../../lib/website-guard';
import { uuidHint } from '../../../lib/website-rules';
import { callRpc } from '../../../lib/website-session';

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
  if (!id || !key || (action !== 'accept' && action !== 'decline') ||
      typeof revision !== 'number' || !Number.isSafeInteger(revision) || revision < 1) {
    return Response.json({ ok: false }, { status: parsed.ok ? 400 : parsed.status, headers: dashboardCache });
  }
  return dashboardSession(async (config, token) => {
    const access = await dashboardAccess(config, token);
    if (!access.ok) return access;
    if (!access.roles.includes('buyer')) return { ok: false as const, status: 403 };
    let expected = revision;
    if (action === 'accept') {
      const fetched = await callRpc(config, token, 'marketplace_offer', { p_offer: id });
      if (!fetched.ok) return { ok: false as const, status: fetched.status === 401 ? 401 : fetched.status === 403 ? 403 : 503 };
      const offer = record(fetched.data);
      if (!offer || offer.id !== id || offer.buyer_user_id !== access.userId) return { ok: false as const, status: 404 };
      if (offer.status === 'submitted' && offer.revision === revision && terms) {
        const picked = await callRpc(config, token, 'marketplace_command', {
          p_operation: 'offer.select', p_key: key,
          p_input: { offer_id: id, expected_offer_revision: revision, revision_id: terms },
        });
        if (!picked.ok) return { ok: false as const, status: picked.status === 401 ? 401 :
          picked.status === 403 ? 403 : picked.code === 'P0001' ? 409 : 503 };
        const selected = record(picked.data);
        if (selected?.id !== id || selected.buyer_user_id !== access.userId ||
            selected.accepted_revision_id !== terms || typeof selected.revision !== 'number') {
          return { ok: false as const, status: 503 };
        }
        expected = selected.revision;
      } else if (offer.status === 'selected' && terms && offer.accepted_revision_id === terms &&
          (offer.revision === revision || offer.revision === revision + 1)) {
        expected = Number(offer.revision);
        const accepted = Array.isArray(offer.revisions) ? offer.revisions.map(record).find(row => row?.id === terms) : null;
        const conversation = uuidHint(offer.conversation_id);
        // A price requested by the buyer inherits the schedule. The meeting
        // RPC requires a seller-authored revision for one-step acceptance.
        // Send the inherited time for the seller's confirmation instead.
        if (accepted?.proposed_by_user_id === access.userId && conversation) {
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
      } else return { ok: false as const, status: 409 };
    }
    const result = action === 'accept'
      ? await callRpc(config, token, 'meeting_accept_offer', {
        p_offer: id, p_expected_offer_revision: expected, p_expected_meeting_revision: null, p_key: key,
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
