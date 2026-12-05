import { dashboardAccess, record, type DashboardRole } from './marketplace-dashboard';
import { uuidHint } from './website-rules';
import { callRpc, type SiteConfig } from './website-session';

export type RequestKind = 'product' | 'service';
type Choice = { id: string; label: string };
export type RequestCategory = Choice & {
  parentId: string | null;
  scope: RequestKind | 'both';
  questions: Array<Choice & { required: boolean; multiple: boolean; options: Choice[] }>;
};

function choice(value: unknown): Choice | null {
  const row = record(value);
  const id = uuidHint(row?.id);
  return id && row?.status === 'active' && typeof row.label === 'string' && row.label
    ? { id, label: row.label } : null;
}

export async function requestCatalogue(config: SiteConfig, token: string, role: DashboardRole = 'buyer') {
  const access = await dashboardAccess(config, token);
  if (!access.ok) return access;
  if (!access.roles.includes(role)) return { ok: false as const, status: 403 };
  const result = await callRpc(config, token, 'marketplace_catalogue', {
    p_scope: null, p_include_retired: false,
  });
  const data = result.ok ? record(result.data) : null;
  if (!Array.isArray(data?.categories)) {
    return { ok: false as const, status: !result.ok && result.status === 401 ? 401 : 503 };
  }
  const categories = data.categories.flatMap((value: unknown): RequestCategory[] => {
    const row = record(value);
    const item = choice(row);
    const scope = row?.scope;
    if (!item || (scope !== 'product' && scope !== 'service' && scope !== 'both')) return [];
    const groups = Array.isArray(row?.groups) ? row.groups : [];
    const questions = groups.flatMap((group: unknown) => {
      const source = record(group);
      const question = choice(source);
      if (!question || !Array.isArray(source?.options)) return [];
      const options = source.options.map(choice).filter((entry): entry is Choice => entry !== null);
      return [{ ...question, required: source.is_required === true, multiple: source.selection_mode === 'multiple', options }];
    });
    return [{ ...item, parentId: uuidHint(row?.parent_id), scope, questions }];
  });
  return { ok: true as const, categories };
}

function text(value: unknown, limit: number) {
  return typeof value === 'string' && value.trim().length <= limit ? value.trim() : null;
}

function budget(value: unknown) {
  if (value === '') return null;
  if (typeof value !== 'string' || !/^\d{1,8}(?:\.\d{1,2})?$/.test(value)) return undefined;
  const [whole, decimal = ''] = value.split('.');
  return Number(whole) * 100 + Number(decimal.padEnd(2, '0'));
}

export function parseRequestDraft(payload: unknown) {
  const row = record(payload);
  const key = uuidHint(row?.key);
  const title = text(row?.title, 160);
  const description = text(row?.description, 500);
  const city = text(row?.city, 150);
  const region = text(row?.region, 150);
  const postcode = text(row?.postcode, 40);
  const timezone = text(row?.timezone, 100);
  const kind = row?.kind;
  const requestId = uuidHint(row?.id);
  const revision = row?.revision;
  if (row?.id !== undefined && (!requestId || typeof revision !== 'number' ||
      !Number.isSafeInteger(revision) || revision < 1)) return null;
  const category = uuidHint(row?.category);
  const quantity = typeof row?.quantity === 'string' && /^[1-9]\d?$/.test(row.quantity)
    ? Number(row.quantity)
    : Number.NaN;
  const minimum = budget(row?.minimum);
  const maximum = budget(row?.maximum);
  const condition = kind === 'product' ? row?.condition : null;
  const serviceType = kind === 'service' ? row?.serviceType : null;
  if (!key || !title || description === null || (!requestId && (!city || !region || postcode === null || !timezone)) ||
      (kind !== 'product' && kind !== 'service') || !category ||
      minimum === undefined || maximum === undefined ||
      (minimum !== null && maximum !== null && minimum > maximum) ||
      !Number.isInteger(quantity) || quantity < 1 || quantity > 99 ||
      (kind === 'product' && condition !== 'new_item' && condition !== 'used') ||
      (kind === 'service' && (quantity !== 1 || (serviceType !== 'one_time' && serviceType !== 'ongoing')))) return null;

  const answers = record(row?.answers);
  if (!answers || Object.keys(answers).length > 40) return null;
  for (const [groupId, options] of Object.entries(answers)) {
    if (!uuidHint(groupId) || !Array.isArray(options) || options.length > 20 ||
        options.some(option => !uuidHint(option)) || new Set(options).size !== options.length) return null;
  }
  return { key, input: {
    kind, title, description, condition, service_type: serviceType, quantity,
    budget_minimum_minor: minimum, budget_maximum_minor: maximum,
    currency_code: 'USD', accepts_higher_offers: row?.acceptsHigher === true,
    category_id: category, category_answers: answers, use_home_address: false,
    city, region, postal_code: postcode || null, country_code: 'US', location_timezone: timezone,
  } };
}

