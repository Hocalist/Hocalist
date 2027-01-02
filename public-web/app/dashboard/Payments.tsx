'use client';

import { createContext, useContext, useEffect, useRef, useState, type ReactNode } from 'react';
import { fixedAmount, provider, providers, usd, type Checkout, type Invoice, type PaymentLink } from '../lib/payment-links';
import type { DashboardRole } from '../lib/marketplace-dashboard';
import './payments.css';

async function payment<T>(role: DashboardRole, action: string, values: Record<string, unknown> = {}, signal?: AbortSignal): Promise<T> {
  const response = await fetch('/api/dashboard/commerce', {
    method: 'POST', headers: { 'Content-Type': 'application/json' }, cache: 'no-store',
    body: JSON.stringify({ role, action, ...values }), signal,
  });
  const result = await response.json();
  if (response.status === 401) throw Error('Sign in to continue.');
  if (!response.ok || !result.ok) throw Error(result.message || 'Could not check this payment. Try again.');
  return result.data;
}

type Library = { eligible: boolean; links: PaymentLink[]; scope: string };
const draftKey = (scope: string) => 'hocalist:payment-link:' + scope;

export function ResumePaymentLink({ open }: { open: () => void }) {
  const [draft, setDraft] = useState('');
  useEffect(() => {
    try {
      if (!Object.keys(sessionStorage).some(key => key.startsWith('hocalist:payment-link:'))) return;
    } catch { return; }
    const controller = new AbortController();
    payment<Library>('seller', 'links', {}, controller.signal).then(data => {
      if (!controller.signal.aborted && data.eligible && sessionStorage.getItem(draftKey(data.scope))) setDraft(data.scope);
    }).catch(() => {});
    return () => controller.abort();
  }, []);
  return draft ? <section className="dashboard-card dashboard-overview-panel">
    <h2>Finish your payment link</h2>
    <div className="payment-actions">
      <button type="button" className="button primary" onClick={open}>Continue</button>
      <button type="button" className="button secondary" onClick={() => setDraft('')}>Finish later</button>
    </div>
  </section> : null;
}
export function PaymentLinks({ price, selected, onSelect }: {
  price?: string; selected?: string | null; onSelect?: (link: string | null) => void;
}) {
  const [library, setLibrary] = useState<Library>();
  const [creating, setCreating] = useState(false);
  const [show, setShow] = useState(false);
  const [info, setInfo] = useState(false);
  const [leaving, setLeaving] = useState<typeof providers[number]>();
  const [label, setLabel] = useState('');
  const [url, setUrl] = useState('');
  const [amount, setAmount] = useState('');
  const [message, setMessage] = useState('');
  const [busy, setBusy] = useState(false);
  const dialog = useRef<HTMLDialogElement>(null);
  useEffect(() => {
    const controller = new AbortController();
    payment<Library>('seller', 'links', {}, controller.signal).then(data => {
      if (controller.signal.aborted) return;
      setLibrary(data);
      if (!data.eligible) return;
      const saved = sessionStorage.getItem(draftKey(data.scope));
      if (!saved) return;
      const draft = JSON.parse(saved);
      if (typeof draft.label === 'string' && draft.label.trim() && typeof draft.url === 'string' && typeof draft.amount === 'string') {
        setLabel(draft.label); setUrl(draft.url); setAmount(draft.amount); setCreating(true);
      }
    })
      .catch(() => { if (!controller.signal.aborted) setMessage('Could not load saved links.'); });
    return () => controller.abort();
  }, []);
  useEffect(() => {
    if (!library?.eligible || !creating) return;
    try {
      if (label.trim()) sessionStorage.setItem(draftKey(library.scope), JSON.stringify({ label, url, amount }));
      else sessionStorage.removeItem(draftKey(library.scope));
    } catch { setMessage('This browser blocked draft storage. Keep this tab open.'); }
  }, [library, creating, label, url, amount]);
  if (!library?.eligible) return message ? <p role="alert">{message}</p> :
    library && !onSelect ? <p>Payment links require Pro or Elite. <a href="/billing?desktop=1">View plans</a></p> : null;
  const total = fixedAmount(price ?? '');
  const links = library.links.filter(link => !onSelect || (total && (link.amount === null || link.amount === total)));
  const current = library.links.find(link => link.id === selected);
  async function save() {
    if (busy) return;
    setBusy(true);
    setMessage('');
    try {
      const saved = await payment<Library>('seller', 'save', { label, url: url.trim(), price: amount });
      if (!saved.eligible) throw Error('Payment links require Pro or Elite.');
      setLibrary(saved);
      try { sessionStorage.removeItem(draftKey(saved.scope)); } catch { /* Storage can be disabled. */ }
      const match = saved.links.find(link => link.url === url.trim() && link.label === label.trim() && link.amount === fixedAmount(amount));
      if (match && onSelect && total && (match.amount === total || match.amount === null)) onSelect(match.id);
      setCreating(false);
      setShow(true);
      setLabel('');
      setUrl('');
      setMessage('Payment link saved.');
    } catch (error) { setMessage((error as Error).message); }
    finally { setBusy(false); }
  }
  return <section className="dashboard-confirm payment-links">
    <h3>{onSelect ? 'Payment link (optional)' : 'Saved payment links'}</h3>
    {onSelect && !total && <p>Enter a fixed listing price to attach a link.</p>}
    {selected && <p>{current && links.includes(current) ? current.label : 'Choose a link matching the current price or remove it.'}
      <button type="button" className="dashboard-close" onClick={() => onSelect?.(null)}>Remove from listing</button></p>}
    <div className="payment-actions">
      <button type="button" className="button primary" onClick={() => {
        setCreating(!creating); if (!label) setAmount(total ? (total / 100).toFixed(2) : ''); setMessage('');
      }}>{creating ? 'Close editor' : 'Create Payment Link'}</button>
      <button type="button" className="button secondary" aria-expanded={show} onClick={() => setShow(!show)}>Search saved links</button>
    </div>
    {creating && <div className="payment-editor">
      <label>Link name<input value={label} onChange={event => setLabel(event.target.value)} maxLength={80} /></label>
      <label>Checkout link<span className="payment-url"><input value={url} onChange={event => setUrl(event.target.value)} maxLength={300} />
        <button type="button" aria-label="Supported payment providers" aria-expanded={info} onClick={() => setInfo(!info)}>ⓘ</button></span></label>
      {info && <div><strong>Choose your provider</strong><p>Only these checkout link formats are accepted.</p>
        {providers.map(row => <div key={row.name} className="payment-provider">
          <button className="dashboard-close" type="button" onClick={() => { setUrl(row.prefix); setInfo(false); }}>
            {row.name}<small>{row.prefix}</small></button>
          <button className="button secondary" type="button" onClick={() => { setLeaving(row); dialog.current?.showModal(); }}>Open</button>
        </div>)}
      </div>}
      <label>Fixed amount (USD)<input value={amount} onChange={event => setAmount(event.target.value)} inputMode="decimal" placeholder="Leave blank for a flexible amount" /></label>
      <button type="button" className="button primary" disabled={busy || !label.trim() || !provider(url.trim()) || (!!amount && !fixedAmount(amount))}
        onClick={save}>Save payment link</button>
    </div>}
    {show && <div className="payment-list">
      {!links.length && <p>No matching links.</p>}
      {links.map(link => <div className="payment-provider" key={link.id}>
        <span>{link.label}<small>{provider(link.url)?.name} · {link.amount ? usd(link.amount) : 'Flexible amount'}</small></span>
        {onSelect && <button type="button" className="button secondary" onClick={() => onSelect(link.id)}>{selected === link.id ? 'Attached' : 'Attach'}</button>}
        {!onSelect && <button type="button" className="dashboard-close" disabled={busy} onClick={async () => {
          if (!window.confirm('Remove this saved link? Listings that use it will lose their Buy button.')) return;
          setBusy(true);
          try { setLibrary(await payment<Library>('seller', 'remove', { id: link.id })); }
          catch (error) { setMessage((error as Error).message); }
          finally { setBusy(false); }
        }}>Remove</button>}
      </div>)}
    </div>}
    {message && <p role="status">{message}</p>}
    <dialog className="dashboard-photo-modal payment-dialog" ref={dialog}>
      <h3>Open {leaving?.name}?</h3>
      <p>You’re about to open {leaving?.name} to get a payment link. Keep Hocalist open, then come back and paste your link. Make sure the price matches.</p>
      <div className="payment-actions"><button className="button secondary" type="button" onClick={() => dialog.current?.close()}>Cancel</button>
        <a className="button primary" href={leaving?.home} target="_blank" rel="noopener noreferrer" onClick={() => dialog.current?.close()}>Continue</a></div>
    </dialog>
  </section>;
}

