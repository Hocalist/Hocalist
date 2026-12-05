import { dashboardAccess, record, type DashboardRole, type Row } from './marketplace-dashboard';
import { callRpc, type SiteConfig } from './website-session';
import { uuidHint } from './website-rules';

type Target = { kind: 'offer' | 'meeting' | 'chat' | 'request'; id: string; deal?: string };
export type NotificationItem = {
  id: string; title: string; body: string; created: string; read: boolean; target: Target | null;
};
export type NotificationPage = { items: NotificationItem[]; unread: number; next: string | null };
export type NotificationDestination = {
  role: DashboardRole; section: 'offers' | 'meetups' | 'chats' | 'leads';
  focus?: string; chat?: { conversation: string; offer: string | null };
};

const fail = (status: number) => ({ ok: false as const, status });
const count = (value: unknown) => typeof value === 'number' && Number.isSafeInteger(value) && value >= 0;
const text = (value: unknown, max: number) => typeof value === 'string' ? value.slice(0, max) : '';
function rows(value: unknown): Row[] {
  return Array.isArray(value) ? value.flatMap((item: unknown) => {
    const row = record(item);
    return row ? [row] : [];
  }) : [];
}

export function notificationTarget(row: Row): Target | null {
  const payload = record(row.payload);
  const offer = uuidHint(payload?.offer_id);
  const conversation = uuidHint(payload?.conversation_id);
  const source = uuidHint(row.source_id);
  const link = typeof row.deep_link === 'string' ? /^hocalist:\/\/(chat|offers|meetings)\/([a-f0-9-]{36})$/i.exec(row.deep_link) : null;
  if (row.kind === 'new_offer') {
    const id = offer ?? (link?.[1] === 'offers' ? uuidHint(link[2]) : source);
    return id ? { kind: 'offer', id } : null;
  }
  if (row.kind === 'new_message' || payload?.event === 'price_proposal' || payload?.event === 'price_response') {
    if (uuidHint(payload?.enquiry_id)) return null;
    const id = conversation ?? (link?.[1] === 'chat' ? uuidHint(link[2]) : null);
    return id ? { kind: 'chat', id, ...(offer ? { deal: offer } : {}) } : null;
  }
  if (row.kind === 'meeting_update') {
    const id = uuidHint(payload?.meeting_id) ?? (link?.[1] === 'meetings' ? uuidHint(link[2]) : null);
    return id ? { kind: 'meeting', id } : null;
  }
  if (row.kind === 'request_update') {
    const id = uuidHint(payload?.request_id) ?? source;
    return id ? { kind: 'request', id } : null;
  }
  return null;
}

export async function desktopNotifications(config: SiteConfig, token: string, action: unknown) {
  const args = record(action);
  const access = await dashboardAccess(config, token);
  if (!access.ok) return access;
  const rpc = (name: string, params: Record<string, unknown> = {}) => callRpc(config, token, name, params);
  function failure(result: { status: number; code: string | null }) {
    return fail(result.code === 'P0002' ? 404 : [400, 401, 403, 404].includes(result.status) ? result.status : 503);
  }
  if (args?.type === 'inbox') {
    const cursor = args.cursor === null || args.cursor === undefined ? null : text(args.cursor, 128);
    if (cursor !== null && (!cursor || cursor !== args.cursor)) return fail(400);
    const result = await rpc('notification_inbox', { p_limit: 25, p_cursor: cursor });
    if (!result.ok) return failure(result);
    const page = record(result.data);
    if (!page || !Array.isArray(page.items) || !count(page.unread_count)) return fail(503);
    const items: NotificationItem[] = rows(page.items).flatMap(row => {
      const id = uuidHint(row.id);
      return id ? [{ id, title: text(row.title, 220) || 'Hocalist update', body: text(row.body, 500),
        created: text(row.created_at, 64), read: typeof row.read_at === 'string', target: notificationTarget(row) }] : [];
    });
    return { ok: true as const, items, unread: page.unread_count, next: text(page.next_cursor, 128) || null };
  }
  if (args?.type === 'all') {
    const result = await rpc('notification_mark_all_read');
    return result.ok && count(record(result.data)?.marked) ? { ok: true as const } :
      result.ok ? fail(503) : failure(result);
  }
  const notification = uuidHint(args?.id);
  if (!notification || (args?.type !== 'read' && args?.type !== 'open')) return fail(400);
  let destination: NotificationDestination | null = null;
  if (args.type === 'open') {
    const target = record(args.target);
    const id = uuidHint(target?.id);
    if (!id || !target) return fail(400);
    if (target.kind === 'chat') {
      const result = await rpc('chat_conversation', { p_conversation: id });
      if (!result.ok) return failure(result);
      const conversation = record(result.data);
      const member = rows(conversation?.members).find(row => row.user_id === access.userId &&
        !row.revoked_at && access.roles.includes(row.role as DashboardRole));
      if (conversation?.id !== id || !member) return fail(404);
      const deals = await rpc('chat_deals', { p_conversation: id });
      if (!deals.ok) return failure(deals);
      const options = rows(record(deals.data)?.items).filter(row =>
        row[`${member.role}_user_id`] === access.userId && uuidHint(row.id));
      const requested = uuidHint(target.deal);
      if (requested && !options.some(item => item.id === requested)) return fail(404);
      const fallback = options.length === 1 ? uuidHint(options[0].id) : null;
      destination = { role: member.role as DashboardRole, section: 'chats', chat: { conversation: id, offer: requested ?? fallback } };
    } else if (target.kind === 'offer' || target.kind === 'meeting' || target.kind === 'request') {
      const section = target.kind === 'offer' ? 'offers' : target.kind === 'meeting' ? 'meetups' : 'leads';
      const result = await (section === 'offers' ? rpc('marketplace_offer', { p_offer: id }) :
        section === 'meetups' ? rpc('meeting_detail', { p_meeting: id }) :
        rpc('marketplace_request', { p_request: id }));
      if (!result.ok) return failure(result);
      const item = record(result.data);
      const role = section === 'leads' ? (access.roles.includes('seller') && !item?.buyer_user_id ? 'seller' : null) :
        access.roles.find(role => item?.[`${role}_user_id`] === access.userId);
      if (!role || (section === 'leads' ? item?.request_id !== id : item?.id !== id)) return fail(404);
      destination = { role, section, focus: id };
    } else return fail(400);
  }
  const saved = await rpc('notification_mark_read', { p_notification: notification });
  if (!saved.ok) return failure(saved);
  const row = record(saved.data);
  return row?.id === notification && row.read_at ? { ok: true as const, destination } : fail(503);
}
