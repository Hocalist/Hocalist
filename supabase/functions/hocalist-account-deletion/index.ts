import { liveBackend } from '../_shared/stripe-test-billing.ts';
import { createDeletionHandler } from './handler.ts';

Deno.serve(createDeletionHandler({
  enabled: Deno.env.get('HOCALIST_VERIFIED_DELETION_ENABLED') === 'true',
  prices: {
    pro: Deno.env.get('HOCALIST_STRIPE_LIVE_PRO_MONTHLY_PRICE') ?? '',
    elite: Deno.env.get('HOCALIST_STRIPE_LIVE_ELITE_MONTHLY_PRICE') ?? '',
  },
}, liveBackend));
