import { chargeId, createChargeCosts } from './charge-costs.ts';

type RecordData = Record<string, unknown>;
type Dependencies = {
  account: string;
  verify: (request: Request) => Promise<unknown>;
  stripe: (path: string) => Promise<unknown>;
  record: (params: RecordData) => Promise<unknown>;
  costs?: ReturnType<typeof createChargeCosts>;
};

function object(value: unknown): RecordData {
  return value && typeof value === 'object' && !Array.isArray(value) ? value as RecordData : {};
}
function id(value: unknown, format: RegExp): string | null {
  const candidate = typeof value === 'string' ? value : object(value).id;
  return typeof candidate === 'string' && format.test(candidate) ? candidate : null;
}
function minor(value: unknown): value is number {
  return typeof value === 'number' && Number.isSafeInteger(value) && value >= 0;
}
const uuid = /^[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}$/;
const customerId = /^cus_[A-Za-z0-9]+$/;
const intentId = /^pi_[A-Za-z0-9]+$/;
const subscriptionReasons = new Set(['subscription_create', 'subscription_cycle', 'subscription_update']);
const chargeEvents = new Set(['charge.succeeded', 'charge.updated', 'charge.captured', 'charge.refunded']);
const refundEvents = new Set(['refund.created', 'refund.updated', 'refund.failed']);

function reply(status: number, state: string) {
  return new Response(JSON.stringify({ state }), {
    status, headers: { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' },
  });
}

// Reconcile only actual Stripe funds allocated to the invoice. Partial results,
// customer balance, out-of-band payments and ambiguous tax go to review.
async function verifyPayments(stripe: Dependencies['stripe'], invoiceId: string, customer: string, amount: number) {
  const query = new URLSearchParams({
    invoice: invoiceId, status: 'paid', limit: '100', 'expand[]': 'data.payment.payment_intent',
  });
  const result = object(await stripe(`invoice_payments?${query}`));
  if (result.has_more !== false || !Array.isArray(result.data)) return false;
  const seen = new Set<string>();
  const sources = new Map<string, { intent: string; charge: string }>();
  let allocated = 0;
  for (const item of result.data) {
    const row = object(item);
    const allocation = id(row, /^inpay_[A-Za-z0-9]+$/);
    const payment = object(row.payment);
    const intent = object(payment.payment_intent);
    if (!allocation || seen.has(allocation) || row.livemode !== true || row.currency !== 'usd' ||
        row.status !== 'paid' || id(row.invoice, /^in_[A-Za-z0-9]+$/) !== invoiceId ||
        !minor(row.amount_paid) || row.amount_paid === 0 || payment.type !== 'payment_intent' ||
        !id(intent, intentId) || intent.livemode !== true || intent.currency !== 'usd' ||
        intent.status !== 'succeeded' || id(intent.customer, customerId) !== customer ||
        !minor(intent.amount_received) || intent.amount_received < row.amount_paid) return false;
    seen.add(allocation);
    const charge = id(intent.latest_charge, chargeId);
    const paymentIntent = id(intent, intentId);
    if (charge && paymentIntent && intent.amount_received === row.amount_paid) sources.set(paymentIntent, { intent: paymentIntent, charge });
    allocated += row.amount_paid;
    if (!Number.isSafeInteger(allocated) || allocated > amount) return false;
  }
  return allocated === amount ? { sources: [...sources.values()], completelyLinked: sources.size === seen.size } : false;
}

export function createFinanceReconciler(deps: Dependencies) {
  return async (request: Request): Promise<Response> => {
    if (request.method !== 'POST') return reply(405, 'method_not_allowed');
    let event: RecordData;
    try {
      event = object(await deps.verify(request));
    } catch {
      return reply(400, 'invalid_signature');
    }
    if (event.livemode !== true || (event.account != null && event.account !== deps.account)) {
      return reply(200, 'excluded_account_or_mode');
    }
    const invoiceEvent = object(object(event.data).object);
    if (deps.costs && (chargeEvents.has(String(event.type)) || refundEvents.has(String(event.type)))) {
      const charge = id(chargeEvents.has(String(event.type)) ? invoiceEvent : invoiceEvent.charge, chargeId);
      if (!charge || !id(event, /^evt_[A-Za-z0-9]+$/) || invoiceEvent.livemode === false) return reply(400, 'invalid_charge_event');
      try { return reply(200, await deps.costs.sync(charge)); }
      catch { return reply(503, 'costs_pending'); }
    }
    if (event.type !== 'invoice.paid') return reply(200, 'ignored');
    const invoiceId = id(invoiceEvent, /^in_[A-Za-z0-9]+$/);
    if (!id(event, /^evt_[A-Za-z0-9]+$/) || !invoiceId || invoiceEvent.livemode !== true) {
      return reply(400, 'invalid_invoice_event');
    }
    try {
      const invoice = object(await deps.stripe(`invoices/${invoiceId}`));
      const subscription = id(object(object(invoice.parent).subscription_details).subscription, /^sub_[A-Za-z0-9]+$/);
      const customer = id(invoice.customer, customerId);
      if (invoice.id !== invoiceId || invoice.livemode !== true) return reply(503, 'recheck_invoice');
      if (!subscription || !subscriptionReasons.has(String(invoice.billing_reason))) return reply(200, 'ignored');
      const sub = object(await deps.stripe(`subscriptions/${subscription}`));
      if (!customer || sub.id !== subscription || sub.livemode !== true || id(sub.customer, customerId) !== customer) {
        return reply(503, 'recheck_subscription');
      }
      const metadata = object(sub.metadata);
      if (metadata.app !== 'hocalist' || metadata.billing_mode !== 'live') return reply(200, 'ignored');
      const checkoutId = id(metadata.checkout_id, uuid);
      const membership = id(metadata.membership_id, uuid);
      const paidAt = object(invoice.status_transitions).paid_at;
      if (!checkoutId || !membership || !minor(paidAt) || paidAt === 0 || invoice.status !== 'paid') {
        return reply(503, 'recheck_invoice');
      }
      const params = {
        p_account: deps.account, p_invoice: invoiceId, p_checkout: checkoutId,
        p_membership: membership, p_customer: customer, p_paid_at: paidAt, p_amount_minor: null,
      };
      const observation = await deps.record(params);
      if (observation === 'excluded' || (observation === 'reconciled' && !deps.costs)) return reply(200, observation);
      if (observation !== 'pending' && observation !== 'reconciled') return reply(503, 'recheck_checkout');

      const amount = invoice.amount_paid;
      if (invoice.currency !== 'usd' || !minor(amount) || invoice.total_excluding_tax !== amount ||
          invoice.amount_overpaid !== 0 || invoice.test_clock != null) {
        return reply(503, 'payment_requires_review');
      }
      const verification = amount > 0 ? await verifyPayments(deps.stripe, invoiceId, customer, amount) : null;
      if (verification === false) return reply(503, 'payment_requires_review');
      const result = await deps.record({ ...params, p_amount_minor: amount });
      if (result === 'reconciled' && verification && deps.costs) {
        if (!verification.completelyLinked) return reply(503, 'charge_links_pending');
        await deps.costs.linkInvoice(invoiceId, verification.sources);
      }
      return result === 'reconciled' || result === 'excluded'
        ? reply(200, result)
        : reply(503, 'recheck_storage');
    } catch {
      return reply(503, 'retry');
    }
  };
}
