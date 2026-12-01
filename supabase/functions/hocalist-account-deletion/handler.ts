import {
  assertLiveAccount, type Backend, BillingError, boundedBody, id, json,
  object, rows, uuid, type ObjectMap,
} from '../_shared/stripe-test-billing.ts';
import { confirmationPage, type DeletionEmailConfig, deliverReceipts, digest, newLinkToken } from './email.ts';

const terminal = new Set(['canceled', 'incomplete_expired']);
const manageable = new Set(['active', 'trialing', 'past_due', 'unpaid', 'paused']);

function stripeId(value: unknown, prefix: string) {
  if (typeof value !== 'string' || !value.startsWith(prefix) ||
      !/^[a-zA-Z0-9]+$/.test(value.slice(prefix.length))) {
    throw new BillingError('billing_review_required', 409);
  }
  return value;
}

function claims(authorization: string) {
  try {
    const payload = authorization.split('.')[1].replace(/-/g, '+').replace(/_/g, '/');
    return object(JSON.parse(atob(payload)));
  } catch {
    throw new BillingError('verification_required', 403);
  }
}

async function verifyFreshIdentity(api: Backend, request: Request, user: string, now: number, allowOtp: boolean) {
  const authorization = request.headers.get('Authorization') ?? '';
  const proof = request.headers.get('x-hocalist-deletion-verification') ??
    (allowOtp ? '' : authorization.replace(/^Bearer /, ''));
  if (!/^[\w-]+\.[\w-]+\.[\w-]+$/.test(proof)) {
    throw new BillingError('verification_required', 403);
  }
  const verified = await api.user(new Request(request.url, {
    headers: { Authorization: 'Bearer ' + proof },
  }));
  const token = claims(proof);
  const current = claims(request.headers.get('Authorization') ?? '');
  const signedIn = Array.isArray(token.amr) && token.amr.some((entry) => {
    const method = object(entry);
    return (method.method === 'password' || method.method === 'oauth' || (allowOtp && method.method === 'otp')) &&
      typeof method.timestamp === 'number' && method.timestamp > now - 300 && method.timestamp <= now + 10;
  });
  if (verified !== user || token.sub !== user || !signedIn ||
      typeof token.session_id !== 'string' || (allowOtp && token.session_id === current.session_id) ||
      await api.rpc('account_deletion_proof_active', {p_user: user, p_session: token.session_id}) !== true) {
    throw new BillingError('verification_required', 403);
  }
  return {session: token.session_id, aal: token.aal === 'aal2' ? 'aal2' : 'aal1'};
}

async function billingSubscriptions(api: Backend, finance: ObjectMap) {
  if (finance.customer_id === null) return [];
  const customer = stripeId(finance.customer_id, 'cus_');
  const membership = uuid(finance.membership_id);
  await assertLiveAccount(api);
  const all = rows(await api.stripe('subscriptions?customer=' + customer + '&status=all&limit=100'));
  return all.filter((sub) => !terminal.has(String(sub.status))).map((sub) => {
    const metadata = object(sub.metadata);
    if (sub.livemode !== true || id(sub.customer) !== customer ||
        metadata.app !== 'hocalist' || metadata.billing_mode !== 'live' || metadata.membership_id !== membership) {
      throw new BillingError('billing_review_required', 409);
    }
    stripeId(sub.id, 'sub_');
    return sub;
  });
}

async function stopRenewals(api: Backend, finance: ObjectMap, requestId: string) {
  if (finance.customer_id === null) return;
  const subscriptions = await billingSubscriptions(api, finance);
  const customer = stripeId(finance.customer_id, 'cus_');
  const openCheckouts = rows(await api.stripe('checkout/sessions?customer=' + customer + '&status=open&limit=100'));
  if (openCheckouts.some((checkout) => checkout.mode === 'subscription') ||
      subscriptions.some((sub) => !manageable.has(String(sub.status)))) {
    throw new BillingError('billing_review_required', 409);
  }
  for (const sub of subscriptions) {
    const subscription = stripeId(sub.id, 'sub_');
    if (sub.schedule != null) {
      const schedule = stripeId(id(sub.schedule), 'sub_sched_');
      const details = await api.stripe('subscription_schedules/' + schedule);
      const metadata = object(details.metadata);
      if (details.livemode !== true || id(details.customer) !== customer || id(details.subscription) !== subscription ||
          metadata.app !== 'hocalist' || metadata.billing_mode !== 'live') {
        throw new BillingError('billing_review_required', 409);
      }
      const released = await api.stripe('subscription_schedules/' + schedule + '/release', {},
        'hocalist-deletion-release-' + requestId + '-' + schedule);
      if (released.id !== schedule || released.status !== 'released') throw new Error('schedule_release_failed');
    }
    if (sub.cancel_at_period_end !== true || sub.schedule != null) {
      const updated = await api.stripe('subscriptions/' + subscription,
        {cancel_at_period_end: 'true', proration_behavior: 'none'},
        'hocalist-deletion-cancel-' + requestId + '-' + subscription);
      if (updated.id !== subscription || updated.livemode !== true ||
          id(updated.customer) !== customer || updated.cancel_at_period_end !== true) {
        throw new Error('cancellation_unverified');
      }
    }
  }
  const verified = await billingSubscriptions(api, finance);
  if (verified.some((sub) => sub.cancel_at_period_end !== true || sub.schedule != null)) {
    throw new Error('cancellation_unverified');
  }
}

