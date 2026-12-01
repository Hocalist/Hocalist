import { createDeletionHandler } from './handler.ts';
import type { Backend, ObjectMap } from '../_shared/stripe-test-billing.ts';
import { sharedBillingAccount } from '../_shared/stripe-test-project.ts';
import {type DeletionEmail, digest} from './email.ts';

const user = '00000000-0000-4000-8000-000000000001';
const membership = '00000000-0000-4000-8000-000000000002';
const requestId = '00000000-0000-4000-8000-000000000003';
const testKey = '00000000-0000-4000-8000-000000000004';
const originalSession = '00000000-0000-4000-8000-000000000005';
const newSession = '00000000-0000-4000-8000-000000000006';
const time = 1780000000;
const jwt = (session_id: string, timestamp: number, method = 'password') =>
  'aaa.' + btoa(JSON.stringify({sub: user, session_id, amr: [{method, timestamp}]}))
    .replaceAll('=', '').replaceAll('+', '-').replaceAll('/', '_') + '.aaa';

function check(value: boolean, description: string) {
  if (!value) throw new Error(description);
}

Deno.test('the hosted receipt worker must be authorized before claiming mail', async () => {
  const workerSecret = 'test-only-worker-secret-for-receipts';
  let claims = 0;
  const api: Backend = {
    account: sharedBillingAccount,
    user: () => Promise.reject(new Error('unplanned user lookup')),
    userEmail: () => undefined,
    stripe: () => Promise.reject(new Error('unplanned Stripe call')),
    rpc: (name) => {
      check(name === 'deletion_email_claim', 'unexpected RPC');
      claims++;
      return Promise.resolve([]);
    },
  };
  const handler = createDeletionHandler({
    enabled: true, prices: {pro: '', elite: ''},
    email: {
      appScheme: 'com.hocalist.app', linkUrl: 'https://www.hocalist.com/confirm-account-deletion',
      send: () => Promise.reject(new Error('unplanned email')),
      authorizeWorker: (_api, secret) => Promise.resolve(secret === workerSecret),
    },
  }, () => api);
  const deliver = (secret: string) => handler(new Request('https://example.test/deletion/deliver', {
    method: 'POST', headers: {'x-hocalist-deletion-worker': secret},
  }));
  check((await deliver('invalid-worker-secret-with-valid-length')).status === 401 && claims === 0,
    'unauthorized worker claimed mail');
  check((await deliver(workerSecret)).status === 200 && claims === 1, 'authorized worker could not check mail');
});

function fixture({ providerFails = false, otherUser = false, emailRequired = false } = {}) {
  let stopped = false;
  let writes = 0;
  let finished = 0;
  let began = 0;
  let issuedDigest: unknown;
  const messages: DeletionEmail[] = [];
  const api: Backend = {
    account: sharedBillingAccount,
    user: async (request) => request.headers.get('Authorization') === 'Bearer ' + jwt(originalSession, 0) || !otherUser
      ? user : membership,
    userEmail: () => undefined,
    rpc: async (name, values) => {
      if (name === 'account_deletion_proof_active') return values?.p_session === newSession;
      if (name === 'deletion_email_issue') {
        issuedDigest = values?.p_digest;
        return {email: 'buyer@example.test'};
      }
      if (name === 'deletion_email_confirm') {
        if (values?.p_digest !== issuedDigest || !issuedDigest) return {error: 'email_link_invalid'};
        issuedDigest = null;
        began++;
        return {request_id: requestId, email_operation_key: testKey, renewals_stopped: false};
      }
      if (name === 'account_deletion_finances') return {customer_id: 'cus_Demo', membership_id: membership,
        credits_minor: 150, rewards_minor: 100, payouts_minor: 2000, active_meetups: 0};
      if (name === 'account_deletion_verified') {
        if (values?.p_request) {
          finished++;
          return {request_id: requestId, status: 'blocked',
            holds: [{kind: 'withdrawal_processing'}], renewals_stopped: true};
        }
        began++;
        return {request_id: requestId, status: 'blocked',
          holds: [{kind: 'renewals_pending'}], renewals_stopped: false};
      }
      throw new Error('unplanned RPC');
    },
    stripe: async (path, params, key) => {
      if (path.startsWith('prices/')) return {id: path.split('/')[1], livemode: true};
      if (path.startsWith('checkout/sessions?')) return {data: [], has_more: false};
      const subscription = (): ObjectMap => ({
        id: 'sub_Demo', livemode: true, status: 'trialing', customer: 'cus_Demo', schedule: null,
        metadata: {app: 'hocalist', billing_mode: 'live', membership_id: membership},
        items: {data: [{price: {id: 'price_Pro'}}], has_more: false},
        cancel_at_period_end: stopped,
      });
      if (path.startsWith('subscriptions?')) return {data: [subscription()], has_more: false};
      if (path === 'subscriptions/sub_Demo' && params) {
        writes++;
        check(params.cancel_at_period_end === 'true' && params.proration_behavior === 'none', 'unexpected Stripe mutation');
        check(key === 'hocalist-deletion-cancel-' + requestId + '-sub_Demo', 'missing Stripe idempotency');
        if (providerFails) throw Error('provider failure');
        stopped = true;
        return subscription();
      }
      throw Error('unexpected Stripe request');
    },
  };
  const handler = createDeletionHandler({
    enabled: true, prices: {pro: 'price_Pro', elite: 'price_Elite'},
    email: emailRequired ? {
      appScheme: 'com.hocalist.app.jonsdev', linkUrl: 'http://127.0.0.1/deletion/confirm',
      send: (message) => { messages.push(message); return Promise.resolve(); },
      workerSecret: 'local-test-only-worker-secret-01234',
    } : undefined,
  }, () => api, () => time);
  const call = (body: ObjectMap, proof?: string) => handler(new Request('http://127.0.0.1/deletion', {
    method: 'POST',
    headers: {'Content-Type': 'application/json', Authorization: 'Bearer ' + jwt(originalSession, 0),
      ...(proof ? {'x-hocalist-deletion-verification': proof} : {})},
    body: JSON.stringify(body),
  }));
  return {call, messages, issuedDigest: () => issuedDigest, writes: () => writes,
    finished: () => finished, began: () => began};
}

