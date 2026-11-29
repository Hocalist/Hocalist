import {
  assertLiveAccount, type Backend, BillingError, boundedBody, failure, id,
  json, object, type ObjectMap, rows, uuid,
} from '../_shared/stripe-test-billing.ts';
import {creditActions, nativeCredit} from './credit.ts';
import {startingActions, nativeSubscription} from './subscription.ts';

const manageable = new Set(['active', 'trialing', 'past_due']);

function stripeId(value: unknown, prefix: string): string {
  if (typeof value !== 'string' || !value.startsWith(prefix) ||
      !/^[A-Za-z0-9]+$/.test(value.slice(prefix.length))) {
    throw new BillingError('invalid_request', 400);
  }
  return value;
}

function verifyOwnership(value: ObjectMap, customer: string): void {
  if (value.livemode !== true || id(value.customer) !== customer) {
    throw new BillingError('billing_review_required', 409);
  }
}

export function createNativeBillingHandler(
  config: { enabled: boolean; publishableKey: string; prices?: {pro: string; elite: string} },
  connect: () => Backend,
) {
  return async (request: Request): Promise<Response> => {
    if (request.method !== 'POST') return json({ error: 'method_not_allowed' }, 405);
    if (!config.enabled || !/^pk_live_[A-Za-z0-9]+$/.test(config.publishableKey)) {
      return json({ error: 'billing_unavailable' }, 503);
    }

    try {
      const api = connect();
      const user = await api.user(request);
      const body = await boundedBody(request);
      const action = body.action;
      const credit = typeof action === 'string' && creditActions.has(action);
      const subscribe = typeof action === 'string' && startingActions.has(action);
      const start = action === 'start_card_update';
      const cancel = action === 'cancel_subscription';
      const status = action === 'status';
      const change = action === 'change_plan';
      if ((status && Object.keys(body).length !== 1) ||
          (change && Object.keys(body).length !== 3) ||
          (!credit && !subscribe && !status && !change && ((!start && !cancel && action !== 'finish_card_update') || Object.keys(body).length !== 2))) {
        throw new BillingError('invalid_request', 400);
      }
      await api.rpc('stripe_live_enroll_eligible_seller', {p_user: user});
      const access = object(await api.rpc('stripe_live_pilot_access', { p_user: user }));
      if (access.marketplace_enabled !== true) throw new BillingError('billing_access_denied', 403);
      if (access.payment_review !== false) throw new BillingError('billing_review_required', 409);
      await assertLiveAccount(api);
      if (credit) return await nativeCredit(api, user, access, body, config.publishableKey);
      if (subscribe && config.prices) return await nativeSubscription(api, user, access, body, config.publishableKey, config.prices);
      if (subscribe) throw new BillingError('billing_unavailable', 503);
      if (status && access.customer_id == null) return json({test_mode: false, subscription: null, trial_available: true});
      if (access.customer_id == null) throw new BillingError('customer_unavailable', 409);
      const customer = stripeId(access.customer_id, 'cus_');
      const membership = uuid(access.membership_id);
      const history = rows(await api.stripe(`subscriptions?customer=${customer}&status=all&limit=100`));
      const candidates = history.filter((sub) => manageable.has(String(sub.status)) || (status && sub.status === 'incomplete'));
      if (status && candidates.length === 0) return json({test_mode: false, subscription: null, trial_available: history.length === 0});
      if (candidates.length !== 1) throw new BillingError('subscription_required', 409);
      const subscription = candidates[0];
      verifyOwnership(subscription, customer);
      const subscriptionId = stripeId(subscription.id, 'sub_');
      const subscriptionMetadata = object(subscription.metadata);
      if (subscriptionMetadata.app !== 'hocalist' || subscriptionMetadata.billing_mode !== 'live' ||
          subscriptionMetadata.membership_id !== membership) {
        throw new BillingError('billing_review_required', 409);
      }
      const schedule = subscription.schedule == null ? null : await api.stripe(
        `subscription_schedules/${stripeId(id(subscription.schedule), 'sub_sched_')}`,
      );
      if (schedule && (schedule.livemode !== true || id(schedule.customer) !== customer || id(schedule.subscription) !== subscriptionId ||
          object(schedule.metadata).billing_mode !== 'live' || object(schedule.metadata).app !== 'hocalist')) {
        throw new BillingError('billing_review_required', 409);
      }
      if (status) {
        const items = rows(subscription.items);
        const plan = (['pro', 'elite'] as const).find((code) => id(items[0]?.price) === config.prices?.[code]);
        if (items.length !== 1 || !plan) throw new BillingError('billing_review_required', 409);
        return json({test_mode: false, trial_available: false, subscription: {
          plan, status: subscription.status, period_end: subscription.current_period_end,
          cancel_at_period_end: subscription.cancel_at_period_end === true, checkout_id: subscriptionMetadata.checkout_id,
          scheduled_plan: schedule ? object(schedule.metadata).target_plan : null,
        }});
      }
      const reference = start || cancel || change ? uuid(body.request_key) : stripeId(body.intent_id, 'seti_');

      if (change) {
        const target = body.plan;
        if ((target !== 'pro' && target !== 'elite') || !config.prices || subscription.cancel_at_period_end === true ||
            !['active', 'trialing'].includes(String(subscription.status))) throw new BillingError('invalid_request', 400);
        const targetPrice = stripeId(config.prices[target], 'price_');
        const items = rows(subscription.items);
        const currentPrice = id(items[0]?.price);
        const periodEnd = subscription.current_period_end;
        const trialEnd = subscription.status === 'trialing' ? subscription.trial_end : null;
        if (items.length !== 1 || !Object.values(config.prices).includes(currentPrice) || typeof periodEnd !== 'number' ||
            !Number.isSafeInteger(periodEnd) || periodEnd <= Date.now() / 1000 + 60 ||
            (trialEnd !== null && trialEnd !== periodEnd)) throw new BillingError('billing_review_required', 409);
        if (targetPrice === currentPrice) throw new BillingError('invalid_request', 400);
        const verifiedPrice = await api.stripe(`prices/${targetPrice}`);
        const recurring = object(verifiedPrice.recurring);
        if (verifiedPrice.id !== targetPrice || verifiedPrice.livemode !== true || verifiedPrice.active !== true ||
            verifiedPrice.currency !== 'usd' || verifiedPrice.unit_amount !== (target === 'pro' ? 1500 : 3000) ||
            recurring.interval !== 'month' || recurring.interval_count !== 1) throw Error('configuration_unavailable');
        const currentSchedule = schedule ?? await api.stripe('subscription_schedules', {from_subscription: subscriptionId},
          `hocalist-live-plan-schedule-${subscriptionId}-${periodEnd}`);
        if (currentSchedule.livemode !== true || id(currentSchedule.customer) !== customer ||
            id(currentSchedule.subscription) !== subscriptionId) throw Error('review_required');
        const periodStart = object(currentSchedule.current_phase).start_date;
        if (typeof periodStart !== 'number' || !Number.isSafeInteger(periodStart) || periodStart >= periodEnd) {
          throw Error('review_required');
        }
        const scheduleId = stripeId(currentSchedule.id, 'sub_sched_');
        const changed = await api.stripe(`subscription_schedules/${scheduleId}`, {
          end_behavior: 'release', proration_behavior: 'none',
          'metadata[app]': 'hocalist', 'metadata[billing_mode]': 'live', 'metadata[target_plan]': target,
          'phases[0][start_date]': String(periodStart), 'phases[0][end_date]': String(periodEnd),
          'phases[0][items][0][price]': currentPrice, 'phases[0][proration_behavior]': 'none',
          ...(trialEnd == null ? {} : {'phases[0][trial_end]': String(trialEnd)}),
          'phases[1][start_date]': String(periodEnd), 'phases[1][iterations]': '1',
          'phases[1][items][0][price]': targetPrice, 'phases[1][proration_behavior]': 'none',
        }, `hocalist-live-change-${subscriptionId}-${reference}`);
        if (changed.id !== scheduleId || changed.livemode !== true || id(changed.subscription) !== subscriptionId ||
            object(changed.metadata).target_plan !== target) throw Error('review_required');
        return json({test_mode: false, scheduled_plan: target, period_end: periodEnd});
      }

      if (cancel) {
        if (schedule) await api.stripe(`subscription_schedules/${stripeId(schedule.id, 'sub_sched_')}/release`, {},
          `hocalist-live-release-schedule-${subscriptionId}-${reference}`);
        const updated = subscription.cancel_at_period_end === true ? subscription : await api.stripe(
          `subscriptions/${subscriptionId}`,
          {cancel_at_period_end: 'true', proration_behavior: 'none'},
          `hocalist-live-cancel-${subscriptionId}-${reference}`,
        );
        verifyOwnership(updated, customer);
        if (updated.id !== subscriptionId || updated.cancel_at_period_end !== true ||
            typeof updated.current_period_end !== 'number' || !Number.isSafeInteger(updated.current_period_end)) {
          throw new BillingError('billing_review_required', 409);
        }
        return json({test_mode: false, cancel_at_period_end: true, period_end: updated.current_period_end});
      }
      if (schedule && (!Array.isArray(schedule.phases) || schedule.phases.some((phase) => object(phase).default_payment_method))) {
        throw new BillingError('billing_review_required', 409);
      }

      if (start) {
        const setup = await api.stripe('setup_intents', {
          customer,
          usage: 'off_session',
          'payment_method_types[0]': 'card',
          'metadata[app]': 'hocalist',
          'metadata[billing_mode]': 'live',
          'metadata[purpose]': 'subscription_card_update',
          'metadata[membership_id]': membership,
          'metadata[subscription_id]': subscriptionId,
        }, `hocalist-live-card-setup-${membership}-${reference}`);
        verifyOwnership(setup, customer);
        const intent = stripeId(setup.id, 'seti_');
        if (typeof setup.client_secret !== 'string' || !setup.client_secret.startsWith(`${intent}_secret_`)) {
          throw new BillingError('billing_review_required', 409);
        }
        return json({
          test_mode: false, kind: 'setup', intent_id: intent,
          client_secret: setup.client_secret, publishable_key: config.publishableKey,
        });
      }

      const setup = await api.stripe(`setup_intents/${reference}`);
      verifyOwnership(setup, customer);
      const metadata = object(setup.metadata);
      const now = Math.floor(Date.now() / 1000);
      if (setup.id !== reference || setup.status !== 'succeeded' || setup.usage !== 'off_session' ||
          typeof setup.created !== 'number' || setup.created > now || now - setup.created > 900 ||
          metadata.app !== 'hocalist' || metadata.billing_mode !== 'live' ||
          metadata.purpose !== 'subscription_card_update' || metadata.membership_id !== membership ||
          metadata.subscription_id !== subscriptionId) {
        throw new BillingError('card_setup_unverified', 409);
      }
      const card = stripeId(id(setup.payment_method), 'pm_');
      const method = await api.stripe(`payment_methods/${card}`);
      verifyOwnership(method, customer);
      if (method.id !== card || method.type !== 'card') throw new BillingError('card_setup_unverified', 409);

      const updated = await api.stripe(`subscriptions/${subscriptionId}`, {
        default_payment_method: card,
        proration_behavior: 'none',
      }, `hocalist-live-card-update-${reference}`);
      verifyOwnership(updated, customer);
      if (updated.id !== subscriptionId || id(updated.default_payment_method) !== card) {
        throw new BillingError('card_setup_unverified', 409);
      }
      return json({ test_mode: false, card_updated: true });
    } catch (error) {
      return failure(error);
    }
  };
}
