import { assertLiveAccount, type Backend, failure, id, json, object, type ObjectMap } from '../_shared/stripe-test-billing.ts';
import { snapshot } from '../hocalist-stripe-test-reconcile/handler.ts';

type Outcome = { state: 'verified' | 'ignored' | 'review' | 'retry'; checkout?: string; facts?: ObjectMap };

async function verifyCreditPayment(api: Backend, intentId: string, customer: string, checkout: ObjectMap, native: boolean): Promise<Outcome> {
  if (!/^pi_[A-Za-z0-9]+$/.test(intentId)) return {state: 'review'};
  const intent = await api.stripe(`payment_intents/${intentId}?expand[]=latest_charge`);
  const metadata = native ? object(intent.metadata) : null;
  if (intent.id !== intentId || intent.livemode !== true || id(intent.customer) !== customer || intent.currency !== 'usd' ||
      (metadata !== null && (metadata.app !== 'hocalist' || metadata.billing_mode !== 'live' ||
        metadata.kind !== 'native_credit_deposit' || metadata.checkout_id !== checkout.id ||
        metadata.membership_id !== checkout.membership_id || intent.amount !== checkout.amount_minor))) {
    return {state: 'review'};
  }
  if (native && intent.status === 'canceled') return {state: 'ignored'};
  if (native && intent.status !== 'succeeded') return {state: 'retry'};
  const charge = object(intent.latest_charge);
  if (intent.status !== 'succeeded' || intent.amount_received !== checkout.amount_minor ||
      !/^ch_[A-Za-z0-9]+$/.test(id(charge)) || charge.livemode !== true || id(charge.payment_intent) !== intentId ||
      charge.paid !== true || charge.refunded !== false || charge.disputed !== false || charge.amount_refunded !== 0) {
    return {state: 'review'};
  }
  return {state: 'verified', checkout: String(checkout.id), facts: {
    amount_minor: checkout.amount_minor, payment_intent_id: intentId, charge_id: charge.id,
  }};
}

async function verifyReceipt(api: Backend, receipt: ObjectMap, prices: {pro: string; elite: string}): Promise<Outcome> {
  const type = String(receipt.event_type);
  const customer = String(receipt.customer_id);
  if (!/^cus_[A-Za-z0-9]+$/.test(customer) || !Array.isArray(receipt.checkouts)) throw Error('review_required');
  const checkouts = receipt.checkouts.map(object);
  if (type === 'checkout.session.expired' || type === 'checkout.session.async_payment_failed') return {state: 'ignored'};
  if (type === 'charge.refunded' || type.startsWith('charge.dispute.')) return {state: 'review'};
  if (type === 'payment_intent.succeeded') {
    const intentId = String(receipt.object_id);
    const checkout = checkouts.find((row) => row.kind === 'credit_deposit' && row.native_payment_intent_id === intentId);
    if (!checkout) throw Error('not_ready');
    return verifyCreditPayment(api, intentId, customer, checkout, true);
  }
  const sessionCheckout = type.startsWith('checkout.session.')
    ? checkouts.find(checkout => checkout.session_id === receipt.object_id)
    : undefined;
  // Stripe can deliver the event before the request persists the session ID.
  // Leave it pending for another worker instead of acknowledging an unmatched result.
  if (type.startsWith('checkout.session.') && !sessionCheckout) throw Error('not_ready');

  if (sessionCheckout?.kind === 'credit_deposit') {
    const session = await api.stripe(`checkout/sessions/${encodeURIComponent(String(receipt.object_id))}`);
    const metadata = object(session.metadata);
    if (session.id !== receipt.object_id || session.livemode !== true || id(session.customer) !== customer ||
        session.mode !== 'payment' || session.currency !== 'usd' || session.amount_total !== sessionCheckout.amount_minor ||
        session.client_reference_id !== sessionCheckout.id || metadata.app !== 'hocalist' || metadata.billing_mode !== 'live' ||
        metadata.kind !== 'credit_deposit' || metadata.checkout_id !== sessionCheckout.id || metadata.membership_id !== sessionCheckout.membership_id) {
      return {state: 'review'};
    }
    if (session.status !== 'complete' || session.payment_status !== 'paid') throw Error('not_ready');
    return verifyCreditPayment(api, id(session.payment_intent), customer, sessionCheckout, false);
  }

  const subscriptions = checkouts.filter(checkout => checkout.kind === 'subscription' && checkout.price_id &&
    (checkout.session_id || checkout.native_subscription_id));
  if (subscriptions.length === 0) throw Error('not_ready');
  const verified = await snapshot(api, customer, {
    membership_id: subscriptions[0].membership_id,
    checkouts: subscriptions,
    plans: [{code: 'pro'}, {code: 'elite'}],
    subscription: receipt.subscription,
    price_options: [
      {code: 'pro', amount_minor: 1500, price_id: prices.pro, enabled: /^price_[A-Za-z0-9]+$/.test(prices.pro)},
      {code: 'elite', amount_minor: 3000, price_id: prices.elite, enabled: /^price_[A-Za-z0-9]+$/.test(prices.elite)},
    ],
  }, true);
  if (!verified) throw Error('not_ready');
  const subscriptionCheckout = subscriptions.find(checkout => checkout.id === verified.checkout_id);
  if (!subscriptionCheckout) return {state: 'review'};
  if (subscriptionCheckout.native_subscription_id) {
    if (subscriptionCheckout.native_subscription_id !== verified.subscription_id) return {state: 'review'};
    return {state: 'verified', checkout: String(verified.checkout_id), facts: verified};
  }
  const origin = await api.stripe(`checkout/sessions/${encodeURIComponent(String(subscriptionCheckout.session_id))}`);
  if (origin.id !== subscriptionCheckout.session_id || origin.livemode !== true || id(origin.customer) !== customer ||
      origin.mode !== 'subscription' || origin.client_reference_id !== subscriptionCheckout.id ||
      id(origin.subscription) !== verified.subscription_id) return {state: 'review'};
  if (origin.status !== 'complete') throw Error('not_ready');
  return {state: 'verified', checkout: String(verified.checkout_id), facts: verified};
}

export function createLiveReconcileHandler(connect: () => Backend, prices = {pro: '', elite: ''}) {
  return async (request: Request): Promise<Response> => {
    if (request.method !== 'POST') return json({error: 'method_not_allowed'}, 405);
    const token = request.headers.get('Authorization')?.match(/^Bearer ([a-f0-9]{64})$/)?.[1];
    if (!token) return json({error: 'authentication_required'}, 401);
    try {
      const api = connect();
      const digest = new Uint8Array(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(token)));
      const hash = Array.from(digest, byte => byte.toString(16).padStart(2, '0')).join('');
      if (await api.rpc('stripe_live_verify_worker', {p_hash: hash}) !== true) {
        return json({error: 'authentication_required'}, 401);
      }
      await assertLiveAccount(api);
      const item = await api.rpc('stripe_live_claim_receipt');
      if (!item) return json({status: 'idle'});
      const receipt = object(item);
      let verified: Outcome;
      try {
        verified = await verifyReceipt(api, receipt, prices);
      } catch (error) {
        verified = {state: error instanceof Error && error.message === 'review_required' ? 'review' : 'retry'};
      }
      await api.rpc('stripe_live_finish_receipt', {
        p_event: receipt.event_id, p_lease: receipt.lease, p_state: verified.state,
        p_checkout: verified.checkout ?? null, p_snapshot: verified.facts ?? null,
      });
      return json({status: verified.state});
    } catch (error) {
      return failure(error);
    }
  };
}
