import { callRpc, HOCALIST_SCHEMA, type SiteConfig } from './website-session';
import { uuidHint } from './website-rules';

export type DashboardRole = 'buyer' | 'seller';
export type DashboardSection = 'requests' | 'offers' | 'meetups' | 'leads' | 'store' | 'chats' | 'rewards' | 'notifications' | 'recommended';
export type Row = Record<string, unknown>;
type Access = { ok: true; userId: string; roles: DashboardRole[]; memberships: Partial<Record<DashboardRole, string>> } | Failure;
type Failure = { ok: false; status: number; setupRequired?: true };

export const dashboardSections = {
  buyer: ['requests', 'offers', 'chats', 'meetups', 'rewards', 'notifications'],
  seller: ['leads', 'recommended', 'offers', 'chats', 'meetups', 'store', 'notifications'],
} as const satisfies Record<DashboardRole, readonly DashboardSection[]>;

export type DashboardEntry = {
  id: string;
  title: string;
  detail: string | null;
  description: string | null;
  status: string | null;
  date: string | null;
  price: string | null;
  revision: number | null;
  photos: string[];
  meeting: { time: string | null; place: string | null; needsSellerConfirmation?: boolean } | null;
  conversation: string | null;
  termsRevision: string | null;
  moderation?: string;
  matchReasons?: string[];
};

const functions: Record<Exclude<DashboardSection, 'chats' | 'rewards' | 'notifications'>, string> = {
  requests: 'marketplace_my_requests',
  offers: 'marketplace_my_offers',
  meetups: 'meeting_list',
  leads: 'marketplace_seller_leads',
  recommended: 'marketplace_recommended_leads',
  store: 'marketplace_my_store_listings',
};

export function record(value: unknown): Row | null {
  return value !== null && typeof value === 'object' && !Array.isArray(value)
    ? value as Row
    : null;
}

function details(value: unknown): string | null {
  return typeof value === 'string' && value.trim() ? value : null;
}

function money(minor: unknown, currency: unknown): string | null {
  if (typeof minor !== 'number' || !Number.isSafeInteger(minor) || minor < 0 ||
      typeof currency !== 'string' || !/^[a-z]{3}$/i.test(currency)) return null;
  return new Intl.NumberFormat('en-US', { style: 'currency', currency }).format(minor / 100);
}

export async function dashboardAccess(config: SiteConfig, token: string): Promise<Access> {
  if (!token) return { ok: false, status: 401 };
  try {
    // Membership RLS returns only the authenticated user's rows, including the
    // restriction statuses needed to match the mobile role gate.
    const url = new URL(`${config.url}/rest/v1/memberships`);
    url.searchParams.set('select', 'id,user_id,role,status');
    const response = await fetch(url, {
      headers: {
        apikey: config.anonKey,
        Authorization: `Bearer ${token}`,
        'Accept-Profile': HOCALIST_SCHEMA,
      },
      cache: 'no-store',
      signal: AbortSignal.timeout(10000),
    });
    if (!response.ok) return { ok: false, status: response.status === 401 ? 401 : 503 };
    const data: unknown = await response.json();
    if (!Array.isArray(data)) return { ok: false, status: 503 };
    if (data.length === 0) return { ok: false, status: 403, setupRequired: true };
    const rows = data.map(record);
    const userId = uuidHint(rows[0]?.user_id);
    if (!userId ||
        rows.some(row => !row || row.user_id !== userId || row.status === 'restricted' || row.status === 'disabled')) {
      return { ok: false, status: 403 };
    }
    const roles = (['buyer', 'seller'] as const).filter(role =>
      rows.some(row => row?.role === role && row.status === 'active'));
    const memberships: Partial<Record<DashboardRole, string>> = {};
    for (const role of roles) {
      const id = uuidHint(rows.find(row => row?.role === role && row.status === 'active')?.id);
      if (id) memberships[role] = id;
    }
    return roles.length ? { ok: true, userId, roles, memberships } : { ok: false, status: 403 };
  } catch {
    return { ok: false, status: 503 };
  }
}