function Handoff({ checkout, early, onOpen, onReport, close }: {
  checkout: Pick<Checkout, 'provider' | 'domain' | 'amount' | 'flexible'>; early?: boolean;
  onOpen: (approval: string) => Promise<{ url: string }>; onReport: () => Promise<unknown>; close: () => void;
}) {
  const [approval, setApproval] = useState('');
  const [error, setError] = useState('');
  const [reported, setReported] = useState(false);
  const [busy, setBusy] = useState(false);
  const dialog = useRef<HTMLDialogElement>(null);
  useEffect(() => { dialog.current?.showModal(); }, []);
  async function proceed() {
    if (busy) return;
    setBusy(true);
    const tab = window.open('about:blank', '_blank');
    if (!tab) { setError('Allow pop-ups for Hocalist and try again.'); setBusy(false); return; }
    tab.opener = null;
    try {
      const result = await onOpen(approval);
      if (provider(result.url)?.name !== checkout.provider || new URL(result.url).hostname !== checkout.domain)
        throw Error('The checkout changed. Review it again.');
      if (tab.closed) throw Error('The checkout tab was closed. Try again.');
      tab.location.replace(result.url);
      close();
    } catch (problem) { tab.close(); setError((problem as Error).message); }
    finally { setBusy(false); }
  }
  return <dialog ref={dialog} className="dashboard-photo-modal payment-dialog" onCancel={event => {
    event.preventDefault(); if (!busy) close();
  }}>
    <h3>Leaving Hocalist</h3>
    <p>You’re opening the seller’s {checkout.provider} checkout at {checkout.domain}. Check the total of <strong>{usd(checkout.amount)}</strong> before paying.</p>
    {checkout.flexible && <p>Enter the agreed amount at checkout.</p>}
    <p>For payment issues, contact {checkout.provider}. If checkout fails, return here to report the link.</p>
    {early && <label>Paying before the meetup risks losing your money. Type I APPROVE to continue.
      <input value={approval} onChange={event => setApproval(event.target.value)} autoComplete="off" /></label>}
    {error && <p role="alert">{error}</p>}
    <div className="payment-actions">
      <button type="button" className="button secondary" disabled={busy} onClick={close}>Cancel</button>
      <button type="button" className="button primary" disabled={busy || (early && approval !== 'I APPROVE')} onClick={proceed}>Continue</button>
    </div>
    {reported && <p role="status">Link reported to Hocalist.</p>}
    <button className="dashboard-close" type="button" disabled={busy || reported} onClick={async () => {
      setBusy(true);
      try { await onReport(); setError(''); setReported(true); }
      catch (problem) { setError((problem as Error).message); }
      finally { setBusy(false); }
    }}>Report broken link</button>
  </dialog>;
}