export function createDeletionHandler(
  config: { enabled: boolean; prices: { pro: string; elite: string }; email?: DeletionEmailConfig },
  connect: () => Backend,
  now = () => Math.floor(Date.now() / 1000),
) {
  return async (request: Request) => {
    const email = config.email;
    if (request.method === 'GET' && config.enabled && email && new URL(request.url).pathname.endsWith('/confirm')) {
      return confirmationPage(email.appScheme);
    }
    if (request.method !== 'POST') return json({error: 'method_not_allowed'}, 405);
    if (!config.enabled) return json({error: 'deletion_unavailable'}, 503);
    try {
      const api = connect();
      if (email && new URL(request.url).pathname.endsWith('/deliver')) {
        const secret = request.headers.get('x-hocalist-deletion-worker') ?? '';
        const verified = secret.length >= 32 && secret.length <= 256 && (email.authorizeWorker
          ? await email.authorizeWorker(api, secret)
          : !!email.workerSecret && await digest(secret) === await digest(email.workerSecret));
        if (!verified) {
          throw new BillingError('authentication_required', 401);
        }
        return json({sent: await deliverReceipts(api, email.send)});
      }
      const user = await api.user(request);
      const body = await boundedBody(request);
      if (email && body.action === 'cancel_active_meetups' && Object.keys(body).length === 1) {
        return json(await api.rpc('deletion_cancel_active_meetups', {p_user: user}));
      }
      if (email && body.action === 'resume_email' && Object.keys(body).length === 2 &&
          typeof body.email_token === 'string' && /^[a-f0-9]{64}$/.test(body.email_token)) {
        const proof = await verifyFreshIdentity(api, request, user, now(), false);
        const preview = object(await api.rpc('deletion_email_confirm', {
          p_user: user, p_digest: await digest(body.email_token), p_session: proof.session, p_aal: proof.aal, p_preview: true,
        }));
        if (typeof preview.error === 'string') throw new BillingError(preview.error, 403);
        return json(preview);
      }
      if (email && body.action === 'send_email' && Object.keys(body).length === 1) {
        const token = newLinkToken();
        const result = object(await api.rpc('deletion_email_issue', {p_user: user, p_digest: await digest(token)}));
        if (result.error === 'rate_limited') throw new BillingError('rate_limited', 429);
        if (result.error === 'active_meetups') throw new BillingError('active_meetups', 409);
        if (typeof result.email !== 'string') throw new BillingError(String(result.error), 403);
        const link = new URL(email.linkUrl);
        link.hash = token;
        await email.send({
          to: result.email,
          subject: 'Confirm your Hocalist account deletion',
          text: `Open this link on your phone to review and confirm your deletion request. It expires in 20 minutes.\n\n${link.href}\n\nIf you did not start this process, you can ignore this email.`,
          key: `hocalist-deletion-link-${await digest(token)}`,
        });
        return json({sent: true});
      }
      if (body.action === 'review' && Object.keys(body).length === 1) {
        const finance = object(await api.rpc('account_deletion_finances', {p_user: user}));
        const subscriptions = await billingSubscriptions(api, finance);
        return json({
          credits_minor: finance.credits_minor,
          rewards_minor: finance.rewards_minor,
          payouts_minor: finance.payouts_minor,
          active_meetups: finance.active_meetups,
          subscriptions: subscriptions.map((sub) => {
            const price = id(rows(sub.items)[0]?.price);
            return {
              plan: price === config.prices.pro ? 'Pro' : price === config.prices.elite ? 'Elite' : 'Paid plan',
              status: sub.status,
              cancel_at_period_end: sub.cancel_at_period_end === true && sub.schedule == null,
            };
          }),
        });
      }
      if (body.action !== 'confirm') {
        throw new BillingError('invalid_request', 400);
      }
      if (email && (Object.keys(body).length !== 3 || body.phrase !== 'DELETE ACCOUNT' ||
          typeof body.email_token !== 'string' || !/^[a-f0-9]{64}$/.test(body.email_token))) {
        throw new BillingError('email_confirmation_required', 400);
      }
      if (!email && Object.keys(body).length !== 2) throw new BillingError('invalid_request', 400);
      const proof = await verifyFreshIdentity(api, request, user, now(), !email);
      const started = object(email ? await api.rpc('deletion_email_confirm', {
        p_user: user, p_digest: await digest(String(body.email_token)), p_session: proof.session, p_aal: proof.aal, p_preview: false,
      }) : await api.rpc('account_deletion_verified', {p_user: user, p_key: uuid(body.request_key), p_request: null}));
      if (typeof started.error === 'string') {
        throw new BillingError(started.error, started.error === 'active_meetups' ? 409 : 403);
      }
      const key = uuid(email ? started.email_operation_key : body.request_key);
      delete started.email_operation_key;
      const requestId = uuid(started.request_id);
      if (started.renewals_stopped === true) return json(started);
      try {
        const finance = object(await api.rpc('account_deletion_finances', {p_user: user}));
        await stopRenewals(api, finance, requestId);
        return json(await api.rpc('account_deletion_verified', {p_user: user, p_key: key, p_request: requestId}));
      } catch {
        // Never say renewals stopped on an uncertain provider response.
        return json(started, 202);
      }
    } catch (error) {
      return error instanceof BillingError
        ? json({error: error.code}, error.status)
        : json({error: 'deletion_unavailable'}, 503);
    }
  };
}
