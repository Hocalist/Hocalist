import {
  type Backend, BillingError, id, json, object, type ObjectMap, uuid,
} from '../_shared/stripe-test-billing.ts';

export const creditActions = new Set(['credit_begin', 'credit_status', 'credit_cancel']);

export async function nativeCredit(
  api: Backend, user: string, access: ObjectMap, body: ObjectMap, publishableKey: string,
): Promise<Response> {
  if (body.action === 'credit_status' || body.action === 'credit_cancel') {
    const intentId = body.intent_id;
    if (Object.keys(body).length !== 2 || typeof intentId !== 'string' || !/^pi_[A-Za-z0-9]+$/.test(intentId)) {
      throw new BillingError('invalid_request', 400);
    }
    const stored = await api.rpc('stripe_live_native_credit_status', {p_user: user, p_intent: intentId});
    if (stored == null) throw new BillingError('invalid_reference', 404);
    const checkout = object(stored);
    if (body.action === 'credit_status' || checkout.credited || checkout.state !== 'open') {
      return json({test_mode: false, intent_id: intentId, credited: checkout.credited === true, state: checkout.state});
    }
    const path = `payment_intents/${intentId}`;
    let intent = await api.stripe(path);
    verifyNativeIntent(intent, access.customer_id, checkout, intentId);
    if (['requires_payment_method', 'requires_confirmation', 'requires_action'].includes(String(intent.status))) {
      try {
        intent = await api.stripe(`${path}/cancel`, {cancellation_reason: 'requested_by_customer'},
          `hocalist-native-credit-cancel-${intentId}`);
      } catch (_) {
        // A concurrent confirmation may have made cancellation impossible.
        intent = await api.stripe(path);
      }
      verifyNativeIntent(intent, access.customer_id, checkout, intentId);
    }
    if (intent.status === 'canceled') {
      await api.rpc('stripe_live_close_native_credit', {p_user: user, p_intent: intentId});
      return json({test_mode: false, intent_id: intentId, credited: false, state: 'expired'});
    }
    return json({test_mode: false, intent_id: intentId, credited: false, state: 'open'});
  }

  const amount = body.amount_minor;
  if (Object.keys(body).length !== 3 || typeof amount !== 'number' || !Number.isSafeInteger(amount) || amount < 1) {
    throw new BillingError('invalid_request', 400);
  }
  const checkout = object(await api.rpc('stripe_live_begin_checkout', {
    p_user: user, p_key: uuid(body.request_key), p_kind: 'credit_deposit', p_plan: null,
    p_amount: amount, p_option: null, p_channel: 'native',
  }));
  const checkoutId = uuid(checkout.checkout_id);
  const membership = uuid(checkout.membership_id);
  if (checkout.amount_minor !== amount || access.membership_id !== membership) throw Error('review_required');
  let customer = checkout.customer_id;
  if (customer == null) {
    const created = await api.stripe('customers', {
      'metadata[app]': 'hocalist', 'metadata[billing_mode]': 'live', 'metadata[membership_id]': membership,
    }, `hocalist-live-customer-${membership}`);
    if (created.livemode !== true) throw Error('review_required');
    customer = created.id;
  }
  if (typeof customer !== 'string' || !/^cus_[A-Za-z0-9]+$/.test(customer)) throw Error('review_required');

  const previous = checkout.native_payment_intent_id;
  if (previous != null && (typeof previous !== 'string' || !/^pi_[A-Za-z0-9]+$/.test(previous))) throw Error('review_required');
  const intent = typeof previous === 'string' ? await api.stripe(`payment_intents/${previous}`) : await api.stripe('payment_intents', {
    amount: String(amount), currency: 'usd', customer, 'payment_method_types[0]': 'card',
    'metadata[app]': 'hocalist', 'metadata[billing_mode]': 'live',
    'metadata[kind]': 'native_credit_deposit', 'metadata[checkout_id]': checkoutId,
    'metadata[membership_id]': membership,
  }, `hocalist-live-native-credit-${checkoutId}`);
  const intentId = verifyNativeIntent(intent, customer, checkout, previous);
  await api.rpc('stripe_live_bind_native_credit', {
    p_user: user, p_checkout: checkoutId, p_customer: customer, p_intent: intentId,
  });
  if (intent.status === 'succeeded' || intent.status === 'processing') {
    return json({test_mode: false, intent_id: intentId, state: 'open'});
  }
  if (intent.status === 'canceled') {
    await api.rpc('stripe_live_close_native_credit', {p_user: user, p_intent: intentId});
    throw new BillingError('checkout_closed', 409);
  }
  if (typeof intent.client_secret !== 'string' || !intent.client_secret.startsWith(`${intentId}_secret_`)) {
    throw Error('review_required');
  }
  return json({
    test_mode: false, kind: 'payment', intent_id: intentId, client_secret: intent.client_secret,
    publishable_key: publishableKey, amount_minor: amount,
  });
}

function verifyNativeIntent(intent: ObjectMap, customer: unknown, checkout: ObjectMap, expected?: unknown): string {
  const intentId = intent.id;
  const metadata = object(intent.metadata);
  if (typeof intentId !== 'string' || !/^pi_[A-Za-z0-9]+$/.test(intentId) ||
      (expected != null && expected !== intentId) || intent.livemode !== true || id(intent.customer) !== customer ||
      intent.currency !== 'usd' || intent.amount !== checkout.amount_minor ||
      metadata.app !== 'hocalist' || metadata.billing_mode !== 'live' || metadata.kind !== 'native_credit_deposit' ||
      metadata.checkout_id !== checkout.checkout_id || metadata.membership_id !== checkout.membership_id) {
    throw new BillingError('billing_review_required', 409);
  }
  return intentId;
}