const StorePayments = createContext(new Map<string, Checkout>());
export function StoreCheckouts({ seller, children }: { seller: string; children: ReactNode }) {
  const [links, setLinks] = useState(new Map<string, Checkout>());
  const [signedOut, setSignedOut] = useState(false);
  useEffect(() => {
    const controller = new AbortController();
    payment<{ id: string; checkout: Checkout }[]>('buyer', 'storePreview', { id: seller }, controller.signal)
      .then(data => setLinks(new Map(data.map(row => [row.id, row.checkout]))))
      .catch(error => { if (!controller.signal.aborted) setSignedOut(error.message === 'Sign in to continue.'); });
    return () => controller.abort();
  }, [seller]);
  return <StorePayments.Provider value={links}>
    {signedOut && <p className="page-section"><a href="/dashboard">Sign in as a buyer</a> to see available checkout options.</p>}
    {children}
  </StorePayments.Provider>;
}

export function StoreCheckout({ id, price }: { id: string; price: string }) {
  const checkout = useContext(StorePayments).get(id);
  const [open, setOpen] = useState(false);
  const [attempted, setAttempted] = useState(false);
  if (!checkout || checkout.amount !== fixedAmount(price)) return null;
  const args = { id, token: checkout.token };
  return <><button className="button primary" onClick={() => setOpen(true)}>Buy</button>
    {attempted && <p>Checkout didn’t work? <button type="button" className="text-link" onClick={() => setOpen(true)}>Report this link</button></p>}
    {open && <Handoff checkout={checkout} close={() => setOpen(false)}
      onOpen={async () => {
        const result = await payment<{ url: string }>('buyer', 'storeCheckout', args);
        setAttempted(true);
        return result;
      }}
      onReport={() => payment('buyer', 'storeReport', args)} />}</>;
}

