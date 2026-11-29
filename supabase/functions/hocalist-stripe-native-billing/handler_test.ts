import { ACCOUNT, type Backend, hocalistLiveAccountPrice } from '../_shared/stripe-test-billing.ts';
import { createNativeBillingHandler } from './handler.ts';

const membership = '72ba212e-8b77-416f-9eba-9e5abb14942c';
const requestKey = '35780720-c8d7-47b5-960c-ee667705717c';

function fixture(setupOverride: Record<string, unknown> = {}, enabled = true) {
  const subscription = {
    id: 'sub_Hocalist', customer: 'cus_Owned', livemode: true, status: 'trialing',
    current_period_end: 4_102_444_800, trial_end: 4_102_444_800,
    items: {data: [{quantity: 1, price: hocalistLiveAccountPrice}], has_more: false},
    schedule: null, metadata: { app: 'hocalist', billing_mode: 'live', membership_id: membership },
  };
  const setup = {
    id: 'seti_Hocalist', customer: 'cus_Owned', livemode: true, status: 'succeeded',
    usage: 'off_session', created: Math.floor(Date.now() / 1000), payment_method: 'pm_Owned',
    client_secret: 'seti_Hocalist_secret_fixture',
    metadata: {
      app: 'hocalist', billing_mode: 'live', purpose: 'subscription_card_update',
      membership_id: membership, subscription_id: subscription.id,
    },
    ...setupOverride,
  };
  const writes: string[] = [];
  const api: Backend = {
    account: ACCOUNT,
    user: () => Promise.resolve('seller'),
    userEmail: () => undefined,
    rpc: () => Promise.resolve({
      customer_id: 'cus_Owned', membership_id: membership, marketplace_enabled: true, payment_review: false,
    }),
    stripe: (path, params, key) => {
      if (params) writes.push(`${path}:${key}`);
      if (path === `prices/${hocalistLiveAccountPrice}`) return Promise.resolve({id: hocalistLiveAccountPrice, livemode: true});
      if (path === 'prices/price_Elite') return Promise.resolve({id: 'price_Elite', livemode: true, active: true,
        currency: 'usd', unit_amount: 3000, recurring: {interval: 'month', interval_count: 1}});
      if (path.startsWith('subscriptions?')) return Promise.resolve({ data: [subscription], has_more: false });
      if (path === 'setup_intents' || path === 'setup_intents/seti_Hocalist') return Promise.resolve(setup);
      if (path === 'payment_methods/pm_Owned') return Promise.resolve({id: 'pm_Owned', customer: 'cus_Owned', livemode: true, type: 'card'});
      if (path === 'subscriptions/sub_Hocalist') {
        if (params?.proration_behavior !== 'none') throw Error('Unexpected proration');
        if (params.cancel_at_period_end === 'true') return Promise.resolve({...subscription, cancel_at_period_end: true});
        return Promise.resolve({...subscription, default_payment_method: 'pm_Owned'});
      }
      const schedule = {id: 'sub_sched_Owned', subscription: subscription.id, customer: 'cus_Owned', livemode: true,
        current_phase: {start_date: 4_101_235_200}, metadata: {target_plan: 'elite'}};
      if (path === 'subscription_schedules') return Promise.resolve(schedule);
      if (path === 'subscription_schedules/sub_sched_Owned') {
        if (params?.['phases[0][trial_end]'] !== '4102444800' || params?.['phases[1][start_date]'] !== '4102444800' ||
            params.proration_behavior !== 'none' || params['phases[1][items][0][price]'] !== 'price_Elite') throw Error('Unexpected plan timing');
        return Promise.resolve(schedule);
      }
      return Promise.reject(Error(`Unexpected Stripe operation ${path}`));
    },
  };
  const handler = createNativeBillingHandler({enabled, publishableKey: 'pk_live_Fixture',
    prices: {pro: hocalistLiveAccountPrice, elite: 'price_Elite'}}, () => api);
  return {
    writes,
    invoke: (body: Record<string, unknown>) => handler(new Request('https://hocalist.test', {
      method: 'POST', headers: {'content-type': 'application/json'}, body: JSON.stringify(body),
    })),
  };
}

Deno.test('native card replacement uses a live setup intent and updates only the existing subscription', async () => {
  const {invoke, writes} = fixture();
  const started = await invoke({action: 'start_card_update', request_key: requestKey});
  const data = await started.json();
  if (!started.ok || data.test_mode !== false || data.kind !== 'setup') throw Error('Expected a live PaymentSheet setup');
  const completed = await invoke({action: 'finish_card_update', intent_id: data.intent_id});
  if (!completed.ok || !(await completed.json()).card_updated) throw Error('Expected confirmed card change');
  if (writes.join('|') !== `setup_intents:hocalist-live-card-setup-${membership}-${requestKey}|subscriptions/sub_Hocalist:hocalist-live-card-update-seti_Hocalist`) {
    throw Error('Unexpected Stripe writes');
  }
});

Deno.test('foreign, sandbox, incomplete and expired setup intents cannot modify the live subscription', async () => {
  for (const invalid of [{customer: 'cus_Other'}, {livemode: false}, {status: 'requires_action'}, {created: 0}]) {
    const {invoke, writes} = fixture(invalid);
    const result = await invoke({action: 'finish_card_update', intent_id: 'seti_Hocalist'});
    if (result.status !== 409 || writes.length) throw Error('Rejected setup changed billing');
  }
  const {invoke, writes} = fixture({}, false);
  const result = await invoke({action: 'start_card_update', request_key: requestKey});
  if (result.status !== 503 || writes.length) throw Error('Disabled billing accessed Stripe');
});

Deno.test('cancelling an existing live trial disables renewal and keeps its paid-through date', async () => {
  const {invoke, writes} = fixture();
  const result = await invoke({action: 'cancel_subscription', request_key: requestKey});
  const data = await result.json();
  if (!result.ok || data.cancel_at_period_end !== true || data.period_end !== 4_102_444_800 || writes.length !== 1) {
    throw Error('Expected cancel at period end without changing current access');
  }
});

Deno.test('native plan changes preserve the active trial and schedule the new price at renewal', async () => {
  const {invoke, writes} = fixture();
  const result = await invoke({action: 'change_plan', request_key: requestKey, plan: 'elite'});
  const data = await result.json();
  if (!result.ok || data.scheduled_plan !== 'elite' || data.period_end !== 4_102_444_800 || writes.length !== 2) {
    throw Error('Expected a scheduled plan change and no direct charge');
  }
});