type Rpc = Awaited<ReturnType<typeof callRpc>>;

function requestError(result: Extract<Rpc, { ok: false }>) {
  return { ok: false as const, status: result.code === 'P0001' ? 409 : result.code === 'P0002' ? 404 :
    [400, 401, 403, 404].includes(result.status) ? result.status : 503 };
}

export async function loadDashboardRequest(config: SiteConfig, token: string, id: string) {
  const access = await dashboardAccess(config, token);
  if (!access.ok) return access;
  if (!access.roles.includes('buyer')) return { ok: false as const, status: 403 };
  const result = await callRpc(config, token, 'marketplace_request', { p_request: id });
  if (!result.ok) return requestError(result);
  const row = record(result.data);
  if (row?.id !== id || row.buyer_user_id !== access.userId) return { ok: false as const, status: 404 };
  if (!['active', 'draft'].includes(String(row.status))) return { ok: false as const, status: 409 };
  const place = record(row.location);
  const budget = record(row.budget);
  const amount = (value: unknown) => typeof value === 'number' && Number.isSafeInteger(value) ? (value / 100).toFixed(2) : '';
  return { ok: true as const, draft: {
    id, revision: row.revision, title: row.title, description: row.description, kind: row.kind,
    category: row.category_id, answers: record(row.category_answers) ?? {}, condition: row.condition,
    serviceType: row.service_type, quantity: row.quantity, minimum: amount(budget?.minimum_minor),
    maximum: amount(budget?.maximum_minor), acceptsHigher: row.accepts_higher_offers === true,
    area: [place?.city, place?.region].filter(Boolean).join(', '),
  } };
}

export async function saveDashboardRequest(config: SiteConfig, token: string, payload: unknown) {
  const draft = parseRequestDraft(payload);
  if (!draft) return { ok: false as const, status: 400 };
  const access = await dashboardAccess(config, token);
  if (!access.ok) return access;
  if (!access.roles.includes('buyer')) return { ok: false as const, status: 403 };
  const body = record(payload)!;
  const requestId = uuidHint(body.id);
  let input: Record<string, unknown> = draft.input;
  if (requestId) {
    const current = await callRpc(config, token, 'marketplace_request', { p_request: requestId });
    if (!current.ok) return requestError(current);
    const row = record(current.data);
    if (row?.id !== requestId || row.buyer_user_id !== access.userId) return { ok: false as const, status: 404 };
    const location = record(row.location);
    const budget = record(row.budget);
    if (!location || typeof location.use_home_address !== 'boolean' || typeof budget?.currency !== 'string') {
      return { ok: false as const, status: 503 };
    }
    input = { ...input, request_id: requestId, expected_revision: body.revision, currency_code: budget.currency,
      image_media_ids: Array.isArray(row.image_media_ids) ? row.image_media_ids : [],
      use_home_address: location.use_home_address, prefer_meet_here: location.prefer_meet_here === true,
      address_line1: location.address_line1 ?? null, address_line2: location.address_line2 ?? null,
      city: location.city ?? null, region: location.region ?? null, postal_code: location.postal_code ?? null,
      country_code: location.country_code ?? null, location_timezone: location.timezone_id ?? null,
      ...(typeof location.latitude === 'number' && typeof location.longitude === 'number'
        ? { latitude: location.latitude, longitude: location.longitude } : {}),
    };
  }
  const result = await callRpc(config, token, 'marketplace_command', {
    p_operation: requestId ? 'request.update' : 'request.create', p_key: draft.key, p_input: input,
  });
  if (!result.ok) return requestError(result);
  const saved = record(result.data);
  const id = uuidHint(saved?.id);
  return id && (!requestId || id === requestId) && saved?.buyer_user_id === access.userId
    ? { ok: true as const, id } : { ok: false as const, status: 503 };
}