export function dashboardQuery(params: URLSearchParams): {
  role: DashboardRole | null;
  section: DashboardSection | null;
  cursor: string | null;
  request: string | null;
  focus?: string | null;
} | null {
  const role = params.get('role');
  const section = params.get('section');
  const cursor = params.get('cursor');
  const rawRequest = params.get('request');
  const request = uuidHint(rawRequest);
  const rawFocus = params.get('focus');
  const focus = uuidHint(rawFocus);
  if ((role !== null && role !== 'buyer' && role !== 'seller') ||
      (section !== null && !['chats', 'rewards', 'notifications'].includes(section) && !Object.hasOwn(functions, section)) ||
      (rawRequest !== null && (!request || role !== 'buyer' || section !== 'offers')) ||
      (rawFocus !== null && (!focus || !role || rawRequest !== null || cursor !== null || !['offers', 'meetups', 'leads'].includes(section ?? ''))) ||
      (cursor !== null && (cursor.length > 512 || !cursor.trim()))) return null;
  return { role, section: section as DashboardSection | null, cursor, request, ...(focus ? { focus } : {}) };
}

function dashboardEntry(
  row: Row,
  section: DashboardSection,
  role: DashboardRole,
  userId: string,
): DashboardEntry | null {
  const isLead = section === 'leads' || section === 'recommended';
  const id = uuidHint(isLead ? row.request_id : row.id);
  if (!id) return null;
  if (section === 'offers' || section === 'meetups') {
    if (row[`${role}_user_id`] !== userId) return null;
  }
  if (section === 'store' && row.seller_user_id !== userId) return null;
  const revisions = Array.isArray(row.revisions) ? row.revisions.map(record) : [];
  const revision = (typeof row.accepted_revision_id === 'string'
    ? revisions.find(value => value?.id === row.accepted_revision_id) : null) ??
    revisions.at(-1);
  const rawPhotos = section === 'offers' ? revision?.image_media_ids : row.image_media_ids;
  const budget = record(row.budget);
  const minimum = money(budget?.minimum_minor, budget?.currency);
  const maximum = money(budget?.maximum_minor, budget?.currency);
  const budgetLabel = minimum && maximum && minimum !== maximum ? `${minimum} – ${maximum}` : maximum ?? minimum;
  const meetingOffer = record(row.offer_summary);
  const schedule = record(row.accepted_schedule) ?? record(row.pending_schedule);
  const title = details(row.title) ?? details(row.request_title) ??
    (section === 'offers' && role === 'buyer' ? details(row.seller_display_name) : null) ??
    details(meetingOffer?.title) ??
    (section === 'meetups' ? 'Meetup' : 'Offer');

  return {
    id, title,
    detail: isLead ? details(row.area_label) :
      section === 'store' ? details(row.category_label) :
      section === 'requests' ? details(row.kind) : null,
    description: details(row.description) ?? (section === 'offers' ? details(revision?.message) : null),
    status: details(row.status) ?? (isLead && row.discovery_open === true ? 'active' : null),
    date: section === 'meetups'
      ? details(schedule?.schedule_instant)
      : details(row.published_at) ?? details(row.created_at),
    price: section === 'offers' ? money(revision?.price_minor, revision?.currency_code) :
      section === 'meetups' ? money(meetingOffer?.price_minor, meetingOffer?.currency_code) :
      section === 'store' ? details(row.price_label) : budgetLabel,
    revision: (section === 'requests' || section === 'offers' || section === 'store') &&
      typeof row.revision === 'number' ? row.revision : null,
    photos: Array.isArray(rawPhotos) ? [...new Set(rawPhotos.map(uuidHint).filter((id): id is string => Boolean(id)))].slice(0, 8) : [],
    conversation: section === 'offers' ? uuidHint(row.conversation_id) : null,
    termsRevision: section === 'offers' ? uuidHint(revision?.id) : null,
    ...(section === 'store' && typeof row.moderation_status === 'string' ? { moderation: row.moderation_status } : {}),
    ...(section === 'recommended' && Array.isArray(row.match_reasons)
      ? { matchReasons: row.match_reasons.flatMap(reason => typeof reason === 'string' ? [reason.slice(0, 140)] : []).slice(0, 4) } : {}),
    meeting: section === 'offers' && revision ? {
      time: details(revision.schedule_utc_instant),
      place: details(revision.place_label) ?? details(revision.place_address),
      ...(role === 'buyer' && revision.proposed_by_user_id === userId ? { needsSellerConfirmation: true } : {}),
    } : null,
  };
}

