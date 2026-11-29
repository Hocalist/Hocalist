import { liveBackend } from '../_shared/stripe-test-billing.ts';
import { createNativeBillingHandler } from './handler.ts';

Deno.serve(createNativeBillingHandler({
  enabled: Deno.env.get('HOCALIST_STRIPE_NATIVE_LIVE_ENABLED') === 'true',
  publishableKey: Deno.env.get('HOCALIST_STRIPE_LIVE_PUBLISHABLE_KEY') ?? '',
  prices: {
    pro: Deno.env.get('HOCALIST_STRIPE_LIVE_PRO_MONTHLY_PRICE') ?? '',
    elite: Deno.env.get('HOCALIST_STRIPE_LIVE_ELITE_MONTHLY_PRICE') ?? '',
  },
}, liveBackend));
