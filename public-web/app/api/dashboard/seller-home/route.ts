import { dashboardSession, dashboardCache } from '../../../lib/dashboard-session';
import { dashboardAccess, dashboardPage, record, type DashboardEntry } from '../../../lib/marketplace-dashboard';
import { callRpc } from '../../../lib/website-session';
import { guardMutation, guardFailure, readBoundedJson } from '../../../lib/website-guard';
import { uuidHint } from '../../../lib/website-rules';
import sharp from 'sharp';

const count = (n: unknown) => typeof n === 'number' && Number.isSafeInteger(n) && n >= 0 ? n : null;
const text = (value: unknown) => typeof value === 'string' ? value.trim() : '';

export async function POST(request: Request) {
  const maxBytes = 1450000;
  const guard = guardMutation(request, { policy: 'session', maxBytes });
  if (!guard.ok) return guardFailure(guard);
  const payload = await readBoundedJson(request, maxBytes);
  const input = payload.ok ? record(payload.body) : null;
  const id = uuidHint(input?.id);
  const fail = (status: number) => ({ ok: false as const, status });
  if (!id || !input) return Response.json(fail(400), { status: 400, headers: dashboardCache });
  return dashboardSession(async (config, token) => {
    const access = await dashboardAccess(config, token);
    if (!access.ok) return access;
    const feedAction = ['post','like','save','unsave','delete','reply','edit','report','hide','unhide'].includes(String(input.action));
    if (!access.memberships.seller && !(access.memberships.buyer && feedAction)) return fail(403);
    const rpc = (name: string, args: Record<string, unknown>) => callRpc(config, token, name, args);
    const action = input.action;
    if (action === 'customer' || action === 'bookmark') {
      let buyer = id;
      if (action === 'bookmark') {
        const meeting = await rpc('meeting_detail', { p_meeting: id });
        const row = meeting.ok ? record(meeting.data) : null;
        const participant = uuidHint(row?.buyer_user_id);
        if (!participant || row?.seller_user_id !== access.userId || row.id !== id) return fail(403);
        buyer = participant;
      }
      if (typeof input.saved !== 'boolean' || (input.note !== undefined &&
        (typeof input.note !== 'string' || input.note.length > 2000))) return fail(400);
      const result = await rpc('seller_customer_save', { p_buyer: buyer, p_saved: input.saved, p_note: input.note ?? null });
      return result.ok && record(result.data)?.saved === input.saved ? { ok: true as const } :
        fail(!result.ok && result.status === 403 ? 403 : 409);
    }
    const area = { p_lat: null, p_lon: null };
    let result;
    if (action === 'post' || action === 'edit') {
      const title = text(input.title), body = text(input.body);
      if (!title || !body || title.length > 120 || body.length > 500 ||
          !['selling_tip','buying_advice','meetup_tip','purchase_story'].includes(String(input.topic))) return fail(400);
      if (input.topic==='selling_tip' && !access.memberships.seller) return fail(403);
      const photos = input.photos ?? [];
      if (!Array.isArray(photos) || photos.length>4 || photos.some(p=>typeof p!=='string' || p.length>349528 ||
        !/^[a-zA-Z0-9+/]+={0,2}$/.test(p))) return fail(400);
      const images:string[] = [];
      try {
        for (const photo of photos) {
          const image=sharp(Buffer.from(photo,'base64'),{limitInputPixels:4000000});
          if ((await image.metadata()).format!=='jpeg') return fail(400);
          const clean=await image.rotate().resize(1024,1024,{fit:'inside',withoutEnlargement:true}).jpeg({quality:80}).toBuffer();
          if (clean.length>262144) return fail(400);
          images.push(clean.toString('base64'));
        }
      } catch { return fail(400); }
      const post={p_headline:title,p_body:body,p_topic:input.topic,p_photos:images};
      if (action==='edit' && count(input.version)===null) return fail(400);
      result=action==='edit' ? await rpc('community_edit_post',{...post,p_post:id,p_version:input.version}) :
        await rpc('community_publish_checked_at',{...area,...post,p_id:id,p_acknowledge:input.acknowledge===true});
    } else if (action==='reply') {
      const body=text(input.body), reply=uuidHint(input.reply);
      if (!reply || !body || body.length>500) return fail(400);
      result=await rpc('community_publish_at',{...area,p_id:reply,p_parent:id,p_body:body});
    } else if (action==='report') {
      const reason=text(input.reason);
      if (!['spam','harassment','marketplace','other'].includes(reason)) return fail(400);
      const reply=uuidHint(input.reply);
      if (input.reply!==undefined && !reply) return fail(400);
      result=await rpc(reply?'community_report_reply_at':'community_report_post_at',
        {...area,p_post:id,p_reason:reason,...(reply?{p_reply:reply}:{})});
    } else if (action === 'like' && typeof input.liked === 'boolean') {
      result = await rpc('community_like_at', { ...area, p_post:id, p_liked:input.liked });
    } else if (action === 'save' || action === 'unsave' || action==='hide' || action==='unhide') {
      result = await rpc('community_post_preference_at', { ...area, p_post:id, p_action:action });
    } else if (action === 'delete') {
      result = await rpc('community_delete_post', { p_post:id });
    } else return fail(400);
    if (!result.ok && result.code==='HC001') return {...fail(409),similar:true};
    return result.ok ? { ok: true as const } : fail(!result.ok && result.status === 403 ? 403 : 409);
  });
}

