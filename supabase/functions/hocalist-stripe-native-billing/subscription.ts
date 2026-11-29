import { type Backend, BillingError, id, json, object, type ObjectMap, rows, uuid } from '../_shared/stripe-test-billing.ts';

type Prices = { pro: string; elite: string };
export const startingActions = new Set(['start_subscription', 'finish_subscription', 'complete_payment', 'discard_subscription_setup']);

export async function nativeSubscription(
  api: Backend, user: string, access: ObjectMap, body: ObjectMap, publishableKey: string, prices: Prices,
): Promise<Response> {
  const membership = uuid(access.membership_id);
  const bindings = (checkoutId: string, customer: string, subscription: string | null) => api.rpc(
    'stripe_live_bind_native_subscription', {p_user: user, p_checkout: checkoutId, p_customer: customer, p_subscription: subscription},
  );
  if (body.action === 'discard_subscription_setup') {
    if (Object.keys(body).length !== 2) throw new BillingError('invalid_request', 400);
    await api.rpc('stripe_live_close_unsubmitted_subscription', {p_user: user, p_checkout: uuid(body.checkout_id)});
    return json({test_mode: false});
  }

  if (body.action === 'start_subscription') {
    const plan = body.plan;
    const choice = body.choice;
    if (Object.keys(body).length !== 4 || (plan !== 'pro' && plan !== 'elite') || (choice !== 'trial' && choice !== 'pay_now')) {
      throw new BillingError('invalid_request', 400);
    }
    const requestKey = uuid(body.request_key);
    const trialDays = choice === 'trial' ? 14 : 0;
    const priceId = stripeId(prices[plan], 'price_');
    const price = await api.stripe(`prices/${priceId}`);
    const term = object(price.recurring);
    if (price.id !== priceId || price.livemode !== true || price.active !== true || price.currency !== 'usd' ||
        term.interval !== 'month' || term.interval_count !== 1) throw Error('configuration_unavailable');

    const checkout = object(await api.rpc('stripe_live_begin_checkout', {
      p_user: user, p_key: requestKey, p_kind: 'subscription', p_plan: plan, p_amount: null, p_option: null, p_channel: 'native',
    }));
    const checkoutId = uuid(checkout.checkout_id);
    if (checkout.membership_id !== membership || price.unit_amount !== checkout.amount_minor ||
        (checkout.trial_days != null && checkout.trial_days !== trialDays)) {
      throw new BillingError('checkout_choice_conflict', 409);
    }
    let customer = checkout.customer_id;
    if (customer == null) {
      const created = await api.stripe('customers', {
        'metadata[app]': 'hocalist', 'metadata[billing_mode]': 'live', 'metadata[membership_id]': membership,
      }, `hocalist-live-customer-${membership}`);
      if (created.livemode !== true) throw Error('review_required');
      customer = created.id;
    }
    const customerId = stripeId(customer, 'cus_');
    await bindings(checkoutId, customerId, null);
    const history = await validHistory(api, customerId, membership);
    if (history.some((sub) => !['canceled', 'incomplete_expired'].includes(String(sub.status)))) {
      throw new BillingError('subscription_exists', 409);
    }
    if (choice === 'trial' && history.length > 0) throw new BillingError('trial_unavailable', 409);
    await api.rpc('stripe_live_prepare_subscription', {p_user: user, p_checkout: checkoutId, p_price: priceId, p_trial_days: trialDays});
    const setup = await api.stripe('setup_intents', {
      customer: customerId, usage: 'off_session', 'payment_method_types[0]': 'card',
      'metadata[app]': 'hocalist', 'metadata[billing_mode]': 'live', 'metadata[purpose]': 'subscription_start',
      'metadata[membership_id]': membership, 'metadata[checkout_id]': checkoutId,
      'metadata[choice]': choice,
    }, `hocalist-live-subscription-setup-${checkoutId}-${requestKey}`);
    return paymentSheet(setup, customerId, 'setup', publishableKey, checkoutId);
  }

  const idKey = body.action === 'complete_payment' ? 'checkout_id' : 'intent_id';
  if (Object.keys(body).length !== 2 || !(idKey in body)) throw new BillingError('invalid_request', 400);
  const customer = stripeId(access.customer_id, 'cus_');
  if (body.action === 'complete_payment') {
    const checkout = await readCheckout(api, user, uuid(body.checkout_id), membership);
    const sub = await api.stripe(`subscriptions/${stripeId(checkout.subscription_id, 'sub_')}`);
    return await paymentDue(api, sub, checkout, customer, publishableKey);
  }

  const intentId = stripeId(body.intent_id, 'seti_');
  const setup = await api.stripe(`setup_intents/${intentId}`);
  const meta = object(setup.metadata);
  const choice = meta.choice;
  if (setup.id !== intentId || setup.livemode !== true || id(setup.customer) !== customer || setup.status !== 'succeeded' ||
      setup.usage !== 'off_session' || meta.app !== 'hocalist' || meta.billing_mode !== 'live' ||
      meta.purpose !== 'subscription_start' || meta.membership_id !== membership || (choice !== 'trial' && choice !== 'pay_now')) {
    throw new BillingError('card_setup_unverified', 409);
  }
  const checkoutId = uuid(meta.checkout_id);
  const checkout = await readCheckout(api, user, checkoutId, membership);
  const trialDays = choice === 'trial' ? 14 : 0;
  if (checkout.trial_days !== trialDays) throw new BillingError('checkout_choice_conflict', 409);
  const history = await validHistory(api, customer, membership);
  const existing = history.find((item) => object(item.metadata).checkout_id === checkoutId);
  if (existing) {
    await bindings(checkoutId, customer, stripeId(existing.id, 'sub_'));
    return await paymentDue(api, existing, checkout, customer, publishableKey);
  }
  if (checkout.subscription_id != null || Number(checkout.expires_at) <= Date.now() / 1000 ||
      history.some((item) => !['canceled', 'incomplete_expired'].includes(String(item.status))) ||
      (trialDays !== 0 && history.length > 0)) throw new BillingError('checkout_closed', 409);
  const card = stripeId(id(setup.payment_method), 'pm_');
  const method = await api.stripe(`payment_methods/${card}`);
  if (method.id !== card || method.livemode !== true || method.type !== 'card' || id(method.customer) !== customer) {
    throw new BillingError('card_setup_unverified', 409);
  }
  await api.rpc('stripe_live_claim_native_subscription', {p_user: user, p_checkout: checkoutId});
  const sub = await api.stripe('subscriptions', {
    customer, 'items[0][price]': stripeId(checkout.price_id, 'price_'), default_payment_method: card,
    payment_behavior: 'default_incomplete', 'payment_settings[payment_method_types][0]': 'card',
    'payment_settings[save_default_payment_method]': 'on_subscription',
    'metadata[app]': 'hocalist', 'metadata[billing_mode]': 'live', 'metadata[membership_id]': membership,
    'metadata[checkout_id]': checkoutId,
    ...(trialDays ? { trial_period_days: String(trialDays) } : {}),
  }, `hocalist-live-native-subscription-${checkoutId}`);
  checkSubscription(sub, customer, membership, checkoutId);
  await bindings(checkoutId, customer, stripeId(sub.id, 'sub_'));
  return await paymentDue(api, sub, checkout, customer, publishableKey);
}

