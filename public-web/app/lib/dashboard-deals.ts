import { dashboardAccess, record, type DashboardRole } from './marketplace-dashboard';
import { callRpc, type SiteConfig } from './website-session';
import { uuidHint } from './website-rules';
import { reportReasons, seriousChatReasons } from './chat-report-reasons';
import { dashboardBuyerHasReplied } from './dashboard-buyer-reply';
import { desktopBalanceMinor } from './desktop-billing';

const fail = (status: number, message?: string) => ({ ok: false as const, status, message });
const success = <T>(data: T) => ({ ok: true as const, data });
const short = (value: unknown, max: number) =>
  typeof value === 'string' && value.trim().length <= max ? value.trim() : '';
const revision = (value: unknown) => typeof value === 'number' && Number.isSafeInteger(value) && value > 0 ? value : null;
const items = (value: unknown) => Array.isArray(value) ? value.flatMap(item => {
  const row = record(item);
  return row ? [row] : [];
}) : [];
const offerPrice = (value: unknown) => {
  const match = /^(\d{1,8})(?:\.(\d{1,2}))?$/.exec(short(value, 12));
  return match ? Number(match[1]) * 100 + Number((match[2] ?? '').padEnd(2, '0')) : 0;
};
const minorAmount = (value: unknown): value is number =>
  typeof value === 'number' && Number.isSafeInteger(value) && value > 0;

export function dashboardSchedule(value: unknown, allowEmptyPlace = false) {
  const draft = record(value);
  const date = short(draft?.date, 10);
  const time = short(draft?.time, 5);
  const zone = short(draft?.zone, 100);
  const place = short(draft?.place, 160);
  const address = short(draft?.address, 250);
  if (!/^\d{4}-\d{2}-\d{2}$/.test(date) || !/^([01]\d|2[0-3]):[0-5]\d$/.test(time) || (!place && !allowEmptyPlace)) return null;
  try { new Intl.DateTimeFormat('en-US', { timeZone: zone }); } catch { return null; }
  const occurrence = draft?.occurrence;
  return {
    schedule_date: date, schedule_time: time, schedule_timezone: zone,
    ...(occurrence === 'earlier' || occurrence === 'later' ? { schedule_occurrence: occurrence } : {}),
    place_choice: 'specific_place', place_label: place, place_address: address || null,
  };
}

