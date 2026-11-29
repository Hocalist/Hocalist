import {strict as assert} from 'node:assert';
import {ACCOUNT, type Backend, hocalistLiveAccountPrice, type ObjectMap} from '../_shared/stripe-test-billing.ts';
import {createNativeBillingHandler} from './handler.ts';

const membership = '72ba212e-8b77-416f-9eba-9e5abb14942c';
const checkout = 'd714cb17-23a4-4fc6-a3b0-9776080f2488';
const requestKey = '35780720-c8d7-47e3-960c-ee667705717c';
const publishedPrice = hocalistLiveAccountPrice;
const price = {id: publishedPrice, livemode: true, currency: 'usd', active: true,
  recurring: {interval: 'month', interval_count: 1}, unit_amount: 1500};

function provider(choice: 'trial' | 'pay_now') {
  const called: string[] = [];
  let prepared: number | null = null;
  let sub: ObjectMap | null = null;
  const intent = {id: 'seti_Card', livemode: true, customer: 'cus_Seller', status: 'succeeded',
    usage: 'off_session', payment_method: 'pm_Approved', client_secret: 'seti_Card_secret_fixture',
    metadata: {app: 'hocalist', billing_mode: 'live', purpose: 'subscription_start', membership_id: membership,
      checkout_id: checkout, choice}};
  const api: Backend = {
    account: ACCOUNT,
    user: () => Promise.resolve('seller'),
    userEmail: () => undefined,
    async rpc(name, args) {
      if (name === 'stripe_live_enroll_eligible_seller') return null;
      if (name === 'stripe_live_pilot_access') return {membership_id: membership, marketplace_enabled: true, payment_review: false, customer_id: 'cus_Seller'};
      if (name === 'stripe_live_begin_checkout' || name === 'stripe_live_native_subscription_checkout') return {
        checkout_id: checkout, membership_id: membership, amount_minor: 1500, customer_id: 'cus_Seller', price_id: publishedPrice,
        trial_days: prepared, expires_at: Math.floor(Date.now() / 1000) + 600, subscription_id: sub?.id,
      };
      if (name === 'stripe_live_prepare_subscription') { prepared = Number(args?.p_trial_days); return null; }
      if (name === 'stripe_live_bind_native_subscription' || name === 'stripe_live_claim_native_subscription') return null;
      throw Error(`Unexpected database action: ${name}`);
    },
    async stripe(path, params, key) {
      if (params) called.push(path);
      if (path === `prices/${publishedPrice}`) return price;
      if (path.startsWith('subscriptions?')) return {data: sub ? [sub] : [], has_more: false};
      if (path === 'setup_intents' || path === 'setup_intents/seti_Card') return intent;
      if (path === 'payment_methods/pm_Approved') return {id: 'pm_Approved', livemode: true, customer: 'cus_Seller', type: 'card'};
      if (path === 'subscriptions') {
        assert.equal(params?.payment_behavior, 'default_incomplete');
        assert.equal(params?.trial_period_days, choice === 'trial' ? '14' : undefined);
        assert.equal(key, `hocalist-live-native-subscription-${checkout}`);
        sub = {id: 'sub_Seller', livemode: true, customer: 'cus_Seller', status: choice === 'trial' ? 'trialing' : 'incomplete',
          latest_invoice: 'in_Seller', metadata: {app: 'hocalist', billing_mode: 'live', membership_id: membership, checkout_id: checkout}};
        return sub;
      }
      if (path === 'subscriptions/sub_Seller' && sub) return sub;
      if (path === 'invoices/in_Seller?expand[]=payment_intent') return {id: 'in_Seller', livemode: true, currency: 'usd',
        customer: 'cus_Seller', subscription: 'sub_Seller', amount_due: 1500,
        payment_intent: {id: 'pi_Seller', livemode: true, customer: 'cus_Seller', invoice: 'in_Seller', amount: 1500,
          currency: 'usd', client_secret: 'pi_Seller_secret_fixture'}};
      throw Error(`Unexpected Stripe action: ${path}`);
    },
  };
  const handler = createNativeBillingHandler({enabled: true, publishableKey: 'pk_live_Fixture', prices: {pro: publishedPrice, elite: 'price_Elite'}}, () => api);
  return {called, invoke: (body: ObjectMap) => handler(new Request('https://hocalist.test', {method: 'POST',
    headers: {'content-type': 'application/json'}, body: JSON.stringify(body)}))};
}

for (const choice of ['trial', 'pay_now'] as const) {
  Deno.test(`native ${choice} binds payment to the server quote and recovers one subscription on retry`, async () => {
    const {called, invoke} = provider(choice);
    const start = await invoke({action: 'start_subscription', choice, plan: 'pro', request_key: requestKey});
    assert.equal(start.status, 200);
    const setup = await start.json();
    assert.equal(setup.kind, 'setup');
    assert.deepEqual(called, ['setup_intents']);
    for (let i = 0; i < 2; i++) {
      const result = await invoke({action: 'finish_subscription', intent_id: setup.intent_id});
      assert.equal(result.status, 200);
      const data = await result.json();
      assert.equal(data.checkout_id, checkout);
      if (choice === 'trial') assert.equal(data.state, 'trialing');
      else assert.equal(data.kind, 'payment');
    }
    if (choice === 'pay_now') {
      const resume = await invoke({action: 'complete_payment', checkout_id: checkout});
      assert.equal(resume.status, 200);
      assert.equal((await resume.json()).intent_id, 'pi_Seller');
    }
    assert.deepEqual(called, ['setup_intents', 'subscriptions']);
  });
}
