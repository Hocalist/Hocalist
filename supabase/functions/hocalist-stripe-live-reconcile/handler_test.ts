import { strict as assert } from 'node:assert';
import { createLiveReconcileHandler } from './handler.ts';
import { hocalistLiveAccountPrice, type Backend, type ObjectMap } from '../_shared/stripe-test-billing.ts';
import { sharedBillingAccount } from '../_shared/stripe-test-project.ts';

const secret = 'a'.repeat(64);
const secretHash = 'ffe054fe7ae0cb6dc65c3af9b61d5209f439851db43d0ba5997337df154668eb';
const customer = 'cus_Pilot';
const checkout = '12345678-1234-4234-8234-123456789abc';
const membership = '12345678-4321-4234-8234-123456789abc';
const session = 'cs_live_Pilot';
const metadata = { app: 'hocalist', billing_mode: 'live', membership_id: membership, checkout_id: checkout };
const request = (token = secret) => new Request('http://localhost', {method: 'POST', headers: {Authorization: `Bearer ${token}`}});

function fixture(kind: 'credit_deposit' | 'subscription', calls: Record<string, ObjectMap>, native = false) {
  const results: ObjectMap[] = [];
  const api: Backend = {
    account: sharedBillingAccount,
    user: async () => { throw Error('user auth is not used by worker'); },
    userEmail: () => undefined,
    async stripe(path) {
      if (path === `prices/${hocalistLiveAccountPrice}`) return { id: hocalistLiveAccountPrice, livemode: true };
      assert.ok(calls[path], `unexpected Stripe read ${path}`);
      return calls[path];
    },
    async rpc(name, body) {
      if (name === 'stripe_live_verify_worker') return body?.p_hash === secretHash;
      if (name === 'stripe_live_claim_receipt') {
        return { event_id: 'evt_Pilot', lease: checkout, customer_id: customer,
          event_type: native ? 'payment_intent.succeeded' : 'checkout.session.completed', object_id: native ? 'pi_Pilot' : session,
          checkouts: [{ id: checkout, membership_id: membership, kind, session_id: native ? null : session,
            native_payment_intent_id: native ? 'pi_Pilot' : null,
            amount_minor: kind === 'subscription' ? 1500 : 500, plan_code: 'pro', trial_days: 14, price_id: 'price_Pro' }] };
      }
      assert.equal(name, 'stripe_live_finish_receipt');
      results.push(body!);
      return null;
    },
  };
  return { results, handler: createLiveReconcileHandler(() => api) };
}

Deno.test('native HocaCredits need a bound intent, exact captured amount, and a paid live charge', async () => {
  for (const [status, amount, owner, expected] of [
    ['succeeded', 500, membership, 'verified'],
    ['succeeded', 499, membership, 'review'],
    ['succeeded', 500, 'wrong-membership', 'review'],
    ['requires_payment_method', 0, membership, 'retry'],
    ['canceled', 0, membership, 'ignored'],
  ]) {
    const {results, handler} = fixture('credit_deposit', {
      'payment_intents/pi_Pilot?expand[]=latest_charge': {id: 'pi_Pilot', customer, livemode: true, currency: 'usd',
        status, amount: 500, amount_received: amount, metadata: {...metadata, kind: 'native_credit_deposit', membership_id: owner},
        latest_charge: {id: 'ch_Pilot', livemode: true, payment_intent: 'pi_Pilot', paid: true, refunded: false,
          disputed: false, amount_refunded: 0}},
    }, true);
    assert.equal((await handler(request())).status, 200);
    assert.equal(results[0].p_state, expected);
    assert.equal(results[0].p_checkout, expected === 'verified' ? checkout : null);
  }
});

Deno.test('live reconciliation verifies a paid charge before saving a credit purchase', async () => {
  for (const refunded of [false, true]) {
    const { results, handler } = fixture('credit_deposit', {
      [`checkout/sessions/${session}`]: { id: session, customer, livemode: true, currency: 'usd', amount_total: 500,
        status: 'complete', payment_status: 'paid', mode: 'payment', payment_intent: 'pi_Pilot', client_reference_id: checkout,
        metadata: {...metadata, kind: 'credit_deposit'} },
      'payment_intents/pi_Pilot?expand[]=latest_charge': {id: 'pi_Pilot', customer, livemode: true, currency: 'usd',
        status: 'succeeded', amount_received: 500, latest_charge: {id: 'ch_Pilot', livemode: true, payment_intent: 'pi_Pilot',
          paid: true, refunded, disputed: false, amount_refunded: refunded ? 500 : 0} },
    });
    assert.equal((await handler(request('b'.repeat(64)))).status, 401);
    assert.equal(results.length, 0);
    assert.equal((await handler(request())).status, 200);
    assert.equal(results.length, 1);
    assert.equal(results[0].p_state, refunded ? 'review' : 'verified');
    assert.deepEqual(results[0].p_snapshot, refunded ? null : { amount_minor: 500, payment_intent_id: 'pi_Pilot', charge_id: 'ch_Pilot' });
  }
});

Deno.test('live reconciliation records nonrenewal while the fourteen-day trial still runs', async () => {
  const start = Math.floor(Date.now() / 1000);
  const end = start + 14 * 86400;
  const { results, handler } = fixture('subscription', {
    [`checkout/sessions/${session}`]: {id: session, customer, livemode: true, status: 'complete', mode: 'subscription',
      client_reference_id: checkout, subscription: 'sub_Pilot'},
    [`subscriptions?customer=${customer}&status=all&limit=100`]: {has_more: false, data: [{id: 'sub_Pilot', livemode: true,
      status: 'trialing', customer, metadata, trial_start: start, trial_end: end, cancel_at_period_end: true,
      items: {has_more: false, data: [{quantity: 1, price: {id: 'price_Pro', currency: 'usd', unit_amount: 1500,
        recurring: {interval: 'month', interval_count: 1}}}]} }]},
  });
  assert.equal((await handler(request())).status, 200);
  assert.equal(results[0].p_state, 'verified');
  const facts = results[0].p_snapshot as ObjectMap;
  assert.equal(facts.paid_until, new Date(end * 1000).toISOString());
  assert.equal(facts.cancel_at_period_end, true);
});
