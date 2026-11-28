import Stripe from 'npm:stripe@22.6.2';
import { createFinanceReconciler } from './handler.ts';
import { createChargeCosts } from './charge-costs.ts';

const account = Deno.env.get('HOCALIST_FINANCE_STRIPE_ACCOUNT') ?? '';
const secret = Deno.env.get('HOCALIST_FINANCE_WEBHOOK_SECRET') ?? '';
const stripeKey = Deno.env.get('HOCALIST_FINANCE_STRIPE_READ_KEY') ?? '';
const project = Deno.env.get('SUPABASE_URL') ?? '';
const service = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';
const configured = /^acct_[A-Za-z0-9]+$/.test(account) && stripeKey.startsWith('rk_live_') &&
  secret.startsWith('whsec_') && !!service && project.startsWith('https://') &&
  project === Deno.env.get('HOCALIST_FINANCE_PROJECT_URL');

const verifier = new Stripe('sk_test_placeholder_signature_verification');
const transport = {
  async verify(request: Request) {
    const signature = request.headers.get('stripe-signature');
    const reader = request.body?.getReader();
    if (!signature || !reader) throw Error('missing_signature');
    const bytes = new Uint8Array(262144);
    let length = 0;
    try {
      while (true) {
        const next = await reader.read();
        if (next.done) break;
        if (length + next.value.length > bytes.length) {
          await reader.cancel();
          throw Error('oversize_event');
        }
        bytes.set(next.value, length);
        length += next.value.length;
      }
    } finally {
      reader.releaseLock();
    }
    return verifier.webhooks.constructEventAsync(
      new TextDecoder('utf-8', { fatal: true }).decode(bytes.subarray(0, length)), signature,
      secret, 300, Stripe.createSubtleCryptoProvider(),
    );
  },
  async stripe(path: string) {
    const response = await fetch(`https://api.stripe.com/v1/${path}`, {
      method: 'GET',
      headers: {
        Authorization: `Bearer ${stripeKey}`, 'Stripe-Account': account,
        'Stripe-Version': '2025-03-31.basil',
      },
      signal: AbortSignal.timeout(7000),
    });
    if (!response.ok) throw Error('stripe_unavailable');
    return response.json();
  },
  async rpc(name: string, params: Record<string, unknown>) {
    const response = await fetch(`${project}/rest/v1/rpc/${name}`, {
      method: 'POST',
      headers: {
        apikey: service, Authorization: `Bearer ${service}`,
        'Content-Type': 'application/json', 'Content-Profile': 'hocalist',
      },
      body: JSON.stringify(params), signal: AbortSignal.timeout(4000),
    });
    if (!response.ok) throw Error('reporting_database_unavailable');
    return response.status === 204 ? null : response.json();
  },
};
const handle = createFinanceReconciler({
  account,
  ...transport,
  record: params => transport.rpc('admin_finance_reconcile_subscription', params),
  costs: createChargeCosts(account, transport.stripe, transport.rpc),
});

Deno.serve(request => configured ? handle(request) : new Response('unconfigured', { status: 503 }));