export function InvoicePanel({ role, id, onChanged }: { role: DashboardRole; id: string; onChanged?: () => void }) {
  const [invoice, setInvoice] = useState<Invoice>();
  const [links, setLinks] = useState<PaymentLink[]>([]);
  const [selected, setSelected] = useState('');
  const [opening, setOpening] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const [refresh, setRefresh] = useState(0);
  useEffect(() => {
    const controller = new AbortController();
    let timer: number;
    let loadedLinks = false;
    async function load() {
      try {
        const data = await payment<Invoice>(role, 'read', { id }, controller.signal);
        if (controller.signal.aborted) return;
        setInvoice(data);
        if (data.can_send && !loadedLinks) {
          const result = await payment<Library>('seller', 'links', {}, controller.signal);
          if (!controller.signal.aborted) {
            setLinks(result.links);
            loadedLinks = true;
          }
        }
        if (!controller.signal.aborted && ['none','sent','awaiting_meetup','accepted','fee_pending','ready'].includes(data.status))
          timer = window.setTimeout(load, data.status === 'none' && !data.invoice_requested ? 30000 : 5000);
      } catch { if (!controller.signal.aborted) setError('Could not load the invoice.'); }
    }
    if (!busy && !opening) void load();
    return () => { controller.abort(); window.clearTimeout(timer); };
  }, [role, id, refresh, busy, opening]);
  if (!invoice) return error ? <p role="alert">{error}</p> : null;
  if (invoice.status === 'none' && !invoice.can_send && !invoice.can_request && !invoice.invoice_requested) return null;
  const details = { id, terms: invoice.terms, amount: invoice.amount, schedule: invoice.schedule, fingerprint: invoice.link_fingerprint };
  const matching = links.filter(link => link.amount === null || link.amount === invoice.amount);
  const labels: Record<string, string> = {
    none: invoice.invoice_requested ? 'Invoice requested' : 'Invoice available',
    sent: 'Waiting for buyer acceptance', awaiting_meetup: 'Confirm the meetup together to open checkout.',
    accepted: invoice.checkout_opened ? 'Checkout opened. Share the PIN only after payment and delivery.' : 'Pay through the seller’s provider before sharing your PIN.',
    ready: 'Ready for payment', paid: 'Payment confirmed by the ' + invoice.confirmed_by,
    outdated: 'The agreed offer changed. A new invoice is needed.', expired: 'Checkout expired.',
    fee_pending: 'Waiting for the Hocalist fee to settle.', canceled: 'Invoice canceled', scheduled: 'Checkout opens on the new meetup day.',
  };
  async function update(action: string) {
    if (busy) return;
    setError('');
    setBusy(true);
    try {
      const result = await payment<Invoice>(role, action, { ...details, link: selected });
      setInvoice(result);
      onChanged?.();
    } catch (problem) { setError((problem as Error).message); }
    finally { setBusy(false); }
  }
  return <section className="dashboard-confirm invoice-panel" aria-label="Invoice">
    <h3>Invoice · {usd(invoice.amount)}</h3>
    <p>{labels[invoice.status] ?? 'Checkout unavailable.'}</p>
    {invoice.can_send && <>
      {invoice.invoice_requested && <p>The buyer requested an invoice.</p>}
      <label>Payment link<select value={selected} onChange={event => setSelected(event.target.value)}>
        <option value="">Choose a matching link</option>
        {matching.map(link => <option key={link.id} value={link.id}>{link.label} · {provider(link.url)?.name} · {link.amount ? usd(link.amount) : 'Flexible'}</option>)}
      </select></label>
      {!matching.length && <p>Save a matching payment link in My store, then refresh this invoice.</p>}
      <button className="button primary" type="button" disabled={busy || !matching.some(link => link.id === selected)} onClick={() => update('send')}>Send invoice</button>
    </>}
    {invoice.can_request && <button type="button" className="button secondary" disabled={busy} onClick={() => update('request')}>Request invoice</button>}
    {role === 'buyer' && invoice.status === 'sent' && <button type="button" className="button primary" disabled={busy} onClick={() => update('accept')}>Accept invoice</button>}
    {role === 'buyer' && invoice.status === 'accepted' && invoice.provider && <>
      <p>{invoice.provider} · {invoice.domain}</p>
      <button type="button" className="button primary" disabled={busy} onClick={() => setOpening(true)}>{invoice.checkout_opened ? 'Retry checkout' : 'Pay invoice'}</button>
      {invoice.checkout_opened && <button type="button" className="dashboard-close" disabled={busy}
        onClick={() => setOpening(true)}>Report a broken link</button>}
      {opening && <Handoff checkout={invoice} early={invoice.early} close={() => {
        setOpening(false); setRefresh(value => value + 1); onChanged?.();
      }} onOpen={approval => payment(role, 'checkout', { ...details, approval })}
        onReport={() => payment(role, 'report_link', details)} />}
    </>}
    {invoice.status === 'ready' && <button type="button" className="button primary" disabled={busy} onClick={() => update('confirm_payment')}>
      {role === 'seller' ? 'Confirm payment received' : 'Confirm I paid'}</button>}
    <button type="button" className="dashboard-close" disabled={busy} onClick={() => {
      setError(''); setRefresh(value => value + 1);
    }}>Refresh invoice</button>
    {error && <p role="alert">{error}</p>}
  </section>;
}
