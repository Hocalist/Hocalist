type Data = Record<string, unknown>;
type StripeRead = (path: string) => Promise<unknown>;
type Rpc = (name: string, params: Data) => Promise<unknown>;

export function object(value: unknown): Data {
  return value && typeof value === 'object' && !Array.isArray(value) ? value as Data : {};
}

export function providerId(value: unknown, format: RegExp): string | null {
  const candidate = typeof value === 'string' ? value : object(value).id;
  return typeof candidate === 'string' && format.test(candidate) ? candidate : null;
}

export const chargeId = /^ch_[A-Za-z0-9]+$/;
export const intentId = /^pi_[A-Za-z0-9]+$/;
export const uuid = /^[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}$/;
export const positiveMinor = (value: unknown): value is number =>
  typeof value === 'number' && Number.isSafeInteger(value) && value > 0;

function balanceLine(value: unknown, source: string, gross: number, refund: number) {
  const balance = object(value);
  const fee = balance.fee;
  const amount = balance.amount;
  const category = refund > 0 ? 'refund' : 'charge';
  if (!providerId(balance, /^txn_[A-Za-z0-9]+$/) || providerId(balance.source, /^(ch|re)_[A-Za-z0-9]+$/) !== source ||
      balance.currency !== 'usd' || !positiveMinor(balance.created) || typeof fee !== 'number' || !Number.isSafeInteger(fee) ||
      balance.reporting_category !== category || amount !== gross || balance.net !== gross - fee) {
    throw Error('balance_pending');
  }
  return { id: balance.id, created: balance.created, fee, refund };
}

export function createChargeCosts(account: string, stripe: StripeRead, rpc: Rpc) {
  async function sync(charge: string, expectedIntent?: string) {
    const observedAt = new Date().toISOString();
    const source = object(await stripe(`charges/${charge}?expand[]=balance_transaction`));
    const intent = providerId(source.payment_intent, intentId);
    if (source.id !== charge || source.livemode !== true) return 'excluded';
    if (expectedIntent && expectedIntent !== intent) throw Error('charge_mismatch');
    if (!intent || source.status !== 'succeeded' || source.paid !== true || source.captured !== true) return 'ignored';
    const metadata = object(source.metadata);
    const hint = metadata.app === 'hocalist' && metadata.billing_mode === 'live'
      ? providerId(metadata.checkout_id, uuid) : null;
    const params = { p_account: account, p_charge: charge, p_intent: intent, p_hint: hint, p_observed_at: observedAt };
    const state = await rpc('admin_finance_charge_costs', { ...params, p_items: null });
    if (state === 'excluded' || state === 'ignored') return state;
    if (state !== 'eligible' || source.currency !== 'usd' || !positiveMinor(source.amount_captured)) throw Error('charge_pending');

    const items = [balanceLine(source.balance_transaction, charge, source.amount_captured, 0)];
    const refunds = object(await stripe(`refunds?charge=${charge}&limit=100&expand[]=data.balance_transaction`));
    if (refunds.has_more !== false || !Array.isArray(refunds.data)) throw Error('refunds_pending');
    const ids = new Set<string>();
    let refunded = 0;
    for (const row of refunds.data) {
      const refund = object(row);
      const id = providerId(refund, /^re_[A-Za-z0-9]+$/);
      if (!id || ids.has(id) || providerId(refund.charge, chargeId) !== charge || refund.currency !== 'usd') throw Error('refund_mismatch');
      ids.add(id);
      if (refund.status !== 'succeeded') continue;
      if (!positiveMinor(refund.amount)) throw Error('refund_mismatch');
      refunded += refund.amount;
      items.push(balanceLine(refund.balance_transaction, id, -refund.amount, refund.amount));
    }
    if (refunded !== source.amount_refunded || refunded > source.amount_captured) throw Error('refunds_pending');
    const recorded = await rpc('admin_finance_charge_costs', { ...params, p_items: items });
    if (recorded !== 'recorded' && recorded !== 'excluded') throw Error('recheck_storage');
    return recorded;
  }

  async function linkInvoice(invoice: string, sources: { intent: string; charge: string }[]) {
    await rpc('admin_finance_link_charge_sources', {
      p_account: account, p_invoice: invoice, p_sources: sources,
    });
    for (const source of sources) await sync(source.charge, source.intent);
  }
  return { sync, linkInvoice };
}
