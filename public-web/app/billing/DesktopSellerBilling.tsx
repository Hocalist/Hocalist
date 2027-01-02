'use client';

import { useEffect, useRef, useState, type FormEvent } from 'react';
import type { BillingMode } from '../lib/desktop-billing';

type Plan = 'pro' | 'elite';
type Subscription = {
  plan: Plan; status: string; period_end?: number; cancel_at_period_end?: boolean; checkout_id?: string;
};
type Sheet = {
  kind: 'setup' | 'payment'; intent_id: string; client_secret: string; publishable_key: string; checkout_id?: string;
};
type Reply = Partial<Sheet> & {
  test_mode: boolean; subscription?: Subscription | null; trial_available?: boolean;
  balance_minor?: number; credited?: boolean; state?: string;
  benefits?: { plan: 'free' | Plan; middle: number; high: number; remaining: number; leads: number };
};
type PaymentStep = { sheet: Sheet; purpose: 'subscription' | 'invoice' | 'credits'; cardId?: string };
type Card = { mount: (element: HTMLElement) => void; destroy: () => void; on: (name: 'ready', callback: () => void) => void };
type Stripe = {
  elements: () => { create: (type: 'card') => Card };
  confirmCardSetup: (secret: string, data: {payment_method:{card:Card}}) => Promise<{error?:{message?:string};setupIntent?:{status:string;payment_method?:string | {id:string}}}>;
  confirmCardPayment: (secret: string, data?: {payment_method:string | {card:Card}}) => Promise<{error?:{message?:string};paymentIntent?:{status:string}}>;
};

let stripeLoader: Promise<(key: string) => Stripe> | undefined;
function loadStripe() {
  if (!stripeLoader) stripeLoader = new Promise((resolve, reject) => {
    const host = window as typeof window & { Stripe?: (key: string) => Stripe };
    if (host.Stripe) { resolve(host.Stripe); return; }
    const script = document.createElement('script');
    script.src = 'https://js.stripe.com/v3/';
    script.onload = () => host.Stripe ? resolve(host.Stripe) : reject(new Error('Stripe did not load.'));
    script.onerror = () => reject(new Error('Stripe did not load.'));
    document.head.append(script);
  }).catch(error => {
    stripeLoader = undefined;
    throw error;
  }) as Promise<(key: string) => Stripe>;
  return stripeLoader;
}

function asSheet(data: Reply): Sheet | null {
  return (data.kind === 'setup' || data.kind === 'payment') && data.intent_id && data.client_secret && data.publishable_key
    ? { kind:data.kind, intent_id:data.intent_id, client_secret:data.client_secret,
        publishable_key:data.publishable_key, checkout_id:data.checkout_id }
    : null;
}

function cents(value: string): number | null {
  const input = value.trim();
  if (!/^\d{1,6}(\.\d{1,2})?$/.test(input)) return null;
  const amount = Math.round(Number(input) * 100);
  return amount > 0 ? amount : null;
}

const fee = { pro: '$15.00', elite: '$30.00' };
const planName = { pro: 'Pro', elite: 'Elite' };
const errors: Record<string, string> = {
  billing_access_denied: 'This account does not have access to seller billing here.',
  trial_unavailable: 'This account isn’t eligible for another free trial.',
  subscription_exists: 'This account already has a subscription. Refresh to see the current plan.',
  checkout_closed: 'This checkout has closed. Refresh billing before trying again.',
  billing_review_required: 'Billing needs review before you can continue. Contact Support.',
};

