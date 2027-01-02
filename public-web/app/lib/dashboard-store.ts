import { dashboardAccess, record } from './marketplace-dashboard';
import { callRpc, type SiteConfig } from './website-session';
import { uuidHint } from './website-rules';
import { listingNotice } from './listing-notice';

const fail = (status: number, message?: string) => ({ ok: false as const, status, message });
const bounded = (value: unknown, limit: number) =>
  typeof value === 'string' && value.trim().length <= limit ? value.trim() : null;
const version = (value: unknown): number | null =>
  typeof value === 'number' && Number.isSafeInteger(value) && value > 0 ? value : null;

export async function desktopStore(config: SiteConfig, token: string, value: unknown) {
  const data = record(value);
  if (!data) return fail(400);
  const access = await dashboardAccess(config, token);
  if (!access.ok) return access;
  if (!access.roles.includes('seller')) return fail(403);
  const id = uuidHint(data.id);
  const key = uuidHint(data.key);
  const revision = version(data.revision);
  const action = data.action;
  if (action === 'read') {
    if (!id) return fail(400);
    const result = await callRpc(config, token, 'marketplace_store_listing', { p_listing: id });
    if (!result.ok) return fail(result.status === 401 ? 401 : result.status === 403 ? 403 : result.code === 'P0002' ? 404 : 503);
    const row = record(result.data);
    if (row?.id !== id || row.seller_user_id !== access.userId) return fail(404);
    return { ok: true as const, listing: {
      id, revision: version(row.revision), title: row.title, description: row.description,
      kind: row.kind, category: row.category_id, answers: record(row.category_answers) ?? {},
      price: row.price_label, area: row.service_area, availability: row.availability,
      link: uuidHint(row.checkout_link_id),
      photos: Array.isArray(row.image_media_ids) ? row.image_media_ids.flatMap(value => uuidHint(value) ?? []) : [],
      status: row.status,
    } };
  }
  if (!key) return fail(400);
  let input: Record<string, unknown> = {};
  let operation: string;
  if (action === 'create' || action === 'update') {
    const title = bounded(data.title, 160);
    const description = bounded(data.description, 1000);
    const price = bounded(data.price, 80);
    const area = bounded(data.area, 200);
    const availability = bounded(data.availability, 200);
    const category = uuidHint(data.category);
    const kind = data.kind;
    const photos = Array.isArray(data.photos) && data.photos.length <= 8 ? data.photos.map(uuidHint) : null;
    const answers = record(data.answers);
    if (!title || !price || description === null || area === null || availability === null || !category ||
        (kind !== 'product' && kind !== 'service') || !photos || photos.some(photo => !photo) ||
        new Set(photos).size !== photos.length || !answers || Object.keys(answers).length > 40 ||
        Object.entries(answers).some(([group, options]) => !uuidHint(group) || !Array.isArray(options) ||
          options.length > 20 || options.some(option => !uuidHint(option)) || new Set(options).size !== options.length)) return fail(400);
    input = { kind, title, description, price_label: price, service_area: area, availability,
      category_id: category, category_answers: answers, image_media_ids: photos };
    if (data.link !== undefined) {
      if (data.link !== null && !uuidHint(data.link)) return fail(400);
      input.checkout_link_id = data.link;
    }
    if (action === 'create') input.publish_intent = 'draft';
    else {
      if (!id || !revision) return fail(400);
      // Use the stored kind so edits to service listings preserve service categories.
      const current = await callRpc(config, token, 'marketplace_store_listing', { p_listing: id });
      if (!current.ok) return fail(current.status === 401 ? 401 : current.status === 403 ? 403 : 503);
      const listing = record(current.data);
      if (listing?.seller_user_id !== access.userId || listing.id !== id) return fail(404);
      if (listing.kind !== kind) return fail(409, 'The listing type changed. Reopen the listing.');
      Object.assign(input, { listing_id: id, expected_revision: revision });
    }
    operation = `store.${action}`;
  } else {
    if (!id || !revision) return fail(400);
    input = { listing_id: id, expected_revision: revision };
    if (action === 'archive') operation = 'store.archive';
    else if (action === 'publish' || action === 'unpublish') {
      operation = 'store.publish'; input.publish = action === 'publish';
    } else if (action === 'restore') operation = 'restore';
    else return fail(400);
  }
  // Older clients still get manual review. A draft or removal never requests screening.
  const notice = record(data.ai_notice);
  if ((action === 'publish' || action === 'update') && notice?.shown === true &&
      notice.version === listingNotice.version) {
    input.ai_notice = listingNotice;
  }
  const saved = operation === 'restore'
    ? await callRpc(config, token, 'marketplace_restore_store_listing', { p_listing: id, p_revision: revision, p_key: key })
    : await callRpc(config, token, 'marketplace_command', { p_operation: operation, p_key: key, p_input: input });
  if (!saved.ok) {
    if (saved.message.includes('store_limit_exceeded')) return fail(409, 'You’ve reached your seller plan’s listing limit.');
    if (saved.message.includes('checkout')) return fail(409, 'Check that the payment link is still available and matches your listing price.');
    if (saved.code === 'P0001') return fail(409, 'The listing changed or this action is unavailable. Refresh your store and try again.');
    return fail([400, 401, 403].includes(saved.status) ? saved.status : 503);
  }
  const row = record(saved.data);
  return row?.seller_user_id === access.userId && uuidHint(row.id) && (!id || row.id === id)
    ? { ok: true as const, id: row.id, status: row.status } : fail(503);
}
