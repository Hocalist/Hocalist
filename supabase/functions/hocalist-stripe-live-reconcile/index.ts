import { liveBackend } from '../_shared/stripe-test-billing.ts';
import { createLiveReconcileHandler } from './handler.ts';

Deno.serve(createLiveReconcileHandler(liveBackend, {
  pro: Deno.env.get('HOCALIST_STRIPE_LIVE_PRO_MONTHLY_PRICE') ?? '',
  elite: Deno.env.get('HOCALIST_STRIPE_LIVE_ELITE_MONTHLY_PRICE') ?? '',
}));