export async function dashboardPage(
  config: SiteConfig,
  token: string,
  query: NonNullable<ReturnType<typeof dashboardQuery>>,
) {
  const access = await dashboardAccess(config, token);
  if (!access.ok) return access;
  const role = query.role ?? access.roles[0];
  if (!access.roles.includes(role)) return { ok: false as const, status: 403 };
  const sections: readonly DashboardSection[] = dashboardSections[role];
  const section = query.section ?? sections[0];
  if (!sections.includes(section)) return { ok: false as const, status: 400 };
  if (section === 'chats' || section === 'rewards' || section === 'notifications') {
    return { ok: true as const, role, roles: access.roles, section, entries: [], nextCursor: null };
  }
  if (query.focus) {
    const id = query.focus;
    const result = await (section === 'offers' ? callRpc(config, token, 'marketplace_offer', { p_offer: id }) :
      section === 'meetups' ? callRpc(config, token, 'meeting_detail', { p_meeting: id }) :
      callRpc(config, token, 'marketplace_request', { p_request: id }));
    if (!result.ok) return { ok: false as const, status: result.status === 401 ? 401 : result.status === 403 ? 403 : 404 };
    const row = record(result.data);
    if (!row || (section === 'leads' && row.buyer_user_id)) return { ok: false as const, status: 404 };
    const entry = dashboardEntry(row, section, role, access.userId);
    return entry?.id === id ? { ok: true as const, role, roles: access.roles, section, entries: [entry], nextCursor: null } :
      { ok: false as const, status: 404 };
  }
  const pagination = { p_limit: 25, p_cursor: query.cursor };
  if (query.request) {
    const request = await callRpc(config, token, 'marketplace_request', { p_request: query.request });
    if (!request.ok || record(request.data)?.buyer_user_id !== access.userId) {
      return { ok: false as const, status: !request.ok && request.status === 401 ? 401 : 404 };
    }
  }
  const result = section === 'recommended'
    ? await callRpc(config, token, functions.recommended, { p_limit: 12 })
    : query.request
    ? await callRpc(config, token, 'marketplace_request_offers', { ...pagination, p_request: query.request })
    : await callRpc(config, token, functions[section], section === 'meetups' ? { ...pagination, p_status: null } : pagination);
  if (section === 'recommended' && !result.ok && result.message.includes('recommendations_require_paid_plan')) {
    return { ok: true as const, role, roles: access.roles, section, entries: [], nextCursor: null, recommendationState: 'locked' as const };
  }
  const data = result.ok ? record(result.data) : null;
  if (!Array.isArray(data?.items)) {
    return { ok: false as const, status: !result.ok && result.status === 401 ? 401 : 503 };
  }
  const entries = data.items.flatMap(value => {
    const row = record(value);
    const entry = row ? dashboardEntry(row, section, role, access.userId) : null;
    return entry ? [entry] : [];
  });
  return { ok: true as const, role, roles: access.roles, section, entries, nextCursor: details(data.next_cursor),
    ...(section === 'recommended' ? {
      recommendationState: data.unavailable_reason === 'no_matching_basis' ? 'no_basis' as const : 'available' as const,
    } : {}) };
}

export async function closeDashboardRequest(config: SiteConfig, token: string, payload: unknown) {
  const body = record(payload);
  const id = uuidHint(body?.id);
  const key = uuidHint(body?.key);
  const revision = body?.revision;
  if (!id || !key || typeof revision !== 'number' || !Number.isSafeInteger(revision) || revision < 1) {
    return { ok: false as const, status: 400 };
  }
  const access = await dashboardAccess(config, token);
  if (!access.ok) return access;
  if (!access.roles.includes('buyer')) return { ok: false as const, status: 403 };
  const result = await callRpc(config, token, 'marketplace_command', {
    p_operation: 'request.close',
    p_key: key,
    p_input: { request_id: id, expected_revision: revision },
  });
  if (result.ok) {
    const updated = record(result.data);
    return updated?.id === id && updated.status === 'closed'
      ? { ok: true as const }
      : { ok: false as const, status: 503 };
  }
  return { ok: false as const, status: [400, 401, 403, 404, 409].includes(result.status) ? result.status : 503 };
}