export async function desktopDeal(config: SiteConfig, token: string, input: unknown) {
  const args = record(input);
  const role = args?.role as DashboardRole;
  if (!args || (role !== 'buyer' && role !== 'seller')) return fail(400);
  const access = await dashboardAccess(config, token);
  if (!access.ok) return access;
  if (!access.roles.includes(role)) return fail(403);
  const { userId } = access;
  const id = uuidHint(args.id);
  const key = uuidHint(args.key);
  const action = args.action;
  const rpc = (name: string, params: Record<string, unknown> = {}) => callRpc(config, token, name, params);
  const command = (name: string, values: Record<string, unknown>) => rpc('marketplace_command', {
    p_operation: name, p_key: key, p_input: values,
  });
  type Result = Awaited<ReturnType<typeof rpc>>;
  function error(result: Extract<Result, { ok: false }>) {
    const code = result.message.split(/[:\s]/, 1)[0];
    const messages: Record<string, string> = {
      ambiguous_local_time: 'That time occurs twice. Choose the first or second occurrence.',
      nonexistent_local_time: 'That time does not exist in this time zone. Choose another time.',
      offer_exists: 'You already sent an offer for this request. Check Offers.',
      insufficient_credits: 'There are not enough available targeting credits. Check Plans & Credits.',
      insufficient_single_batch: 'No eligible credit batch covers this offer. Check Plans & Credits.',
      insufficient_targeting_credits: 'There are not enough available targeting credits. Check Plans & Credits.',
      payment_setup_required: 'Set up your targeting payment before sending an offer.',
      offer_payment_setup_required: 'Set up your targeting payment before sending an offer.',
      weekly_limit_reached: 'You have reached your weekly targeting limit.',
      weekly_target_limit: 'You have reached your weekly targeting limit.',
      offer_withdraw_plan_required: 'Offer withdrawal is available to Pro and Elite sellers.',
      withdrawal_quote_changed: 'The fee or your benefits changed. Review the updated withdrawal before confirming.',
      withdrawal_update_required: 'Review the withdrawal again before confirming.',
      offer_withdraw_buyer_responded: 'This buyer already responded, so the offer can no longer be withdrawn.',
      offer_not_open: 'This offer is no longer open for changes.',
      price_deal_closed: 'This deal is closed to price changes.',
      price_proposal_pending: 'Respond to the current price proposal before sending another.',
      price_proposal_resolved: 'This price proposal has already been resolved.',
      invalid_price_proposal: 'Enter a price different from the current agreed price.',
    };
    const status = [401, 403, 404, 409, 429].includes(result.status) ? result.status :
      result.code === 'P0001' || result.code === '22023' ? 409 : result.status === 400 ? 400 : 503;
    return fail(status, messages[code]);
  }
  const owned = (row: ReturnType<typeof record>) => row?.[`${role}_user_id`] === userId;

  if (action === 'editOffer' || action === 'reviseOffer' || action === 'withdrawOffer' || action === 'previewWithdrawal') {
    if (role !== 'seller' || !id) return fail(role !== 'seller' ? 403 : 400);
    const current = await rpc('marketplace_offer', { p_offer: id });
    if (!current.ok) return error(current);
    const offer = record(current.data);
    if (!offer || offer.id !== id || !owned(offer)) return fail(404);
    if (action === 'previewWithdrawal' || action === 'withdrawOffer') {
      const expected = revision(args.revision);
      if (!expected || expected !== offer.revision || offer.can_withdraw === false ||
          !['submitted', 'selected'].includes(String(offer.status))) return fail(409);
      if (offer.can_withdraw === true) {
        if (action === 'previewWithdrawal') {
          const result = await rpc('offer_withdrawal_preview', { p_offer: id });
          if (!result.ok) return error(result);
          const quote = record(result.data);
          if (!quote || !['pro', 'elite'].includes(String(quote.plan)) ||
              ![quote.remaining, quote.refund_micro_hc, quote.release_micro_hc, quote.fee_micro_hc]
                .every(value => typeof value === 'number' && Number.isSafeInteger(value) && value >= 0) ||
              ![quote.uses_benefit, quote.deferred, quote.lead_used].every(value => typeof value === 'boolean')) return fail(503);
          return success(quote);
        }
        // The database compares this exact preview under lock before applying any charge.
        if (!record(args.preview)) return fail(409);
      } else {
        if (offer.status !== 'submitted' || offer.accepted_revision_id || args.preview) return fail(409);
        if (action === 'previewWithdrawal') return success({ legacy: true });
      }
    }
    const terms = items(offer.revisions).filter(row => row.status === 'proposed').at(-1);
    const schedule = terms ? {
      date: short(terms.schedule_date, 10), time: short(terms.schedule_time, 8),
      zone: short(terms.schedule_timezone, 100), place: short(terms.place_label, 160),
      address: short(terms.place_address, 250), occurrence: short(terms.schedule_occurrence, 8),
    } : null;
    if (action === 'editOffer') {
      if (offer.status !== 'submitted' || !terms || !schedule || !minorAmount(terms.price_minor)) return fail(409);
      const entitlement = await rpc('account_entitlement');
      const plan = entitlement.ok ? record(entitlement.data)?.effective_plan : null;
      return success({ revision: revision(offer.revision), price: (terms.price_minor / 100).toFixed(2),
        text: typeof terms.message === 'string' ? terms.message : '', photos: terms.image_media_ids ?? [], schedule,
        canWithdraw: offer.can_withdraw === true || (offer.can_withdraw === undefined &&
          (plan === 'pro' || plan === 'elite') && !offer.accepted_revision_id) });
    }
    const expected = revision(args.revision);
    if (!key || !expected) return fail(400);
    let input: Record<string, unknown> = { offer_id: id, expected_offer_revision: expected };
    if (action === 'withdrawOffer' && offer.can_withdraw === true) input.withdrawal_preview = args.preview;
    if (action === 'reviseOffer') {
      const message = typeof args.text === 'string' && args.text.trim().length <= 500 ? args.text.trim() : null;
      const price = offerPrice(args.price);
      const dates = record(args.schedule);
      const samePlace = !!schedule && dates?.place === schedule.place && dates?.address === schedule.address;
      const planned = dashboardSchedule(args.schedule, samePlace && !!terms?.place_choice);
      const photos = Array.isArray(args.photos) && args.photos.length <= 8 ? args.photos.map(uuidHint) : null;
      if (!terms || !planned || !price || message === null || !photos ||
          photos.some(photo => !photo) || new Set(photos).size !== photos.length) return fail(400);
      input = { ...input, ...planned, price_minor: price, currency_code: terms.currency_code,
        message, image_media_ids: photos, ...(samePlace ? {
          place_choice: terms.place_choice, place_label: terms.place_label ?? null,
          place_address: terms.place_address ?? null, place_id: terms.place_id ?? null,
          ...(typeof terms.place_latitude === 'number' && typeof terms.place_longitude === 'number'
            ? { place_latitude: terms.place_latitude, place_longitude: terms.place_longitude } : {}),
        } : {}) };
    }
    const result = await command(action === 'reviseOffer' ? 'offer.revise' : 'offer.withdraw', input);
    if (!result.ok) return error(result);
    const updated = record(result.data);
    return updated?.id === id && owned(updated) && updated.status === (action === 'reviseOffer' ? 'submitted' : 'withdrawn')
      ? success({ id }) : fail(503);
  }

  if (action === 'funding') {
    if (role !== 'seller') return fail(403);
    const result = await rpc('commercial_credit_wallet');
    if (!result.ok) return error(result);
    const wallet = record(result.data);
    if (!wallet) return fail(503);
    if (wallet.hc_scale === 1000000) {
      // Offers are free to send. The server checks the actual fee at reply or confirmation.
      return success({ method: 'credits', initial: null, total: null,
        availableCredits: desktopBalanceMinor(wallet) });
    }
    const paygo = record(wallet.paygo);
    const eligible = items(wallet.batches).find(batch =>
      typeof batch.balance_minor === 'number' && typeof batch.reserved_minor === 'number' &&
      typeof batch.winning_total_minor === 'number' &&
      batch.balance_minor - batch.reserved_minor >= batch.winning_total_minor);
    const rate = eligible ?? paygo;
    const initial = eligible ? rate?.initial_fee_minor : rate?.initial_minor;
    const total = eligible ? rate?.winning_total_minor : rate?.winning_minor;
    return success({ method: eligible ? 'credits' : paygo?.enabled && paygo.authorised ? 'card' : null,
      initial: typeof initial === 'number' ? initial : null,
      total: typeof total === 'number' ? total : null,
      availableCredits: typeof wallet.available_minor === 'number' ? wallet.available_minor : null });
  }

  if (action === 'sendOffer') {
    if (role !== 'seller') return fail(403);
    const schedule = dashboardSchedule(args.schedule);
    const minor = offerPrice(args.price);
    const message = short(args.text, 250);
    const photoIds = Array.isArray(args.photos) && args.photos.length <= 6 ? args.photos.map(uuidHint) : null;
    if (!id || !key || !schedule || minor < 1 || typeof args.text !== 'string' || args.text.trim().length > 250 || args.approved !== true ||
        !photoIds || photoIds.some(photo => !photo) || new Set(photoIds).size !== photoIds.length) return fail(400);
    const input = {
      request_id: id, price_minor: minor, currency_code: 'USD', message, image_media_ids: photoIds, ...schedule,
    };
    const result = await rpc('seller_submit_offer_v2', { p_key: key, p_input: input });
    if (!result.ok) return error(result);
    const offer = record(result.data);
    return owned(offer) && offer?.request_id === id && uuidHint(offer.id) ? success({ id: offer.id }) : fail(503);
  }

  if (action === 'openChat') {
    if (!id || !key) return fail(400);
    const fetched = await rpc('marketplace_offer', { p_offer: id });
    if (!fetched.ok) return error(fetched);
    const offer = record(fetched.data);
    if (!owned(offer) || offer?.id !== id) return fail(404);
    let selected = offer;
    if (role === 'buyer' && offer.status === 'submitted') {
      const current = revision(offer.revision);
      const terms = uuidHint(args.termsRevision);
      if (!current || !terms || current !== revision(args.revision)) {
        return fail(409, 'This offer changed. Refresh and review it again.');
      }
      const result = await command('offer.select', {
        offer_id: id, revision_id: terms, expected_offer_revision: current,
      });
      if (!result.ok) return error(result);
      const updated = record(result.data);
      if (!updated || !owned(updated) || updated.id !== id || updated.status !== 'selected') return fail(503);
      selected = updated;
    }
    const existing = uuidHint(selected?.conversation_id);
    if (existing) return success({ conversation: existing, offer: id });
    if (selected?.status !== 'selected') return fail(409, 'The buyer can open this conversation from your offer.');
    const result = await command('conversation.open_offer', { offer_id: id });
    if (!result.ok) return error(result);
    const conversation = uuidHint(record(result.data)?.conversation_id);
    return conversation ? success({ conversation, offer: id }) : fail(503);
  }

  const isMember = (row: ReturnType<typeof record>) => items(row?.members).some(member =>
    member.user_id === userId && member.role === role && !member.revoked_at);
  if (action === 'blockState' || action === 'blockChat' || action === 'unblockChat') {
    if (!id) return fail(400);
    if (action === 'blockChat') {
      const detail = await rpc('chat_conversation', { p_conversation: id });
      if (!detail.ok) return error(detail);
      const conversation = record(detail.data);
      if (conversation?.id !== id || !isMember(conversation)) return fail(404);
    }
    const result = action === 'blockChat' ? await rpc('chat_block', { p_conversation: id, p_reason: null }) :
      action === 'unblockChat' ? await rpc('chat_unblock', { p_conversation: id }) :
        await rpc('chat_block_state', { p_conversation: id });
    if (!result.ok) return error(result);
    const row = record(result.data);
    return row?.conversation_id === id && typeof row.can_message === 'boolean' &&
      typeof row.is_blocked_by_me === 'boolean' && typeof row.blocked_by_counterpart === 'boolean'
      ? success({ mine: row.is_blocked_by_me, theirs: row.blocked_by_counterpart, canMessage: row.can_message }) : fail(503);
  }
  if (action === 'inbox') {
    const cursor = short(args.cursor, 512);
    const result = await rpc('chat_inbox', { p_page_size: 50, ...(cursor ? { p_cursor: cursor } : {}) });
    if (!result.ok) return error(result);
    const data = record(result.data);
    if (!Array.isArray(data?.items)) return fail(503);
    const threads = items(data.items).flatMap(item => {
      const conversation = record(item.conversation);
      const conversationId = uuidHint(conversation?.id);
      if (!conversationId || !isMember(conversation) || conversation?.origin !== 'targeted_request') return [];
      return [{ id: conversationId, defaultOffer: uuidHint(conversation.offer_id),
        name: short(item.counterpart_display_name, 120),
        updated: short(conversation.updated_at, 64), preview: short(record(item.latest_message)?.text, 500) }];
    });
    return success({ items: threads, next: short(data.next_cursor, 512) || null });
  }

  if (action === 'messages' || action === 'sendMessage' || action === 'markRead' || action === 'conversationDeals' ||
      action === 'report' || action === 'priceState' || action === 'proposePrice' || action === 'respondPrice' || action === 'chatUpload') {
    const offer = uuidHint(args.offer);
    if (!id || (!offer && action !== 'conversationDeals')) return fail(400);
    const conversation = await rpc('chat_conversation', { p_conversation: id });
    if (!conversation.ok) return error(conversation);
    const row = record(conversation.data);
    if (row?.id !== id || !isMember(row)) return fail(404);
    if (action === 'chatUpload') {
      const [block, deals] = await Promise.all([
        rpc('chat_block_state', { p_conversation: id }), rpc('chat_deals', { p_conversation: id }),
      ]);
      if (!block.ok) return error(block);
      if (!deals.ok) return error(deals);
      if (record(block.data)?.can_message !== true) return fail(403);
      return items(record(deals.data)?.items).some(item => item.id === offer && owned(item)) ? success(null) : fail(404);
    }
    if (action === 'priceState' || action === 'proposePrice' || action === 'respondPrice') {
      const deals = await rpc('chat_deals', { p_conversation: id });
      if (!deals.ok) return error(deals);
      const offerRow = items(record(deals.data)?.items).find(offerRow => offerRow.id === offer && owned(offerRow));
      if (!offerRow) return fail(404);
      const prices = (current: typeof offerRow) => {
        const revisions = items(current.revisions);
        const agreed = revisions.find(terms => terms.id === current.accepted_revision_id);
        const pending = revisions.filter(terms => terms.status === 'proposed').at(-1);
        const pendingId = uuidHint(pending?.id);
        return { version: revision(current.revision), agreed: minorAmount(agreed?.price_minor) ? agreed.price_minor : null,
          currency: short(agreed?.currency_code, 3) || 'USD',
          enabled: current.status === 'selected' && offerRow.request_status !== 'closed' && !!agreed,
          pending: pendingId && minorAmount(pending?.price_minor) ? {
            id: pendingId, amount: pending.price_minor, own: pending.proposed_by_user_id === userId,
          } : null };
      };
      if (action === 'priceState') return success(prices(offerRow));
      const expected = revision(args.revision);
      if (!key || !expected) return fail(400);
      const price = offerPrice(args.price);
      const proposal = uuidHint(args.proposal);
      if (action === 'proposePrice' ? !price : !proposal || typeof args.accept !== 'boolean') return fail(400);
      const result = await rpc('chat_deal_price', { p_offer: offer, p_expected_revision: expected, p_key: key,
        ...(action === 'proposePrice' ? { p_price_minor: price } : { p_proposal: proposal, p_accept: args.accept }) });
      if (!result.ok) return error(result);
      const updated = record(result.data);
      return updated?.id === offer && owned(updated) ? success(prices(updated)) : fail(503);
    }
    if (action === 'report') {
      const reason = short(args.reason, 40);
      const notes = short(args.notes, 1600);
      if (!offer || !key || !Object.hasOwn(reportReasons[role], reason) ||
          (args.notes !== '' && !notes) || (reason === 'other_conduct' && !notes)) return fail(400);
      const detail = await rpc('marketplace_offer', { p_offer: offer });
      if (!detail.ok) return error(detail);
      const deal = record(detail.data);
      if (deal?.id !== offer || deal.conversation_id !== id || !owned(deal)) return fail(404);
      const counterparty = uuidHint(deal[role === 'buyer' ? 'seller_user_id' : 'buyer_user_id']);
      if (!counterparty || counterparty === userId || !items(row.members).some(member =>
        member.user_id === counterparty && member.role !== role)) return fail(404);
      const label = (reportReasons[role] as Record<string, string>)[reason];
      const body = [`Chat report from ${role}: ${label}`, `Conversation: ${id}`, `Offer: ${offer}`,
        `Reported account: ${counterparty}`, ...(notes ? ['', notes] : [])].join('\n');
      const result = role === 'buyer'
        ? await rpc('seller_conduct_report', { p_offer: offer, p_category: reason, p_body: body, p_key: key })
        : await rpc('support_command', { p_operation: 'create', p_key: key,
          p_input: { reason_code: seriousChatReasons.has(reason) ? 'safety' : 'deal', body } });
      if (!result.ok) return error(result);
      const report = record(result.data);
      const reportId = uuidHint(report?.id);
      return reportId && ['open', 'in_review', 'resolved'].includes(String(report?.status))
        ? success({ id: reportId }) : fail(503);
    }
    if (action === 'conversationDeals') {
      const [result, meetings] = await Promise.all([
        rpc('chat_deals', { p_conversation: id }), rpc('meeting_list', { p_status: null, p_limit: 50, p_cursor: null }),
      ]);
      if (!result.ok) return error(result);
      const meetingByOffer = new Map(items(meetings.ok ? record(meetings.data)?.items : null)
        .filter(owned).map(meeting => [meeting.offer_id, meeting]));
      const deals = await Promise.all(items(record(result.data)?.items).map(async item => {
        const id = uuidHint(item.id);
        if (!id || !owned(item)) return null;
        const termsRevision = uuidHint(item.accepted_revision_id);
        const version = revision(item.revision);
        const terms = items(item.revisions).find(row => row.id === termsRevision);
        const confirmedMeeting = meetingByOffer.get(id);
        const location = record(confirmedMeeting?.accepted_schedule) ?? terms;
        const meetup = role === 'buyer' && item.status === 'selected' && item.request_status === 'active' &&
          item.purchase_selected !== true && termsRevision && version && terms?.schedule_date && terms.schedule_time
          ? { revision: version, termsRevision, hasReply: await dashboardBuyerHasReplied(config, token, { ...item, conversation_id: row.id }, userId),
            needsSellerConfirmation: terms.proposed_by_user_id === userId,
            schedule: { date: short(terms.schedule_date, 10), time: short(terms.schedule_time, 8),
              zone: short(terms.schedule_timezone, 100), instant: short(terms.schedule_utc_instant, 64),
              place: short(terms.place_label, 160), address: short(terms.place_address, 250) } }
          : null;
        return { id, title: short(item.request_title, 160) || short(item.title, 160) || 'Marketplace deal', meetup,
          name: short(item[role === 'buyer' ? 'seller_display_name' : 'buyer_display_name'], 120),
          price: minorAmount(terms?.price_minor) ? terms.price_minor : null, currency: short(terms?.currency_code, 3) || 'USD',
          place: short(location?.place_label, 160) || short(location?.place_address, 250),
          description: short(terms?.message, 2000), photos: Array.isArray(terms?.image_media_ids)
            ? terms.image_media_ids.flatMap(value => uuidHint(value) ?? []).slice(0, 4) : [],
          meetingId: uuidHint(confirmedMeeting?.id), meetingStatus: short(confirmedMeeting?.status, 40),
          purchaseConfirmed: Boolean(confirmedMeeting?.purchase_status === 'confirmed' || item.status === 'completed'),
        };
      }));
      return success(deals.filter(deal => deal !== null));
    }
    const params = { p_conversation: id, p_offer: offer };
    if (action === 'markRead') {
      const last = uuidHint(args.before);
      if (!last) return fail(400);
      const result = await rpc('chat_deal_mark_read', { ...params, p_last_read: last });
      return result.ok ? success(null) : error(result);
    }
    const serialize = (value: ReturnType<typeof record>) => {
      const messageId = uuidHint(value?.id);
      return messageId && value?.conversation_id === id && value.offer_id === offer ? {
        id: messageId, own: value.sender_user_id === userId,
        text: short(value.text, 4000), time: short(value.sent_at, 64),
        photos: Array.isArray(value.attachment_media_ids)
          ? value.attachment_media_ids.flatMap(id => uuidHint(id) ?? []).slice(0, 4) : [],
      } : null;
    };
    if (action === 'sendMessage') {
      const message = short(args.text, 2000);
      const media = args.photos === undefined ? [] : Array.isArray(args.photos) && args.photos.length <= 4
        ? args.photos.map(uuidHint) : null;
      if (!key || !media || media.some(id => !id) || new Set(media).size !== media.length ||
          typeof args.text !== 'string' || args.text.trim().length > 2000 || (!message && !media.length)) return fail(400);
      const result = await (media.length ? rpc('chat_deal_send_attachment', {
        ...params, p_key: key, p_text: message, p_media_ids: media,
      }) : rpc('chat_deal_send', { ...params, p_key: key, p_text: message }));
      if (!result.ok) return error(result);
      const sent = serialize(record(result.data));
      return sent?.own ? success(sent) : fail(503);
    }
    const result = await rpc('chat_deal_messages', {
      ...params, p_page_size: 50, p_before_message: uuidHint(args.before),
    });
    if (!result.ok) return error(result);
    const data = record(result.data);
    if (!Array.isArray(data?.items)) return fail(503);
    return success({ items: items(data.items).flatMap(value => serialize(value) ?? []), next: uuidHint(data.next_cursor) });
  }

  if (!id) return fail(400);
  if (action !== 'meeting' && action !== 'pin' && action !== 'reschedule' && action !== 'respond' &&
      action !== 'cancel' && action !== 'selectSeller') return fail(400);
  const fetched = await rpc('meeting_detail', { p_meeting: id });
  if (!fetched.ok) return error(fetched);
  const meeting = record(fetched.data);
  if (!owned(meeting) || meeting?.id !== id) return fail(404);
  const accepted = record(meeting.accepted_schedule);
  const pending = record(meeting.pending_schedule);
  const summarize = (schedule: ReturnType<typeof record>) => schedule ? {
    instant: short(schedule.schedule_instant, 64),
    zone: short(schedule.schedule_timezone, 100),
    date: short(schedule.schedule_date, 10), time: short(schedule.schedule_time, 8),
    place: short(schedule.place_label, 160), address: short(schedule.place_address, 250),
  } : null;
  const current = revision(meeting.revision);
  if (action === 'meeting') {
    const result = await rpc('sale_pin', { p_meeting: id, p_action: 'status', p_pin: null });
    if (!result.ok) return error(result);
    return success({
      id, offer: uuidHint(meeting.offer_id), conversation: uuidHint(meeting.conversation_id),
      status: short(meeting.status, 32), revision: current,
      purchaseSelected: meeting.purchase_selected === true,
      accepted: summarize(accepted), pending: summarize(pending), awaitingYou: !!pending && pending.proposed_by_user_id !== userId,
      purchaseStatus: short(record(result.data)?.status, 40), retry: short(record(result.data)?.retry_at, 64),
    });
  }
  if (action === 'pin') {
    const pin = role === 'seller' ? short(args.pin, 5) : null;
    if (role === 'seller' && !/^\d{5}$/.test(pin ?? '')) return fail(400);
    const approval = role === 'buyer' ? 'paid_and_received' : 'I APPROVE';
    const review = record(args.review);
    if (args.approval !== undefined && (args.approval !== approval || review?.meeting !== id)) return fail(400);
    const result = await rpc('sale_pin', { p_meeting: id, p_action: role === 'buyer' ? 'display' : 'verify', p_pin: pin,
      ...(args.approval === approval ? { p_approval: approval, p_review: review } : {}) });
    if (!result.ok) return error(result);
    const data = record(result.data);
    const status = short(data?.status, 40);
    if (status === 'ready' && (role !== 'buyer' || !/^\d{5}$/.test(short(data?.pin, 5)))) return fail(503);
    if (status === 'confirmed' && !uuidHint(data?.outcome_id)) return fail(503);
    if (status === (role === 'buyer' ? 'invoice_confirmation_required' : 'early_approval_required')) {
      const details = record(data?.review);
      return details?.meeting === id ? success({ status, review: details }) : fail(503);
    }
    return status ? success({ status, pin: status === 'ready' ? data?.pin : null,
      expires: short(data?.expires_at, 64), retry: short(data?.retry_at, 64) }) : fail(503);
  }
  if (!key || !current || current !== revision(args.revision)) return fail(409, 'This meetup changed. Refresh and review it again.');
  if (action === 'selectSeller') {
    if (role !== 'buyer') return fail(403);
    const offerId = uuidHint(meeting.offer_id);
    if (!offerId || meeting.status !== 'accepted') return fail(409);
    const detail = await rpc('marketplace_offer', { p_offer: offerId });
    if (!detail.ok) return error(detail);
    const offer = record(detail.data);
    if (offer?.id !== offerId || !owned(offer) || !revision(offer.revision) ||
      offer.accepted_revision_id !== record(meeting.offer_summary)?.revision_id) return fail(409);
    const selected = await command('purchase.select', { offer_id: offerId, expected_offer_revision: offer.revision });
    if (!selected.ok) return error(selected);
    const result = record(selected.data);
    return result?.id === offerId && owned(result) && result.purchase_selected === true ? success({ id }) : fail(503);
  }
  const params = { p_meeting: id, p_expected_revision: current, p_key: key };
  let result: Result;
  if (action === 'reschedule') {
    const schedule = dashboardSchedule(args.schedule);
    if (!schedule) return fail(400);
    result = await rpc('meeting_reschedule_propose', { ...params, p_input: schedule });
  } else if (action === 'respond') {
    if (typeof args.accept !== 'boolean' || !pending || pending.proposed_by_user_id === userId) return fail(409);
    result = await rpc('meeting_respond', { ...params, p_accept: args.accept });
  } else {
    const reason = short(args.reason, 160);
    if (!reason) return fail(400);
    result = await rpc('meeting_cancel', { ...params, p_reason: reason });
  }
  if (!result.ok) return error(result);
  return record(result.data)?.id === id ? success({ id }) : fail(503);
}