Deno.test('email confirmation requires a fresh primary sign-in, the emailed link, and the exact phrase', async () => {
  const test = fixture({emailRequired: true});
  const mail = await test.call({action: 'send_email'});
  check(mail.ok && test.messages.length === 1 && test.began() === 0, 'sending the link mutated lifecycle');
  const token = test.messages[0].text.match(/#([a-f0-9]{64})/)?.[1];
  if (!token) throw new Error('email link missing');
  check(test.issuedDigest() === await digest(token) && test.issuedDigest() !== token, 'raw token was persisted');
  const confirm = {action: 'confirm', email_token: token, phrase: 'DELETE ACCOUNT'};
  check((await test.call({...confirm, phrase: 'delete account'}, jwt(newSession, time))).status === 400, 'phrase bypass');
  check((await test.call(confirm, jwt(newSession, time, 'otp'))).status === 403, 'OTP replaced the primary sign-in');
  check((await test.call(confirm, jwt(newSession, time, 'oauth'))).ok, 'valid request failed');
  check((await test.call(confirm, jwt(newSession, time, 'oauth'))).status === 403 && test.began() === 1, 'link replay applied');
});

Deno.test('review exposes balance and trial without altering billing or payouts', async () => {
  const test = fixture();
  const response = await test.call({action: 'review'});
  const result = await response.json();
  check(response.ok && result.payouts_minor === 2000 &&
    result.subscriptions[0].plan === 'Pro' && test.writes() === 0, 'incorrect review');
});

Deno.test('confirmation rejects missing, stale, wrong-user and same-session proof', async () => {
  for (const [proof, otherUser] of [
    [undefined, false], [jwt(newSession, time - 305), false],
    [jwt(newSession, time), true], [jwt(originalSession, time), false],
  ] as const) {
    const test = fixture({otherUser});
    const response = await test.call({action: 'confirm', request_key: testKey}, proof);
    check(response.status === 403 && test.began() === 0 && test.writes() === 0, 'unverified confirmation applied');
  }
});

Deno.test('fresh OAuth and text-code assertions pass the server identity gate', async () => {
  for (const method of ['oauth', 'otp']) {
    const test = fixture();
    const response = await test.call(
      {action: 'confirm', request_key: testKey}, jwt(newSession, time, method),
    );
    check(response.ok && test.writes() === 1, 'fresh provider assertion was rejected');
  }
});

Deno.test('confirmation stops trial renewal once and protects a processing payout', async () => {
  const test = fixture();
  for (let attempt = 0; attempt < 2; attempt++) {
    const response = await test.call({action: 'confirm', request_key: testKey}, jwt(newSession, time));
    const result = await response.json();
    check(response.ok && result.renewals_stopped &&
      result.holds[0].kind === 'withdrawal_processing', 'lost payout hold');
  }
  check(test.writes() === 1, 'renewal changed more than once');
});

Deno.test('provider failure holds the request and does not claim renewals stopped', async () => {
  const test = fixture({providerFails: true});
  const response = await test.call({action: 'confirm', request_key: testKey}, jwt(newSession, time));
  const result = await response.json();
  check(response.status === 202 && result.renewals_stopped === false &&
    test.finished() === 0 && result.holds[0].kind === 'renewals_pending', 'provider failure mishandled');
});