export async function GET(request: Request) {
  const params = new URL(request.url).searchParams;
  const view = params.get('view');
  return dashboardSession(async (config, token) => {
    const access = await dashboardAccess(config, token);
    if (!access.ok) return access;
    if (!access.memberships.seller && !(access.memberships.buyer && view === 'feed')) return { ok: false as const, status: 403 };
    const rpc = (name: string, args: Record<string, unknown> = {}) => callRpc(config, token, name, args);

    if (view === 'wallet') {
      const result = await rpc('commercial_credit_wallet');
      const wallet = result.ok ? record(result.data) : null;
      if (!wallet) return { ok: false as const, status: 503 };
      return { ok: true as const, wallet: {
        scale: count(wallet.hc_scale), available: count(wallet.available_minor), reserved: count(wallet.reserved_minor),
        remaining: count(wallet.complimentary_remaining), weekly: record(wallet.weekly), plan: text(wallet.pricing_plan),
        plans: Array.isArray(wallet.plan_terms) ? wallet.plan_terms.map(record) : [],
      } };
    }
    if (view === 'customers') {
      const result = await rpc('seller_customers');
      if (!result.ok) return { ok: false as const, status: result.code === '42501' ? 403 : 503 };
      const rows = record(result.data)?.items;
      if (!Array.isArray(rows)) return { ok: false as const, status: 503 };
      return { ok: true as const, customers: rows.flatMap(value => {
        const row = record(value);
        const id = uuidHint(row?.buyer_id);
        return id && row?.saved === true ? [{ id, name: text(row.display_name), note: text(row.note) }] : [];
      }) };
    }
    if (view === 'feed') {
      const area={p_lat:null,p_lon:null};
      const post=uuidHint(params.get('post'));
      if (params.has('post') && !post) return {ok:false as const,status:400};
      if (post) {
        const index=params.get('photo');
        if (index!==null && !/^[0-3]$/.test(index)) return {ok:false as const,status:400};
        const result=index===null ? await rpc('community_replies_at',{...area,p_post:post}) :
          await rpc('community_photo_index_at',{...area,p_post:post,p_position:Number(index)});
        if (!result.ok) return {ok:false as const,status:result.status===401?401:403};
        return {ok:true as const,content:result.data};
      }
      const filter=params.get('filter');
      const result = await rpc(filter==='saved'?'community_saved_at':filter==='mine'?'community_my_posts_at':'community_feed_at',area);
      if (!result.ok || !Array.isArray(result.data)) return { ok: false as const, status: 503 };
      return { ok: true as const, posts: result.data.flatMap(value => {
        const row = record(value);
        const id = uuidHint(row?.id);
        return id ? [{ id, author: text(row?.author_name), title: text(row?.headline), body: text(row?.body),
          own: row?.is_author === true, liked: row?.liked === true, saved: row?.saved === true, likes: count(row?.likes),
          photos:Math.min(4,count(row?.photo_count)??0),topic:text(row?.topic),version:count(row?.edit_version),
          replies:count(row?.replies)??0 }] : [];
      }) };
    }
    if (view !== null) return { ok: false as const, status: 400 };

    const page = (section: 'offers' | 'meetups') => dashboardPage(config, token, {
      role: 'seller', section, request: null, cursor: null,
    });
    const [offers, meetings, stats, health, plan, inbox] = await Promise.all([
      page('offers'), page('meetups'), rpc('seller_home_summary'), rpc('account_health_status'),
      rpc('account_entitlement'), rpc('chat_inbox', { p_page_size: 50, p_cursor: null }),
    ]);
    if (!offers.ok) return offers;
    if (!meetings.ok) return meetings;
    const metrics = stats.ok ? record(stats.data) : null;
    const account = health.ok ? record(health.data) : null;
    const score = count(record(account?.conduct)?.score);
    const now = Date.now();
    const expired = new Set(meetings.entries.filter(m => m.status === 'accepted' &&
      m.meetingExpires && Date.parse(m.meetingExpires) <= now).map(m => m.offerId));
    const eligible = offers.entries.filter(o => !expired.has(o.id));
    const active = eligible.filter(o => o.conversation && ['selected', 'submitted'].includes(o.status ?? ''));
    const activeIds = new Set(active.map(o => o.id));
    const upcoming = meetings.entries.filter(m => m.offerId && activeIds.has(m.offerId) &&
      ['accepted', 'reschedule_proposed'].includes(m.status ?? '') && m.date && Number.isFinite(Date.parse(m.date)))
      .sort((a, b) => {
        const left = Date.parse(a.date!), right = Date.parse(b.date!);
        if (left < now && right < now) return right - left;
        if (left < now) return 1;
        if (right < now) return -1;
        return left - right;
      });
    const latest = eligible.slice(0, 3);
    const byId = new Map(offers.entries.map(o => [o.id, o]));
    const selected = new Set([...latest, ...active.slice(0, 2)]);
    for (const meeting of upcoming.slice(0, 3)) {
      const offer = byId.get(meeting.offerId!);
      if (offer) selected.add(offer);
    }
    // The seller-facing request projection returns only the buyer's general area.
    const requests = new Map<string, Promise<DashboardEntry | null>>();
    async function describe(offer: DashboardEntry) {
      const id = offer.requestId;
      if (!id) return offer;
      if (!requests.has(id)) {
        requests.set(id, dashboardPage(config, token, {
          role: 'seller', section: 'leads', request: null, cursor: null, focus: id,
        }).then(page => page.ok ? page.entries[0] ?? null : null));
      }
      const lead = await requests.get(id);
      return { ...offer, partyName: lead?.partyName ?? null, location: lead?.detail ?? null, budget: lead?.price ?? null };
    }
    const described = await Promise.all([...selected].map(describe));
    const next = upcoming[0];
    const status = next ? await rpc('meeting_detail', { p_meeting: next.id }) : null;
    const detail = status?.ok ? record(status.data) : null;
    const schedule = record(detail?.accepted_schedule);
    const mapsPlace = next && detail?.id === next.id ? text(schedule?.place_address) || text(schedule?.place_label) : '';
    const pin = next && detail?.id === next.id && detail.purchase_selected === true && detail.status === 'accepted'
      ? await rpc('sale_pin', { p_meeting: next.id, p_action: 'status', p_pin: null }) : null;
    const pinState = pin?.ok ? text(record(pin.data)?.status) : '';
    const canEnterPin = !!pinState && !['confirmed','completed_elsewhere','locked','support_required','expired',
      'meeting_not_accepted','invoice_case_open','invoice_acceptance_required','invoice_checkout_required',
      'invoice_fee_unavailable','purchase_seller_required'].includes(pinState);
    const threads = inbox.ok ? record(inbox.data)?.items : null;
    const unread = Array.isArray(threads) ? threads.reduce((n, thread) => n + (count(record(thread)?.unread_count) ?? 0), 0) : null;
    return {
      ok: true as const, user: access.userId, leads: count(metrics?.leads_targeted), closed: count(metrics?.deals_closed),
      timezone: text(metrics?.timezone), score: score !== null && score <= 100 ? score : null,
      restricted: Array.isArray(account?.restrictions) && account.restrictions.length > 0,
      plan: plan.ok ? text(record(plan.data)?.effective_plan) : '', unread,
      canEnterPin, mapsPlace, recent: described.slice(0, latest.length), deals: active.slice(0, 2).map(o => described.find(d => d.id === o.id)!),
      upcoming: upcoming.slice(0, 3).map(meeting => ({ meeting, offer: described.find(d => d.id === meeting.offerId)! })),
    };
  });
}