async function readCheckout(api: Backend, user: string, checkoutId: string, membership: string): Promise<ObjectMap> {
  const stored = await api.rpc('stripe_live_native_subscription_checkout', {p_user: user, p_checkout: checkoutId});
  if (stored == null) throw new BillingError('checkout_closed', 409);
  const checkout = object(stored);
  if (checkout.checkout_id !== checkoutId || checkout.membership_id !== membership) throw Error('review_required');
  return checkout;
}

async function validHistory(api: Backend, customer: string, membership: string): Promise<ObjectMap[]> {
  const history = rows(await api.stripe(`subscriptions?customer=${customer}&status=all&limit=100`));
  for (const sub of history) checkSubscription(sub, customer, membership);
  return history;
}

function checkSubscription(sub: ObjectMap, customer: string, membership: unknown, checkoutId?: unknown): void {
  const metadata = object(sub.metadata);
  if (sub.livemode !== true || id(sub.customer) !== customer || metadata.app !== 'hocalist' ||
      metadata.billing_mode !== 'live' || metadata.membership_id !== membership ||
      (checkoutId != null && metadata.checkout_id !== checkoutId)) throw Error('review_required');
}

async function paymentDue(api: Backend, sub: ObjectMap, checkout: ObjectMap, customer: string, publishableKey: string) {
  checkSubscription(sub, customer, checkout.membership_id, checkout.checkout_id);
  if (checkout.subscription_id != null && checkout.subscription_id !== sub.id) throw Error('review_required');
  if (sub.status === 'incomplete') {
    const invoiceId = stripeId(id(sub.latest_invoice), 'in_');
    const invoice = await api.stripe(`invoices/${invoiceId}?expand[]=payment_intent`);
    const intent = object(invoice.payment_intent);
    if (invoice.id !== invoiceId || invoice.livemode !== true || invoice.currency !== 'usd' || id(invoice.customer) !== customer ||
        id(invoice.subscription) !== sub.id || invoice.amount_due !== checkout.amount_minor ||
        id(intent.invoice) !== invoiceId || intent.amount !== checkout.amount_minor || intent.currency !== 'usd') {
      throw Error('review_required');
    }
    return paymentSheet(intent, customer, 'payment', publishableKey, checkout.checkout_id);
  }
  return json({test_mode: false, checkout_id: checkout.checkout_id, state: sub.status});
}

function paymentSheet(intent: ObjectMap, customer: string, kind: 'setup' | 'payment', publishableKey: string, checkoutId?: unknown) {
  const intentId = stripeId(intent.id, kind === 'setup' ? 'seti_' : 'pi_');
  if (intent.livemode !== true || id(intent.customer) !== customer || typeof intent.client_secret !== 'string' ||
      !intent.client_secret.startsWith(`${intentId}_secret_`)) throw Error('review_required');
  return json({test_mode: false, kind, intent_id: intentId, publishable_key: publishableKey,
    client_secret: intent.client_secret, checkout_id: checkoutId});
}

function stripeId(value: unknown, prefix: string): string {
  if (typeof value !== 'string' || !value.startsWith(prefix) || !/^[A-Za-z0-9]+$/.test(value.slice(prefix.length))) {
    throw new BillingError('invalid_reference', 400);
  }
  return value;
}
