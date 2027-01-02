import { dashboardAccess, record } from './marketplace-dashboard';
import { fixedAmount, provider } from './payment-links';
import { callRpc, type SiteConfig } from './website-session';
import { uuidHint } from './website-rules';
import { createHash } from 'node:crypto';

const fail = (status: number, message?: string) => ({ ok: false as const, status, message });
const success = <T>(data: T) => ({ ok: true as const, data });
const fingerprint = (value: unknown) => typeof value === 'string' && /^[a-f0-9]{64}$/.test(value);

export async function desktopCommerce(config: SiteConfig, token: string, body: unknown) {
  const args = record(body);
  if (!args || (args.role !== 'seller' && args.role !== 'buyer')) return fail(400);
  const access = await dashboardAccess(config, token);
  if (!access.ok) return access;
  const role = args.role;
  if (!access.roles.includes(role)) return fail(403);
  const id = uuidHint(args.id);
  const action = args.action;
  const rpc = (name: string, params: Record<string, unknown>) => callRpc(config, token, name, params);
  const unavailable = () => fail(409, 'This link or deal changed. Refresh and review it again.');
  if (action === 'links' || action === 'save' || action === 'remove') {
    if (role !== 'seller') return fail(403);
    const params: Record<string, unknown> = { p_action: action };
    if (action === 'remove') {
      if (!id) return fail(400);
      params.p_link = id;
    }
    if (action === 'save') {
      const label = typeof args.label === 'string' ? args.label.trim() : '';
      const price = typeof args.price === 'string' ? args.price.trim() : '';
      if (!label || label.length > 80 || !provider(args.url) || (price && !fixedAmount(price)) ||
        typeof args.price !== 'string') return fail(400, 'Enter a link name, supported checkout link and valid amount.');
      Object.assign(params, { p_label: label, p_url: args.url, p_amount: fixedAmount(price) });
    }
    const result = await rpc('invoice_preview', params);
    if (!result.ok) return unavailable();
    const data = record(result.data);
    if (!data || !Array.isArray(data.links)) return fail(503);
    if (data.eligible !== true && action !== 'links') return fail(403, 'Payment links require Pro or Elite.');
    return success({ eligible: data.eligible === true, links: data.links.filter(row => uuidHint(row?.id) && provider(row?.url)),
      scope: createHash('sha256').update(access.userId).digest('hex') });
  }
  if (!id) return fail(400);
  if (action === 'storePreview' || action === 'storeCheckout' || action === 'storeReport') {
    if (role !== 'buyer') return fail(403);
    if (action === 'storePreview') {
      const result = await rpc('marketplace_public_store_listings', { p_seller_profile: id, p_limit: 50 });
      const rows = result.ok ? record(result.data)?.items : null;
      if (!Array.isArray(rows)) return unavailable();
      return success(rows.flatMap(row => uuidHint(row?.id) && fingerprint(row?.checkout?.token)
        ? [{ id: row.id, checkout: row.checkout }] : []));
    }
    if (!fingerprint(args.token)) return fail(400);
    const result = await rpc('store_buyer_action', { p_listing: id, p_token: args.token,
      p_action: action === 'storeReport' ? 'report_link' : 'checkout' });
    if (!result.ok) return unavailable();
    if (action === 'storeReport') return success({ reported: true });
    const row = record(result.data);
    return row && row.token === args.token && provider(row.url)?.name === row.provider
      ? success({ url: row.url }) : unavailable();
  }
  const allowed = role === 'buyer' ? ['read', 'request', 'accept', 'checkout', 'report_link', 'confirm_payment']
    : ['read', 'send', 'confirm_payment'];
  if (typeof action !== 'string' || !allowed.includes(action)) return fail(403);
  const offer = await rpc('marketplace_offer', { p_offer: id });
  if (!offer.ok || record(offer.data)?.[role + '_user_id'] !== access.userId) return fail(403);
  const read = await rpc('invoice_preview', { p_action: 'read', p_offer: id });
  const invoice = read.ok ? record(read.data) : null;
  if (!invoice || invoice.offer !== id) return unavailable();
  const { url: ignored, ...display } = invoice;
  if (action === 'read') return success(display);
  if (!uuidHint(args.terms) || args.terms !== invoice.terms || args.amount !== invoice.amount) return unavailable();
  const params: Record<string, unknown> = { p_action: action, p_offer: id, p_terms: args.terms };
  if (action === 'send') {
    if (!uuidHint(args.link) || invoice.can_send !== true) return unavailable();
    params.p_link = args.link;
  }
  if (action === 'report_link' || action === 'checkout') {
    if (!fingerprint(args.fingerprint) || args.fingerprint !== invoice.link_fingerprint) return unavailable();
    if (action === 'report_link') params.p_approval = args.fingerprint;
  }
  if (action === 'checkout') {
    if (!uuidHint(args.schedule) || args.schedule !== invoice.schedule || invoice.status !== 'accepted') return unavailable();
    if (invoice.early && args.approval !== 'I APPROVE') return fail(409, 'Type I APPROVE to continue before the meetup day.');
    params.p_schedule = args.schedule;
    if (args.approval === 'I APPROVE') params.p_approval = args.approval;
  }
  const result = await rpc('invoice_preview', params);
  if (!result.ok) return unavailable();
  if (action === 'report_link') return success({ reported: true });
  const updated = record(result.data);
  if (!updated || updated.terms !== args.terms || updated.amount !== args.amount) return unavailable();
  if (action === 'checkout') {
    if (updated.link_fingerprint !== args.fingerprint || updated.schedule !== args.schedule ||
        provider(updated.url)?.name !== updated.provider) return unavailable();
    const opened = await rpc('invoice_preview', { ...params, p_action: 'checkout_opened' });
    if (!opened.ok || record(opened.data)?.checkout_opened !== true) return unavailable();
    return success({ url: updated.url });
  }
  const { url: unused, ...safe } = updated;
  return success(safe);
}