export default function DesktopSellerBilling({ mode }: { mode: BillingMode }) {
  const [details, setDetails] = useState<Reply | null>(null);
  const [balance, setBalance] = useState<number | null>(null);
  const [benefits, setBenefits] = useState<Reply['benefits']>();
  const [notice, setNotice] = useState('');
  const [plan, setPlan] = useState<Plan>('pro');
  const [amount, setAmount] = useState('20.00');
  const [step, setStep] = useState<PaymentStep | null>(null);
  const [pendingCredit, setPendingCredit] = useState<string | null>(null);
  const [cancelOpen, setCancelOpen] = useState(false);
  const [busy, setBusy] = useState(false);
  const [cardReady, setCardReady] = useState(false);
  const lock = useRef(false);
  const gateway = useRef<Stripe | null>(null);
  const card = useRef<Card | null>(null);
  const slot = useRef<HTMLDivElement | null>(null);
  const retry = useRef<{ action: string; key: string } | null>(null);

  async function call(body: Record<string, unknown>): Promise<Reply> {
    const response = await fetch('/api/billing/desktop', {
      method:'POST', headers:{'Content-Type':'application/json'}, body:JSON.stringify(body),
      cache:'no-store', signal:AbortSignal.timeout(15000),
    });
    const data = await response.json().catch(() => null);
    if (response.status === 401) throw new Error('Sign in to your seller account to continue.');
    if (!response.ok || !data?.ok || data.data?.test_mode !== (mode === 'test')) {
      throw new Error(errors[data?.code] ?? 'Could not verify billing. Refresh before trying a new payment.');
    }
    return data.data as Reply;
  }

  async function refresh() {
    const [subscription, wallet] = await Promise.all([call({action:'status'}), call({action:'wallet'})]);
    setDetails(subscription);
    setBalance(wallet.balance_minor ?? null);
    setBenefits(wallet.benefits);
  }

  function key(action: string) {
    if (retry.current?.action !== action) retry.current = { action, key:crypto.randomUUID() };
    return retry.current.key;
  }

  async function run(work: () => Promise<void>) {
    if (lock.current) return;
    lock.current = true;
    setBusy(true);
    setNotice('');
    try { await work(); }
    catch (error) { setNotice(error instanceof Error ? error.message : 'Billing could not be verified.'); }
    finally { lock.current = false; setBusy(false); }
  }

  useEffect(() => { void run(refresh); }, []);

  useEffect(() => {
    if (!step) return;
    let disposed = false;
    let element: Card | null = null;
    setCardReady(false);
    void loadStripe().then(create => {
      if (disposed) return;
      const stripe = create(step.sheet.publishable_key);
      gateway.current = stripe;
      if (step.purpose === 'invoice' || step.cardId) { setCardReady(true); return; }
      if (!slot.current) throw new Error('Could not open the card form.');
      element = stripe.elements().create('card');
      element.on('ready', () => { if (!disposed) setCardReady(true); });
      element.mount(slot.current);
      card.current = element;
    }).catch(() => { if (!disposed) setNotice('Could not load the Stripe card form. Close it and try again.'); });
    return () => {
      disposed = true;
      element?.destroy();
      card.current = null;
      gateway.current = null;
    };
  }, [step]);

  function begin(choice: 'trial' | 'pay_now') {
    void run(async () => {
      const data = await call({ action:'start_subscription', plan, choice, request_key:key(`${plan}:${choice}`) });
      const sheet = asSheet(data);
      if (sheet?.kind !== 'setup') throw new Error('Could not verify the subscription card setup.');
      retry.current = null;
      setStep({ sheet, purpose:'subscription' });
    });
  }

  function buyCredits(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const amountMinor = cents(amount);
    if (amountMinor === null) { setNotice('Enter a valid USD amount.'); return; }
    void run(async () => {
      const data = await call({ action:'credit_begin', amount_minor:amountMinor, request_key:key(`credits:${amountMinor}`) });
      const sheet = asSheet(data);
      retry.current = null;
      if (sheet?.kind === 'payment') setStep({ sheet, purpose:'credits' });
      else if (data.intent_id) { setPendingCredit(data.intent_id); setNotice('Your payment is awaiting confirmation.'); }
      else throw new Error('Could not verify the credit checkout.');
    });
  }

  function submitCard(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const stripe = gateway.current;
    const cardElement = card.current;
    if (!step || !stripe) return;
    void run(async () => {
      if (step.purpose === 'subscription') {
        let cardId = step.cardId;
        if (!cardId) {
          if (!cardElement) throw new Error('The card form is still loading.');
          const result = await stripe.confirmCardSetup(step.sheet.client_secret, {payment_method:{card:cardElement}});
          if (result.error || result.setupIntent?.status !== 'succeeded') {
            throw new Error(result.error?.message ?? 'Card setup is awaiting confirmation.');
          }
          const method = result.setupIntent.payment_method;
          cardId = typeof method === 'string' ? method : method?.id;
          if (!cardId || !/^pm_[A-Za-z0-9]+$/.test(cardId)) throw new Error('Stripe did not return the saved card.');
          setStep({ ...step, cardId });
        }
        const data = await call({action:'finish_subscription',intent_id:step.sheet.intent_id});
        const sheet = asSheet(data);
        if (sheet?.kind === 'payment') { setStep({sheet,purpose:'invoice',cardId}); return; }
        setStep(null);
        await refresh();
        setNotice('Subscription status refreshed.');
        return;
      }
      if (step.purpose === 'credits' && !cardElement) throw new Error('The card form is still loading.');
      const method = step.purpose === 'credits' && cardElement ? {card:cardElement} : step.cardId;
      const result = await stripe.confirmCardPayment(step.sheet.client_secret,
        method ? {payment_method:method} : undefined);
      if (result.error) throw new Error(result.error.message ?? 'Stripe could not confirm payment.');
      if (!['succeeded','processing'].includes(result.paymentIntent?.status ?? '')) {
        throw new Error('Payment is awaiting confirmation.');
      }
      setStep(null);
      if (step.purpose === 'credits') {
        setPendingCredit(step.sheet.intent_id);
        setNotice('Payment submitted. Hocalist adds credits after the payment is verified.');
      } else {
        await refresh();
        setNotice('Payment submitted. Check the subscription status for confirmation.');
      }
    });
  }

  function checkCredits() {
    if (!pendingCredit) return;
    void run(async () => {
      const credit = await call({action:'credit_status',intent_id:pendingCredit});
      await refresh();
      if (credit.credited) {
        setPendingCredit(null);
        setNotice('HocaCredits were added to your wallet.');
      } else if (credit.state === 'expired') {
        setPendingCredit(null);
        setNotice('That checkout expired.');
      } else setNotice('Payment is still awaiting confirmation.');
    });
  }

  function resumeInvoice() {
    void run(async () => {
      const checkout = details?.subscription?.checkout_id;
      const data = await call(mode === 'live'
        ? {action:'complete_payment',checkout_id:checkout}
        : {action:'complete_payment'});
      const sheet = asSheet(data);
      if (sheet?.kind === 'payment') setStep({sheet,purpose:'invoice'});
      else await refresh();
    });
  }

  function closeCard() {
    if (!step) return;
    void run(async () => {
      if (mode === 'live' && step.purpose === 'subscription' && !step.cardId && step.sheet.checkout_id) {
        await call({action:'discard_subscription_setup',checkout_id:step.sheet.checkout_id});
      }
      setStep(null);
    });
  }

  const subscription = details?.subscription;
  const renewal = subscription?.period_end
    ? new Intl.DateTimeFormat(undefined,{dateStyle:'medium'}).format(subscription.period_end * 1000)
    : null;

  return <section className="page-section billing-section">
    <div className="section-heading">
      <p className="eyebrow">Plans &amp; credits</p>
      <h1>Seller billing</h1>
      <a href="/dashboard">Back to My Hocalist</a>
    </div>
    {mode === 'test' && <p className="billing-preview-banner" role="note">Stripe test mode. Use test card details.</p>}
    {notice && <p role="status">{notice}</p>}
    {!details && <button className="button secondary" type="button" disabled={busy} onClick={() => void run(refresh)}>
      {busy ? 'Checking billing…' : 'Refresh billing'}
    </button>}
    {details && <>
      <section className="billing-card">
        <h2>Seller subscription</h2>
        {subscription ? <>
          <p>{planName[subscription.plan]} · {subscription.status === 'trialing' ? 'Free trial' : subscription.status === 'incomplete' ? 'Payment due' : subscription.status.replaceAll('_',' ')}</p>
          {renewal && <p>{subscription.cancel_at_period_end
            ? `Access ends ${renewal}. Your plan won’t renew.`
            : `Next renewal ${renewal}.`}</p>}
          {subscription.status === 'incomplete' &&
            <button className="button primary" type="button" disabled={busy || !!step} onClick={resumeInvoice}>Complete payment</button>}
          {['active','trialing','past_due'].includes(subscription.status) && !subscription.cancel_at_period_end &&
            <button className="button secondary" type="button" disabled={busy || !!step} onClick={() => setCancelOpen(true)}>Cancel renewal</button>}
          {cancelOpen && <div className="billing-card" aria-label="Confirm cancellation">
            <p>Stop renewal? Your plan stays active until the current trial or billing period ends.</p>
            <button className="button primary" type="button" disabled={busy} onClick={() => void run(async () => {
              await call({action:'cancel_subscription',request_key:key('cancel')});
              retry.current = null;
              setCancelOpen(false);
              await refresh();
            })}>Confirm cancellation</button>
            <button className="button secondary" type="button" disabled={busy} onClick={() => setCancelOpen(false)}>Keep plan</button>
          </div>}
        </> : <>
          <label>Seller plan <select disabled={busy || !!step} value={plan} onChange={event => setPlan(event.target.value as Plan)}>
            <option value="pro">Pro · $15/month</option><option value="elite">Elite · $30/month</option>
          </select></label>
          <div className="billing-actions">
            {details.trial_available && <button className="button secondary" type="button" disabled={busy || !!step} onClick={() => begin('trial')}>
              Start 14-day trial · $0 today
            </button>}
            <button className="button primary" type="button" disabled={busy || !!step} onClick={() => begin('pay_now')}>
              Pay now · {fee[plan]} today
            </button>
          </div>
          <p>Plans renew monthly unless canceled. A trial requires a card and renews at {fee[plan]} a month after 14 days.</p>
        </>}
      </section>
      <section className="billing-card" id="desktop-credits">
        <h2>HocaCredits</h2>
        {mode === 'live' && <p>1 HC = $2. Your available balance excludes reserved credits.</p>}
        <p>{balance === null ? 'Balance unavailable' : `${(balance / 100).toLocaleString('en-US', {
          minimumFractionDigits: 2, maximumFractionDigits: 6 })} HC available`}</p>
        {benefits && <>
          <p>{benefits.plan === 'free' ? 'Free' : planName[benefits.plan]} · {benefits.remaining} of {benefits.leads} complimentary leads left this month for requests up to $100.</p>
          <p>For requests up to $400, save {benefits.middle}% on fees with a $20–$39.99 deposit or {benefits.high}% with $40 or more.</p>
        </>}
        <form onSubmit={buyCredits}>
          <label>Top-up amount (USD) <input inputMode="decimal" value={amount} disabled={busy || !!step || !!pendingCredit} onChange={event => setAmount(event.target.value)} required /></label>
          {mode === 'live' && cents(amount) !== null && <p>You’ll receive {Number(cents(amount)) / 200} HC.</p>}
          <button className="button primary" type="submit" disabled={busy || !!step || !!pendingCredit}>Add HocaCredits</button>
        </form>
        {pendingCredit && <button className="button secondary" type="button" disabled={busy} onClick={checkCredits}>Check payment and refresh balance</button>}
      </section>
      {step && <section className="billing-card" aria-label="Stripe payment form">
        <h2>{step.purpose === 'subscription' ? 'Set up your card' : 'Confirm payment'}</h2>
        <form onSubmit={submitCard}>
          {step.purpose === 'invoice' ? <p>Stripe will ask your bank to confirm the card you saved.</p> :
            !step.cardId && <div ref={slot} aria-label="Card details" />}
          <div className="billing-actions">
            <button className="button primary" type="submit" disabled={busy || !cardReady}>
              {step.purpose === 'subscription' ? 'Continue with this card' : 'Confirm payment'}
            </button>
            <button className="button secondary" type="button" disabled={busy} onClick={closeCard}>Close checkout</button>
          </div>
        </form>
      </section>}
    </>}
  </section>;
}
