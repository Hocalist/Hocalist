import { createLiveHandler } from '../hocalist-stripe-test-webhook/handler.ts';
import { sharedBillingAccount, sharedProject } from '../_shared/stripe-test-project.ts';

const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';
const configured = Deno.env.get('SUPABASE_URL') === sharedProject && serviceKey !== '';

Deno.serve(createLiveHandler({
  expectedAccount: sharedBillingAccount,
  signingSecret: configured ? Deno.env.get('HOCALIST_STRIPE_LIVE_WEBHOOK_SECRET') ?? '' : '',
  async receive(receipt) {
    const response = await fetch(`${sharedProject}/rest/v1/rpc/receive_stripe_live_billing_event`, {
      method: 'POST',
      headers: {
        apikey: serviceKey,
        Authorization: `Bearer ${serviceKey}`,
        'Content-Type': 'application/json',
        'Content-Profile': 'hocalist',
      },
      body: JSON.stringify(receipt),
      signal: AbortSignal.timeout(10000),
    });
    if (!response.ok) throw new Error('receipt unavailable');
    const included = await response.json();
    if (typeof included !== 'boolean') throw new Error('invalid receipt response');
    return included;
  },
}));
