import Stripe from 'npm:stripe@22.6.2';

import { sharedBillingAccount } from '../_shared/stripe-test-project.ts';
export const account = sharedBillingAccount;
const types = new Set([
  'checkout.session.completed', 'checkout.session.async_payment_succeeded',
  'checkout.session.async_payment_failed', 'customer.subscription.created',
  'customer.subscription.updated', 'customer.subscription.deleted',
  'invoice.paid', 'invoice.payment_failed', 'charge.refunded',
  'charge.dispute.created', 'charge.dispute.closed',
]);
const paygoTypes = new Set(['payment_intent.succeeded','payment_intent.payment_failed','payment_intent.processing','payment_intent.canceled']);
type ModeReceipt<Live extends boolean> = {
  p_account: string; p_event_id: string; p_type: string;
  p_object_id: string; p_created: number; p_livemode: Live;
};
export type Receipt = ModeReceipt<false>;
export type LiveReceipt = ModeReceipt<true> & {
  p_customer_id: string | null;
  p_checkout_id: string | null;
  p_charge_id: string | null;
};
const reply = (status: number, value: string) => new Response(value, {
  status, headers: { 'Content-Type': 'text/plain', 'Cache-Control': 'no-store' },
});

type SignedEventOptions = {
  expectedAccount?: string;
  signingSecret: string;
};

export function createHandler(options: SignedEventOptions & {
  receive: (receipt: Receipt) => Promise<void>;
  receivePaygo?: (receipt: Receipt) => Promise<void>;
}) {
  return createSignedHandler(false, options, async (receipt, _object, paygo) => {
    await (paygo ? options.receivePaygo! : options.receive)(receipt);
  }, !!options.receivePaygo);
}

export function createLiveHandler(options: Required<SignedEventOptions> & {
  receive: (receipt: LiveReceipt) => Promise<boolean>;
}) {
  return createSignedHandler(true, options, (receipt, object) => {
    const customer = providerId(object.customer, /^cus_[A-Za-z0-9]+$/);
    const charge = providerId(object.charge, /^ch_[A-Za-z0-9]+$/);
    const checkout = object.metadata?.app === 'hocalist' &&
        object.metadata?.billing_mode === 'live' &&
        typeof object.metadata?.checkout_id === 'string' &&
        /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/.test(object.metadata.checkout_id)
      ? object.metadata.checkout_id : null;
    return options.receive({ ...receipt, p_customer_id: customer, p_checkout_id: checkout, p_charge_id: charge });
  });
}

type StripeObject = {
  id?: unknown; livemode?: unknown; customer?: unknown; charge?: unknown;
  metadata?: { app?: unknown; kind?: unknown; checkout_id?: unknown; billing_mode?: unknown };
};

function providerId(value: unknown, pattern: RegExp): string | null {
  const id = value && typeof value === 'object' && 'id' in value ? value.id : value;
  return typeof id === 'string' && pattern.test(id) ? id : null;
}

function createSignedHandler<Live extends boolean>(
  liveMode: Live,
  options: SignedEventOptions,
  receive: (receipt: ModeReceipt<Live>, object: StripeObject, paygo: boolean) => Promise<void | boolean>,
  allowPaygo = false,
) {
  // Signature verification requires no Stripe API key or network request.
  const stripe = new Stripe('sk_test_unused_signature_verification_only');
  const expectedAccount = options.expectedAccount ?? account;
  return async (request: Request): Promise<Response> => {
    if (request.method !== 'POST') return reply(405, 'method not allowed');
    if (!options.signingSecret.startsWith('whsec_')) return reply(503, 'configuration unavailable');
    const signature = request.headers.get('stripe-signature');
    if (!signature) return reply(400, 'invalid signature');
    // Enforce the limit while streaming; Content-Length is untrusted/optional.
    const reader = request.body?.getReader();
    if (!reader) return reply(400, 'missing body');
    const chunks: Uint8Array[] = [];
    let size = 0;
    try {
      while (true) {
        const {value, done} = await reader.read();
        if (done) break;
        size += value.byteLength;
        if (size > 262144) { await reader.cancel(); return reply(413, 'payload too large'); }
        chunks.push(value);
      }
    } catch { return reply(400, 'invalid body'); }
    const bytes = new Uint8Array(size);
    let offset = 0;
    for (const chunk of chunks) { bytes.set(chunk, offset); offset += chunk.byteLength; }
    let event: Stripe.Event;
    try {
      event = await stripe.webhooks.constructEventAsync(
        new TextDecoder('utf-8', {fatal:true}).decode(bytes), signature,
        options.signingSecret, 300, Stripe.createSubtleCryptoProvider(),
      );
    } catch { return reply(400, 'invalid signature'); }
    if (!event || typeof event !== 'object' || event.livemode !== liveMode || (event.account && event.account !== expectedAccount)) {
      return reply(400, 'wrong account or mode');
    }
    const paygo = paygoTypes.has(event.type) && allowPaygo;
    const nativeCredit = liveMode && event.type === 'payment_intent.succeeded';
    if (!types.has(event.type) && !paygo && !nativeCredit && !(liveMode && event.type === 'checkout.session.expired')) {
      return reply(200, 'ignored');
    }
    const object = event.data?.object as StripeObject | undefined;
    if (!/^evt_[A-Za-z0-9]+$/.test(event.id) || !Number.isSafeInteger(event.created) || event.created<=0 ||
      typeof object?.id !== 'string' || object.id.length<3 || object.id.length>255 ||
      (liveMode ? object.livemode === false : object.livemode === true)) {
      return reply(400, 'invalid event');
    }
    if (paygo && (object.metadata?.app !== 'hocalist' || object.metadata?.kind !== 'paygo_targeting')) return reply(200,'ignored');
    if (nativeCredit && (object.livemode !== true || object.metadata?.app !== 'hocalist' ||
        object.metadata?.billing_mode !== 'live' || object.metadata?.kind !== 'native_credit_deposit')) {
      return reply(200, 'ignored');
    }
    try {
      const included = await receive({p_account:expectedAccount,p_event_id:event.id,p_type:event.type,
        p_object_id:object.id,p_created:event.created,p_livemode:liveMode}, object, paygo);
      if (included === false) return reply(200, 'ignored');
    } catch { return reply(503, 'receipt unavailable'); }
    // Acknowledge only after durable insert. Processing is a separate worker.
    return reply(200, 'received');
  };
}
