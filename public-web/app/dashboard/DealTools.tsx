'use client';

import Link from 'next/link';
import { useCallback, useEffect, useId, useRef, useState, type ChangeEvent, type FormEvent, type ReactNode } from 'react';
import type { DashboardRole } from '../lib/marketplace-dashboard';
import { reportReasons } from '../lib/chat-report-reasons';
import { privatePhotoPath } from './ProfilePhoto';
import DashboardIcon from './DashboardIcon';
import OfferPhotos from './OfferPhotos';
import { InvoicePanel } from './Payments';
import { CallButtons } from './Calls';
import PurchaseReview from './PurchaseReview';
import { MeetupSafety } from './MeetupSafety';
import { usd } from '../lib/payment-links';

export type ChatTarget = { conversation: string; offer: string };
type Schedule = { date: string; time: string; zone: string; place: string; address: string; instant?: string; occurrence?: string };
type Meeting = {
  id: string; offer: string | null; conversation: string | null; status: string; revision: number;
  accepted: Schedule | null; pending: Schedule | null; awaitingYou: boolean; purchaseSelected: boolean;
  purchaseStatus: string; retry: string;
};
type Funding = { method: 'card' | 'credits' | null; initial: number | null; total: number | null };
type Message = { id: string; own: boolean; text: string; time: string; photos: string[] };
type BlockState = { mine: boolean; theirs: boolean; canMessage: boolean };
type PendingChatPhoto = { key: string; blob: Blob; url: string; id?: string };

async function deal<T>(role: DashboardRole, action: string, params: Record<string, unknown> = {}, signal?: AbortSignal): Promise<T> {
  const response = await fetch('/api/dashboard/deals', {
    method: 'POST', headers: { 'Content-Type': 'application/json' }, cache: 'no-store',
    body: JSON.stringify({ role, action, ...params }), signal,
  });
  const result = await response.json();
  if (!response.ok || !result.ok) throw new Error(result.message ?? ({
    400: 'Check the fields and try again.', 401: 'Sign in again to continue.',
    403: 'This action is unavailable for your account.', 404: 'This deal is no longer available.',
    409: 'The deal changed or this action is unavailable. Refresh and try again.',
  } as Record<number, string>)[response.status] ?? 'Could not confirm the change. Try again.');
  return result.data;
}

function useAction(role: DashboardRole) {
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const previous = useRef<{ signature: string; key: string } | null>(null);
  const running = useRef(false);
  async function run<T>(action: string, params: Record<string, unknown> = {}) {
    if (running.current) return null;
    const signature = JSON.stringify([action, params]);
    const key = previous.current?.signature === signature ? previous.current.key : crypto.randomUUID();
    previous.current = { signature, key };
    running.current = true;
    setBusy(true);
    setError('');
    try {
      const result = await deal<T>(role, action, { ...params, key });
      previous.current = null;
      return result;
    } catch (problem) {
      setError(problem instanceof Error ? problem.message : 'Could not complete this action.');
      return null;
    } finally {
      running.current = false;
      setBusy(false);
    }
  }
  return { busy, error, run };
}

function ScheduleFields({ initial, allowSavedPlace = false }: { initial?: Schedule | null; allowSavedPlace?: boolean }) {
  const zone = initial?.zone || Intl.DateTimeFormat().resolvedOptions().timeZone;
  return <fieldset>
    <legend>Meetup details</legend>
    <div className="dashboard-field-grid">
      <label>Date<input name="date" type="date" required defaultValue={initial?.date} /></label>
      <label>Time<input name="time" type="time" required defaultValue={initial?.time.slice(0, 5)} /></label>
      <label>Time zone<input name="zone" required defaultValue={zone} maxLength={100} /></label>
      <label>Repeated clock time<select name="occurrence" defaultValue={initial?.occurrence ?? ''}>
        <option value="">Use standard scheduling</option><option value="earlier">First occurrence</option>
        <option value="later">Second occurrence</option>
      </select></label>
      <label>Meeting place<input name="place" required={!allowSavedPlace} maxLength={160} defaultValue={initial?.place} /></label>
      <label>Street address (optional)<input name="address" maxLength={250} defaultValue={initial?.address} /></label>
    </div>
  </fieldset>;
}

function scheduleFrom(form: FormData) {
  return Object.fromEntries(['date', 'time', 'zone', 'occurrence', 'place', 'address'].map(name => [name, form.get(name)]));
}

export async function listingJpeg(file: File, square = false) {
  if (!['image/jpeg', 'image/png', 'image/webp'].includes(file.type) || file.size > 20 * 1024 * 1024) {
    throw new Error('Choose a JPEG, PNG, or WebP image under 20 MB.');
  }
  const image = await createImageBitmap(file, { imageOrientation: 'from-image' });
  try {
    const side = Math.min(image.width, image.height);
    const width = square ? side : image.width;
    const height = square ? side : image.height;
    const scale = Math.min(1, 1600 / Math.max(width, height));
    const canvas = document.createElement('canvas');
    canvas.width = Math.max(1, Math.round(width * scale));
    canvas.height = Math.max(1, Math.round(height * scale));
    const context = canvas.getContext('2d');
    if (!context) throw new Error('Could not prepare the image.');
    context.fillStyle = '#fff';
    context.fillRect(0, 0, canvas.width, canvas.height);
    context.drawImage(image, (image.width - width) / 2, (image.height - height) / 2, width, height,
      0, 0, canvas.width, canvas.height);
    return await new Promise<Blob>((resolve, reject) => canvas.toBlob(blob => {
      if (blob && blob.size <= 4 * 1024 * 1024) resolve(blob);
      else reject(new Error('Could not prepare the image. Try a smaller file.'));
    }, 'image/jpeg', .88));
  } finally { image.close(); }
}

type OfferEdit = { revision: number; price: string; text: string; photos: string[]; schedule: Schedule; canWithdraw: boolean };

type Withdrawal = { legacy: true } | {
  uses_benefit: boolean; remaining: number; lead_used: boolean; deferred: boolean;
  refund_micro_hc: number; release_micro_hc: number; fee_micro_hc: number;
};

export function OfferWithdrawal({ id, revision, onSent, onClose }: {
  id: string; revision: number; onSent: (message: string) => void; onClose: () => void;
}) {
  const { busy, error, run } = useAction('seller');
  const [preview, setPreview] = useState<Withdrawal | null>(null);
  const [failed, setFailed] = useState(false);
  useEffect(() => {
    const controller = new AbortController();
    deal<Withdrawal>('seller', 'previewWithdrawal', { id, revision }, controller.signal)
      .then(setPreview).catch(() => { if (!controller.signal.aborted) setFailed(true); });
    return () => controller.abort();
  }, [id, revision]);
  const hc = (micro: number) => (micro / 1000000).toLocaleString('en-US', { maximumFractionDigits: 6 }) + ' HC';
  return <div className="dashboard-confirm">
    <h4>Withdraw this offer?</h4>
    {failed && <p role="alert">Unable to check this offer. Keep it and refresh your offers to try again.</p>}
    {!preview && !failed && <p role="status">Checking your fees and benefits…</p>}
    {preview && ('legacy' in preview ? <p>Your original offer terms apply. The buyer will no longer be able to accept it.</p> : <>
      <p>{preview.uses_benefit ? 'This uses one protected withdrawal. You pay no fee.' :
        'Normal fees apply. You keep your remaining withdrawals.'} <strong>{preview.remaining} left this month.</strong></p>
      {preview.lead_used && <p>Your complimentary lead stays used.</p>}
      {preview.refund_micro_hc > 0 && <p>Refund to your wallet: {hc(preview.refund_micro_hc)}</p>}
      {preview.release_micro_hc > 0 && <p>Credits released: {hc(preview.release_micro_hc)}</p>}
      {preview.deferred ? <p>Contact fee: {hc(preview.fee_micro_hc)} only if a purchase is confirmed with any seller.</p> :
        preview.fee_micro_hc > 0 && <p>Fee retained: {hc(preview.fee_micro_hc)}</p>}
    </>)}
    {error && <p role="alert">{error}</p>}
    <div className="dashboard-row-actions">
      {preview && <button type="button" className="button primary" disabled={busy} onClick={async () => {
        const result = await run('withdrawOffer', { id, revision, preview: 'legacy' in preview ? undefined : preview });
        if (result) onSent('Offer withdrawn.');
        else { setPreview(null); setFailed(true); }
      }}>Confirm withdrawal</button>}
      <button type="button" className="button secondary" disabled={busy} onClick={onClose}>Keep offer</button>
    </div>
  </div>;
}

export function OfferComposer({ id, editing = false, onSent, onClose }: {
  id: string; editing?: boolean; onSent: (message: string) => void; onClose: () => void;
}) {
  const { busy, error, run } = useAction('seller');
  const [funding, setFunding] = useState<Funding | null>(null);
  const [fundingError, setFundingError] = useState(false);
  const [photos, setPhotos] = useState<string[]>([]);
  const [uploading, setUploading] = useState(false);
  const [photoError, setPhotoError] = useState('');
  const [initial, setInitial] = useState<OfferEdit | null>(null);
  const [editError, setEditError] = useState('');
  const [withdrawing, setWithdrawing] = useState(false);
  const [pitchLength, setPitchLength] = useState(0);
  const pitchSection = useRef<HTMLDivElement>(null);
  useEffect(() => {
    const viewport = window.visualViewport;
    const section = pitchSection.current;
    if (!viewport || !section || editing) return;
    const pitch = section;
    const visible = viewport;
    let frame = 0;
    function showPitch() {
      cancelAnimationFrame(frame);
      frame = requestAnimationFrame(() => {
        if (!pitch.contains(document.activeElement) || document.activeElement?.tagName !== 'TEXTAREA') return;
        const bounds = pitch.getBoundingClientRect();
        const offset = bounds.bottom - visible.offsetTop - visible.height + 12;
        if (offset > 0) window.scrollBy({ top: offset, behavior: 'instant' });
      });
    }
    viewport.addEventListener('resize', showPitch);
    section.addEventListener('focusin', showPitch);
    return () => {
      cancelAnimationFrame(frame);
      viewport.removeEventListener('resize', showPitch);
      section.removeEventListener('focusin', showPitch);
    };
  }, [editing]);
  useEffect(() => {
    const controller = new AbortController();
    if (editing) {
      deal<OfferEdit>('seller', 'editOffer', { id }, controller.signal).then(saved => {
        if (!controller.signal.aborted) { setInitial(saved); setPhotos(saved.photos); }
      }).catch(error => { if (!controller.signal.aborted) setEditError(error.message); });
    } else deal<Funding>('seller', 'funding', {}, controller.signal).then(setFunding).catch(() => {
      if (!controller.signal.aborted) setFundingError(true);
    });
    return () => controller.abort();
  }, [editing, id]);
  async function upload(event: ChangeEvent<HTMLInputElement>) {
    const files = Array.from(event.currentTarget.files ?? []);
    event.currentTarget.value = '';
    if (!files.length || uploading || photos.length >= 6) return;
    const batch = files.slice(0, 6 - photos.length);
    setPhotoError('');
    setUploading(true);
    let failed = 0;
    try {
      for (const file of batch) {
        try {
          const blob = await listingJpeg(file);
          const response = await fetch('/api/dashboard/offer-photo', {
            method: 'POST', headers: { 'Content-Type': 'image/jpeg', 'X-Upload-Key': crypto.randomUUID() }, body: blob,
          });
          const saved = await response.json();
          if (!response.ok || typeof saved.mediaId !== 'string') throw new Error('Upload failed');
          setPhotos(current => [...current, saved.mediaId]);
        } catch { failed++; }
      }
      setPhotoError([
        failed ? failed + (failed === 1 ? ' photo could not be added.' : ' photos could not be added.') + ' Try again with JPEG, PNG, or WebP.' : '',
        batch.length < files.length ? 'An offer can have up to 6 photos.' : '',
      ].filter(Boolean).join(' '));
    } finally { setUploading(false); }
  }
  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const form = new FormData(event.currentTarget);
    if ((!editing && !funding?.method) || uploading || withdrawing) return;
    const sent = await run(editing ? 'reviseOffer' : 'sendOffer', { id, revision: initial?.revision,
      price: form.get('price'), text: form.get('message'),
      approved: form.has('approve'), schedule: scheduleFrom(form), photos });
    if (sent) onSent(editing ? 'Offer updated.' : 'Offer sent.');
  }
  if (editing && !initial) return <div className="dashboard-deal-tool">
    <p role={editError ? 'alert' : 'status'}>{editError || 'Loading the offer…'}</p>
    <button className="button secondary" type="button" onClick={onClose}>Back to offers</button>
  </div>;
  return <form className="dashboard-editor dashboard-deal-tool" onSubmit={submit}>
    <h4>{editing ? 'Edit offer' : 'New offer'}</h4>
    <div className="dashboard-field-grid">
      <label>Offer price (USD)<input name="price" type="number" min="0.01" step="0.01" defaultValue={initial?.price} required /></label>
      {editing && <label>Offer message<textarea name="message" defaultValue={initial?.text} maxLength={500} rows={3} /></label>}
    </div>
    <fieldset>
      <legend>Offer photos</legend>
      <label>Choose product photos<input type="file" accept="image/jpeg,image/png,image/webp" multiple
        onChange={upload} disabled={uploading || busy || photos.length >= 6} /></label>
      <div className="dashboard-offer-photos">
        {photos.map((id, index) => <div key={id}>
          <img src={privatePhotoPath(id)} alt={`Offer photo ${index + 1}`} width={120} height={90} />
          <button type="button" className="dashboard-close" disabled={busy || uploading}
            onClick={() => setPhotos(current => current.filter(value => value !== id))}>Remove photo {index + 1}</button>
        </div>)}
      </div>
      {uploading && <p role="status">Adding photos…</p>}
      {photoError && <p role="alert">{photoError}</p>}
    </fieldset>
    <ScheduleFields initial={initial?.schedule} allowSavedPlace={editing} />
    {!editing && funding?.method && <label className="dashboard-deal-consent"><input name="approve" type="checkbox" required />
      <span>{funding.method === 'credits' && funding.total === null
        ? 'Sending is free. My first reply or confirmation uses an eligible complimentary lead or commits the fee in HocaCredits. The buyer’s maximum budget sets the fee.'
        : 'I authorize applicable targeting fees using ' + (funding.method === 'credits' ? 'my HocaCredits.' : 'my authorized card.')}
      {funding.initial !== null && funding.total !== null && <> Current rates {funding.method === 'credits'
        ? `${(funding.initial / 100).toFixed(2)} HC initial, ${(funding.total / 100).toFixed(2)} HC total if a purchase is confirmed.`
        : `$${(funding.initial / 100).toFixed(2)} initial, $${(funding.total / 100).toFixed(2)} total if a purchase is confirmed.`}</>}</span>
    </label>}
    {!editing && !funding?.method && <p role="status">{fundingError ? 'Could not check targeting fees.' : funding
      ? 'Add HocaCredits or set up a targeting payment to continue.' : 'Checking targeting fees…'} {funding || fundingError ? <Link href="/billing">Plans &amp; Credits</Link> : null}</p>}
    <div ref={pitchSection} className="dashboard-pitch">
    {!editing && <label>Add your pitch (optional)
      <span>This is the first message the buyer sees in chat. Keep phone numbers out of your pitch.</span>
      <textarea name="message" maxLength={250} rows={3} placeholder="Introduce yourself or explain your offer"
        onChange={event => setPitchLength(event.target.value.length)} />
      <small>{pitchLength}/250</small>
    </label>}
    {error && <p role="alert">{error}</p>}
    <div className="dashboard-row-actions"><button className="button primary" disabled={busy || uploading || withdrawing || (!editing && !funding?.method)}>
      {busy ? 'Saving…' : editing ? 'Save offer' : 'Send offer'}</button>
      {initial?.canWithdraw && !withdrawing && <button className="dashboard-close" type="button" disabled={busy || uploading}
        onClick={() => setWithdrawing(true)}>Withdraw offer</button>}
      <button className="button secondary" type="button" disabled={busy || uploading} onClick={onClose}>Cancel</button></div>
    </div>
    {withdrawing && initial && <OfferWithdrawal id={id} revision={initial.revision} onSent={onSent}
      onClose={() => setWithdrawing(false)} />}
  </form>;
}

export function OfferChatButton({ id, revision, termsRevision, beginsNegotiation, role, onChat, compact }: {
  id: string; revision: number | null; termsRevision: string | null; beginsNegotiation: boolean;
  role: DashboardRole; onChat: (target: ChatTarget) => void;
  compact?: boolean;
}) {
  const { busy, error, run } = useAction(role);
  const [confirming, setConfirming] = useState(false);
  async function open() {
    const chat = await run<ChatTarget>('openChat', { id, revision, termsRevision });
    if (chat) onChat(chat);
  }
  return <div className="dashboard-row-actions">
    {confirming ? <div className="dashboard-confirm">
      <p>Start a negotiation with this seller? You can agree to a meetup separately.</p>
      <button className="button primary" onClick={open} disabled={busy}>{busy ? 'Opening…' : 'Start chat'}</button>
      <button className="button secondary" onClick={() => setConfirming(false)} disabled={busy}>Go back</button>
    </div> : <button className="button secondary" type="button" disabled={busy} onClick={() => {
      if (beginsNegotiation) setConfirming(true); else void open();
    }}>{compact && <DashboardIcon name="chats" />}{busy ? 'Opening…' : compact ? 'Open chat' : role === 'buyer' ? 'Chat with seller' : 'Open deal chat'}</button>}
    {error && <p role="alert">{error}</p>}
  </div>;
}

type InboxEntry = { id: string; defaultOffer: string | null; name: string; preview: string };
type MeetupOffer = {
  revision: number; termsRevision: string; hasReply: boolean; needsSellerConfirmation: boolean; schedule: Schedule;
};
type ThreadDeal = {
  id: string; title: string; name: string; price: number | null; currency: string; place: string;
  description: string; photos: string[]; meetup: MeetupOffer | null;
  meetingId: string | null; meetingStatus: string; purchaseConfirmed: boolean;
};

function chatMoney(minor: number, currency: string) {
  return new Intl.NumberFormat('en-US', { style: 'currency', currency: /^[A-Z]{3}$/.test(currency) ? currency : 'USD' }).format(minor / 100);
}

function ChatIdentity({ name, subtitle }: { name: string; subtitle?: string }) {
  const initials = name.trim().split(/\s+/).slice(0, 2).map(word => Array.from(word)[0]).join('').toUpperCase();
  return <span className="dashboard-chat-identity">
    <span className="dashboard-chat-avatar" aria-hidden="true">{initials}</span>
    <span><strong>{name}</strong>{subtitle && <small>{subtitle}</small>}</span>
  </span>;
}

function ChatMeetupAction({ target, meetup, onMeetups, onRefresh }: {
  target: ChatTarget; meetup: MeetupOffer; onMeetups: () => void; onRefresh: () => void;
}) {
  const [key, setKey] = useState('');
  const [busy, setBusy] = useState(false);
  const [notice, setNotice] = useState('');
  const [error, setError] = useState('');

  async function confirm() {
    if (busy || !key) return;
    setBusy(true);
    setError('');
    try {
      const response = await fetch('/api/dashboard/offers', {
        method: 'POST', headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ action: 'accept', id: target.offer, conversation: target.conversation,
          revision: meetup.revision, termsRevision: meetup.termsRevision, key }),
      });
      const result = await response.json();
      if (!response.ok || !result.ok) {
        if (response.status === 409) { setKey(''); onRefresh(); }
        throw new Error(result.message ?? 'Could not confirm the meetup. Review the offer and try again.');
      }
      setKey('');
      setNotice(result.meetingStatus === 'proposed' ? 'Meetup sent for seller confirmation.' : 'Meetup confirmed.');
    } catch (problem) {
      setError(problem instanceof Error ? problem.message : 'Could not confirm the meetup. Try again.');
    } finally {
      setBusy(false);
    }
  }

  return <section className="dashboard-confirm" aria-label="Meetup offer">
    {notice ? <>
      <p role="status">{notice}</p>
      <button className="button secondary" type="button" onClick={onMeetups}>View meetups</button>
    </> : !meetup.hasReply ? <p>Reply to the seller to unlock Accept offer and meet.</p> : <>
      <p>{scheduleLabel(meetup.schedule)}</p>
      {!key ? <button className="button primary" type="button" onClick={() => { setError(''); setKey(crypto.randomUUID()); }}>
        {meetup.needsSellerConfirmation ? 'Propose meetup' : 'Accept offer and meet'}
      </button> : <>
        <p>{meetup.needsSellerConfirmation ? 'Send this time and place to the seller for confirmation?'
          : 'Accept the offer and confirm this meetup?'}</p>
        <div className="dashboard-row-actions">
          <button className="button primary" type="button" disabled={busy} onClick={() => void confirm()}>
            {busy ? 'Saving…' : meetup.needsSellerConfirmation ? 'Send meetup proposal' : 'Confirm meetup'}
          </button>
          <button className="button secondary" type="button" disabled={busy} onClick={() => setKey('')}>Go back</button>
        </div>
      </>}
      {error && <p role="alert">{error}</p>}
    </>}
  </section>;
}

type PriceState = { version: number; agreed: number | null; currency: string; enabled: boolean;
  pending: { id: string; amount: number; own: boolean } | null };

function ChatPriceTools({ role, target, onChanged, onAgreed }: {
  role: DashboardRole; target: ChatTarget; onChanged: () => void; onAgreed: (offer: string, price: number | null) => void;
}) {
  const [state, setState] = useState<PriceState | null>(null);
  const [editing, setEditing] = useState(false);
  const [notice, setNotice] = useState('');
  const [loadError, setLoadError] = useState(false);
  const [refresh, setRefresh] = useState(0);
  const { busy, error, run } = useAction(role);
  const { conversation, offer } = target;
  const dialog = useRef<HTMLDialogElement>(null);
  useEffect(() => {
    const controller = new AbortController();
    let loading = false;
    async function load() {
      if (loading) return;
      loading = true;
      try {
        const result = await deal<PriceState>(role, 'priceState', { id: conversation, offer }, controller.signal);
        if (!controller.signal.aborted) {
          setLoadError(false);
          setState(current => !current || result.version >= current.version ? result : current);
        }
      } catch { if (!controller.signal.aborted) setLoadError(true); }
      finally { loading = false; }
    }
    void load();
    const timer = window.setInterval(() => { if (!document.hidden) void load(); }, 30000);
    return () => { controller.abort(); window.clearInterval(timer); };
  }, [role, conversation, offer, refresh]);
  useEffect(() => { if (state) onAgreed(offer, state.agreed); }, [state, offer, onAgreed]);
  if (!state || state.agreed === null) return loadError ? <p role="status">Could not load the current price.</p> : null;
  if (!state.enabled && !notice) return null;
  const text = (minor: number) => chatMoney(minor, state.currency);
  const title = state.pending ? 'Review price change' : role === 'buyer' ? 'Request a price change' : 'Propose a new price';
  async function change(action: string, payload: Record<string, unknown>, note: string) {
    if (!state) return;
    setNotice('');
    const result = await run<PriceState>(action, { id: conversation, offer, revision: state.version, ...payload });
    if (result) { setState(result); setEditing(false); setNotice(note); onChanged(); }
    setRefresh(value => value + 1);
  }
  return <><button type="button" className="button secondary" onClick={() => {
    setEditing(state.enabled && !state.pending); setNotice(''); dialog.current?.showModal();
  }}>{title}</button>
  <dialog className="dashboard-photo-modal dashboard-chat-dialog" ref={dialog} aria-label="Deal price">
    <header className="dashboard-photo-modal-head"><h2>{title}</h2>
      <button type="button" className="button secondary" onClick={() => dialog.current?.close()}>Close</button></header>
    <p>Agreed price <strong>{text(state.agreed)}</strong></p>
    {state.enabled && state.pending && <>
      <p>Proposed price <strong>{text(state.pending.amount)}</strong></p>
      {state.pending.own ? <p>Waiting for the other person to respond.</p> :
        <div className="dashboard-row-actions">
          <button type="button" className="button primary" disabled={busy} onClick={() => void change('respondPrice',
            { proposal: state.pending!.id, accept: true }, 'Price change accepted.')}>Accept price change</button>
          <button type="button" className="button secondary" disabled={busy} onClick={() => void change('respondPrice',
            { proposal: state.pending!.id, accept: false }, 'Price change declined.')}>Decline price change</button>
        </div>}
    </>}
    {state.enabled && !state.pending && editing && <form className="dashboard-editor" onSubmit={event => {
      event.preventDefault();
      void change('proposePrice', { price: new FormData(event.currentTarget).get('price') }, 'Price proposal sent.');
    }}>
      <label>New price ({state.currency})<input name="price" type="number" min=".01" step=".01" required /></label>
      <div className="dashboard-row-actions"><button className="button primary" disabled={busy}>Send price proposal</button>
        <button type="button" className="button secondary" disabled={busy} onClick={() => dialog.current?.close()}>Cancel</button></div>
    </form>}
    {notice && <p role="status">{notice}</p>}
    {error && <p role="alert">{error}</p>}
  </dialog></>;
}

export function DealChat({ role, initial, onMeetups, onRewards }: {
  role: DashboardRole; initial: { conversation: string; offer: string | null } | null; onMeetups: () => void; onRewards: () => void;
}) {
  const [target, setTarget] = useState<ChatTarget | null>(initial?.offer
    ? { conversation: initial.conversation, offer: initial.offer } : null);
  const { busy, error, run } = useAction(role);
  const [inbox, setInbox] = useState<InboxEntry[] | null>(null);
  const [inboxNext, setInboxNext] = useState<string | null>(null);
  const [thread, setThread] = useState(initial?.conversation ?? null);
  const [threadDeals, setThreadDeals] = useState<ThreadDeal[]>([]);
  const [messages, setMessages] = useState<Message[] | null>(null);
  const [messageNext, setMessageNext] = useState<string | null>(null);
  const [loadError, setLoadError] = useState('');
  const [refresh, setRefresh] = useState(0);
  const [draft, setDraft] = useState('');
  const [loadingPage, setLoadingPage] = useState(false);
  const [reportOpen, setReportOpen] = useState(false);
  const [reportReason, setReportReason] = useState('');
  const [reportNotice, setReportNotice] = useState('');
  const [block, setBlock] = useState<{ id: string; state: BlockState } | null>(null);
  const [blockConfirm, setBlockConfirm] = useState(false);
  const [mediaBusy, setMediaBusy] = useState(false);
  const [mediaError, setMediaError] = useState('');
  const [pendingPhotos, setPendingPhotos] = useState<PendingChatPhoto[]>([]);
  const previewUrls = useRef(new Set<string>());
  const blockState = block?.id === thread ? block?.state : null;
  const selectedDeal = threadDeals.find(item => item.id === target?.offer);
  const counterparty = inbox?.find(item => item.id === thread)?.name || selectedDeal?.name || 'Hocalist member';
  const dealPicker = useRef<HTMLDialogElement>(null);
  const aiInfo = useRef<HTMLDialogElement>(null);
  const photoPicker = useRef<HTMLInputElement>(null);
  const composerId = useId();
  const [livePrice, setLivePrice] = useState<{ offer: string; amount: number | null } | null>(null);
  const updatePrice = useCallback((offer: string, amount: number | null) => {
    setLivePrice(current => current?.offer === offer && current.amount === amount ? current : { offer, amount });
  }, []);
  const agreedPrice = livePrice?.offer === selectedDeal?.id ? livePrice?.amount : selectedDeal?.price;
  const priceLabel = selectedDeal && agreedPrice != null ? chatMoney(agreedPrice, selectedDeal.currency) : null;
  const targetRef = useRef(target);
  const seen = useRef<string | null>(null);
  const hasPaged = useRef(false);
  const initialThread = useRef(Boolean(initial?.conversation));
  useEffect(() => {
    const urls = previewUrls.current;
    return () => { for (const url of urls) URL.revokeObjectURL(url); urls.clear(); };
  }, []);
  useEffect(() => {
    if (!thread) return;
    const id = thread;
    const controller = new AbortController();
    async function load() {
      try {
        const state = await deal<BlockState>(role, 'blockState', { id }, controller.signal);
        if (!controller.signal.aborted) setBlock({ id, state });
      } catch { if (!controller.signal.aborted) setLoadError('Could not verify whether messaging is available.'); }
    }
    void load();
    const timer = window.setInterval(() => { if (!document.hidden) void load(); }, 30000);
    return () => { controller.abort(); window.clearInterval(timer); };
  }, [thread, role, refresh]);
  useEffect(() => {
    if (!thread) return;
    const controller = new AbortController();
    let loading = false;
    async function loadDeals() {
      if (loading || document.hidden) return;
      loading = true;
      try {
        const results = await deal<ThreadDeal[]>(role, 'conversationDeals', { id: thread }, controller.signal);
        if (controller.signal.aborted) return;
        setThreadDeals(results);
        if (!targetRef.current && results.length) {
          const chat = { conversation: thread!, offer: results[0].id };
          targetRef.current = chat;
          setTarget(chat);
        }
      } catch (problem) {
        if (!controller.signal.aborted) setLoadError((problem as Error).message);
      } finally { loading = false; }
    }
    void loadDeals();
    const timer = window.setInterval(loadDeals, 30000);
    document.addEventListener('visibilitychange', loadDeals);
    return () => {
      controller.abort();
      window.clearInterval(timer);
      document.removeEventListener('visibilitychange', loadDeals);
    };
  }, [thread, role, refresh]);
  useEffect(() => {
    const controller = new AbortController();
    const load = async () => {
      try {
        const page = await deal<{ items: InboxEntry[]; next: string | null }>(role, 'inbox', {}, controller.signal);
        if (controller.signal.aborted) return;
        setInbox(page.items);
        setInboxNext(page.next);
        const first = page.items[0];
        if (!initialThread.current && first) {
          initialThread.current = true;
          setThread(first.id);
          if (first.defaultOffer) {
            const chat = { conversation: first.id, offer: first.defaultOffer };
            targetRef.current = chat;
            setTarget(chat);
          }
        }
      } catch (problem) {
        if (!controller.signal.aborted) setLoadError((problem as Error).message);
      }
    };
    void load();
    return () => controller.abort();
  }, [role, refresh]);
  useEffect(() => {
    if (!target) return;
    const controller = new AbortController();
    let loading = false;
    async function load() {
      if (loading) return;
      loading = true;
      try {
        const page = await deal<{ items: Message[]; next: string | null }>(role, 'messages', {
          id: target!.conversation, offer: target!.offer,
        }, controller.signal);
        if (controller.signal.aborted) return;
        setMessages(old => {
          const latest = new Set(page.items.map(message => message.id));
          if (page.next === null) return page.items;
          const firstTime = page.items[0]?.time ?? '';
          return [...(old ?? []).filter(message => message.time < firstTime && !latest.has(message.id)), ...page.items];
        });
        if (!hasPaged.current) setMessageNext(page.next);
        const last = page.items.at(-1);
        if (last && !last.own && seen.current !== last.id && document.hasFocus()) {
          seen.current = last.id;
          void deal(role, 'markRead', { id: target!.conversation, offer: target!.offer, before: last.id }, controller.signal).catch(() => {});
        }
      } catch (problem) {
        if (!controller.signal.aborted) setLoadError((problem as Error).message);
      } finally { loading = false; }
    }
    void load();
    const timer = window.setInterval(() => { if (!document.hidden) void load(); }, 5000);
    return () => { controller.abort(); window.clearInterval(timer); };
  }, [target, role, refresh]);
  function open(chat: ChatTarget | null) {
    targetRef.current = chat;
    setTarget(chat);
    setMessages(null);
    setMessageNext(null);
    setLoadError('');
    setDraft('');
    clearPhotos();
    setMediaError('');
    setBlockConfirm(false);
    setReportOpen(false);
    setReportReason('');
    setReportNotice('');
    seen.current = null;
    hasPaged.current = false;
  }
  function clearPhotos() {
    for (const url of previewUrls.current) URL.revokeObjectURL(url);
    previewUrls.current.clear();
    setPendingPhotos([]);
  }
  async function pickPhoto(event: ChangeEvent<HTMLInputElement>) {
    const file = event.currentTarget.files?.[0];
    event.currentTarget.value = '';
    if (!file || mediaBusy || pendingPhotos.length >= 4 || !blockState?.canMessage) return;
    const current = targetRef.current;
    setMediaBusy(true);
    setMediaError('');
    try {
      const blob = await listingJpeg(file);
      if (targetRef.current !== current) return;
      const url = URL.createObjectURL(blob);
      previewUrls.current.add(url);
      setPendingPhotos(photos => [...photos, { key: crypto.randomUUID(), blob, url }]);
    } catch (problem) { setMediaError((problem as Error).message); }
    finally { setMediaBusy(false); }
  }
  async function older() {
    if (!target || !messageNext) return;
    setLoadingPage(true);
    try {
      const page = await deal<{ items: Message[]; next: string | null }>(role, 'messages', {
        id: target.conversation, offer: target.offer, before: messageNext,
      });
      if (targetRef.current !== target) return;
      hasPaged.current = true;
      setMessages(current => {
        const existing = new Set(current?.map(message => message.id));
        return [...page.items.filter(message => !existing.has(message.id)), ...(current ?? [])];
      });
      setMessageNext(page.next);
    } catch (problem) {
      setLoadError((problem as Error).message);
    } finally { setLoadingPage(false); }
  }
  async function send(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!target || (!draft.trim() && !pendingPhotos.length) || !blockState?.canMessage || busy || mediaBusy) return;
    setMediaBusy(true);
    setMediaError('');
    try {
      const photos: string[] = [];
      for (const photo of pendingPhotos) {
        if (targetRef.current !== target) return;
        let id = photo.id;
        if (!id) {
          const response = await fetch('/api/dashboard/chat-photo', { method: 'POST', body: photo.blob,
            headers: { 'Content-Type': 'image/jpeg', 'X-Upload-Key': photo.key, 'X-Chat-Role': role,
              'X-Chat-Conversation': target.conversation, 'X-Chat-Offer': target.offer } });
          const saved = await response.json();
          if (!response.ok || typeof saved.mediaId !== 'string') throw new Error('Could not attach this photo. Try again.');
          id = saved.mediaId as string;
          const savedId = id;
          setPendingPhotos(current => current.map(item => item.key === photo.key ? { ...item, id: savedId } : item));
        }
        photos.push(id);
      }
      if (targetRef.current !== target) return;
      const message = await run<Message>('sendMessage', { id: target.conversation, offer: target.offer, text: draft, photos });
      if (message && targetRef.current === target) {
        setMessages(old => old?.some(item => item.id === message.id) ? old : [...(old ?? []), message]);
        setDraft('');
        clearPhotos();
        setRefresh(value => value + 1);
      }
    } catch (problem) { setMediaError((problem as Error).message); }
    finally { setMediaBusy(false); }
  }
  async function changeBlock(action: 'blockChat' | 'unblockChat') {
    if (!thread) return;
    const result = await run<BlockState>(action, { id: thread });
    if (result) {
      setBlock({ id: thread, state: result });
      setBlockConfirm(false);
      setLoadError('');
      if (!result.canMessage) { clearPhotos(); setDraft(''); }
      setRefresh(value => value + 1);
    }
  }
  const meetupStatus = selectedDeal?.meetingStatus;
  const status = selectedDeal?.purchaseConfirmed ? 'Purchase confirmed' : meetupStatus === 'accepted' ? 'Meetup confirmed' :
    meetupStatus === 'reschedule_proposed' ? 'Meetup change requested' : meetupStatus === 'proposed' ? 'Meetup proposed' :
    meetupStatus === 'cancelled' ? 'Meetup canceled' : 'In conversation';
  return <div className="dashboard-chat-grid">
    <nav className="dashboard-card dashboard-chat-inbox" aria-label="Conversations">
      <h3>Conversations</h3>
      {inbox?.map(entry => <button className="dashboard-chat-thread" type="button" key={entry.id} disabled={busy || mediaBusy}
        aria-pressed={entry.id === thread} onClick={() => {
          if (entry.id === thread) return;
          setThreadDeals([]);
          setThread(entry.id);
          open(entry.defaultOffer ? { conversation: entry.id, offer: entry.defaultOffer } : null);
        }}>
        <ChatIdentity name={entry.name || 'Hocalist member'} subtitle={(entry.id === thread && selectedDeal?.title) || entry.preview} />
      </button>)}
      {inbox?.length === 0 && <p>No deal conversations yet.</p>}
      {!inbox && !loadError && <p role="status">Loading conversations…</p>}
      {inboxNext && <button className="button secondary" type="button" disabled={loadingPage} onClick={async () => {
        setLoadingPage(true);
        try {
          const page = await deal<{ items: InboxEntry[]; next: string | null }>(role, 'inbox', { cursor: inboxNext });
          setInbox(current => [...(current ?? []), ...page.items.filter(item => !current?.some(existing => existing.id === item.id))]);
          setInboxNext(page.next);
        } catch (problem) { setLoadError((problem as Error).message); }
        finally { setLoadingPage(false); }
      }}>Load older chats</button>}
    </nav>
    <section className="dashboard-card dashboard-chat-pane" aria-label="Selected conversation">
      {target ? <>
        <header className="dashboard-chat-header">
          <ChatIdentity name={counterparty} subtitle={selectedDeal?.title} />
          {!blockState?.theirs && <span className="dashboard-chat-status" data-confirmed={Boolean(selectedDeal?.purchaseConfirmed || meetupStatus === 'accepted')}>{status}</span>}
        </header>
        {selectedDeal && !blockState?.theirs && <div className="dashboard-chat-deal-bar">
          <div><h3>{selectedDeal.title} offer</h3>
            {(priceLabel || selectedDeal.place) && <p>{[priceLabel, selectedDeal.place].filter(Boolean).join(' · ')}</p>}</div>
          <div className="dashboard-chat-actions">
            <OfferPhotos key={selectedDeal.id} id={selectedDeal.id} title={selectedDeal.title} photos={selectedDeal.photos}
              price={priceLabel} seller={role === 'buyer' ? counterparty : null} description={selectedDeal.description} allowSave={role === 'buyer'}
              trigger={openDeal => <button type="button" className="button secondary" onClick={openDeal}>Explore deal</button>}
              actions={close => selectedDeal.meetingId ? <MeetupTools id={selectedDeal.meetingId} role={role}
                onChat={() => close()} onRewards={() => { close(); onRewards(); }} /> : null} />
            <button type="button" className="button secondary" disabled={busy || mediaBusy}
              aria-label={`${threadDeals.length} ${threadDeals.length === 1 ? 'deal' : 'deals'} in this conversation`}
              onClick={() => dealPicker.current?.showModal()}>{threadDeals.length}</button>
          </div>
        </div>}
        {selectedDeal && blockState?.canMessage && <>
          {selectedDeal.meetingStatus === 'accepted' && <CallButtons conversation={target.conversation} />}
          <InvoicePanel key={selectedDeal.id} role={role} id={selectedDeal.id} />
        </>}
        {thread && <dialog ref={dealPicker} className="dashboard-photo-modal dashboard-chat-dialog" aria-label="Conversation deals">
          <header className="dashboard-photo-modal-head"><h2>Conversation deals</h2>
            <button type="button" className="button secondary" onClick={() => dealPicker.current?.close()}>Close</button></header>
          {threadDeals.length === 1 ? <p>This conversation has one deal, {threadDeals[0].title}.</p> :
            <div className="dashboard-chat-actions">{threadDeals.map(item => <button type="button" key={item.id}
              className="button secondary" aria-pressed={item.id === target.offer} onClick={() => {
                dealPicker.current?.close();
                if (item.id !== target.offer) open({ conversation: thread, offer: item.id });
              }}>{item.title}</button>)}</div>}
        </dialog>}
        {reportOpen && !blockState?.theirs && <section className="dashboard-confirm dashboard-chat-safety" aria-label="Report and block">
        <div className="dashboard-row-actions">
          {blockState && (blockState.mine ?
            <button type="button" className="button secondary" disabled={busy || mediaBusy}
              onClick={() => void changeBlock('unblockChat')}>Unblock conversation</button> :
            !blockState.theirs && <button type="button" className="dashboard-close" disabled={busy || mediaBusy}
              aria-expanded={blockConfirm} onClick={() => setBlockConfirm(value => !value)}>
              Block {role === 'buyer' ? 'seller' : 'buyer'}
            </button>)}
        </div>
        {blockConfirm && <div className="dashboard-confirm">
          <p>Block this conversation? Both sides will be unable to send messages here until you unblock it.</p>
          <button type="button" className="button primary" disabled={busy} onClick={() => void changeBlock('blockChat')}>Confirm block</button>
          <button type="button" className="button secondary" disabled={busy} onClick={() => setBlockConfirm(false)}>Cancel</button>
        </div>}
        {blockState?.mine && <p role="status">You blocked this conversation.</p>}
        <form className="dashboard-editor" onSubmit={async event => {
          event.preventDefault();
          const data = new FormData(event.currentTarget);
          const sent = await run('report', { id: target.conversation, offer: target.offer, reason: reportReason,
            notes: String(data.get('notes') ?? '').trim() });
          if (sent) {
            setReportOpen(false);
            setReportReason('');
            setReportNotice('Report sent privately to Hocalist.');
          }
        }}>
          <p>Hocalist reviews this report privately.</p>
          <label>Report reason<select required value={reportReason} disabled={busy}
            onChange={event => setReportReason(event.target.value)}>
            <option value="">Choose a reason</option>
            {Object.entries(reportReasons[role]).map(([value, label]) => <option key={value} value={value}>{label}</option>)}
          </select></label>
          <label>{reportReason === 'other_conduct' ? 'What happened?' : 'What happened? (optional)'}
            <textarea name="notes" maxLength={1600} rows={3} required={reportReason === 'other_conduct'} disabled={busy} />
          </label>
          <div className="dashboard-row-actions">
            <button type="submit" className="button primary" disabled={busy}>{busy ? 'Sending…' : 'Send report'}</button>
            <button type="button" className="button secondary" disabled={busy} onClick={() => setReportOpen(false)}>Cancel</button>
          </div>
        </form></section>}
        {blockState?.mine && !reportOpen && <p role="status">You blocked this conversation.</p>}
        {blockState?.theirs && <p role="status">This conversation is no longer available.</p>}
        {reportNotice && <p role="status">{reportNotice}</p>}
        {!blockState?.theirs && messageNext && <button className="button secondary" type="button" disabled={loadingPage} onClick={older}>Load older messages</button>}
        <ol className="dashboard-chat-messages" aria-label="Messages" aria-live="polite">
          {!blockState?.theirs && messages?.map(message => <li key={message.id} data-own={message.own}>
            <span className="dashboard-chat-sender">{message.own ? 'You' : counterparty}: </span>
            {message.text && <p>{message.text}</p>}
            {!!message.photos.length && <div className="dashboard-chat-photos">
              {message.photos.map((id, index) => <a key={id} href={privatePhotoPath(id)} target="_blank" rel="noopener noreferrer">
                <img src={privatePhotoPath(id)} alt={`Chat photo ${index + 1}`} width={160} height={120} loading="lazy" />
              </a>)}
            </div>}
          </li>)}
        </ol>
        {blockState?.canMessage && messages?.length === 0 && <p>No messages yet. Start the conversation below.</p>}
        {role === 'buyer' && blockState?.canMessage && selectedDeal?.meetup && !selectedDeal.meetingId && <ChatMeetupAction
          key={`${target.offer}:${selectedDeal.meetup.revision}:${selectedDeal.meetup.termsRevision}`}
          target={target} meetup={selectedDeal.meetup} onMeetups={onMeetups} onRefresh={() => setRefresh(value => value + 1)} />}
        {blockState?.canMessage && <form className="dashboard-chat-composer" id={composerId} onSubmit={send}>
          <label>Message<textarea value={draft} onChange={event => setDraft(event.target.value)} maxLength={2000} rows={1}
            disabled={busy || mediaBusy} /></label>
          <input type="file" ref={photoPicker} accept="image/jpeg,image/png,image/webp" onChange={pickPhoto}
            disabled={busy || mediaBusy || pendingPhotos.length >= 4} hidden />
          {!!pendingPhotos.length && <div className="dashboard-chat-photos">
            {pendingPhotos.map((photo, index) => <div key={photo.key}>
              <img src={photo.url} alt={`Photo to send ${index + 1}`} width={112} height={84} />
              <button type="button" className="dashboard-close" disabled={busy || mediaBusy}
                onClick={() => {
                  URL.revokeObjectURL(photo.url);
                  previewUrls.current.delete(photo.url);
                  setPendingPhotos(current => current.filter(item => item.key !== photo.key));
                }}>Remove photo {index + 1}</button>
            </div>)}
          </div>}
          {mediaError && <p role="alert">{mediaError}</p>}
        </form>}
        {!blockState?.theirs && <div className="dashboard-chat-actions dashboard-chat-composer-actions">
          {blockState?.canMessage && <>
            <button type="submit" form={composerId} className="button primary" disabled={busy || mediaBusy || (!draft.trim() && !pendingPhotos.length)}>
              {busy || mediaBusy ? 'Working…' : 'Send message'}</button>
            <ChatPriceTools key={`${target.conversation}:${target.offer}`} role={role} target={target}
              onAgreed={updatePrice} onChanged={() => setRefresh(value => value + 1)} />
            <button type="button" className="button secondary" onClick={() => photoPicker.current?.click()}
              disabled={busy || mediaBusy || pendingPhotos.length >= 4}><DashboardIcon name="image" />Add photo</button>
          </>}
          <button type="button" className="button secondary" onClick={() => aiInfo.current?.showModal()}>
            <DashboardIcon name="sparkle" />AI in chat</button>
          <button type="button" className="button secondary" disabled={busy} aria-expanded={reportOpen}
            onClick={() => { setReportOpen(value => !value); setBlockConfirm(false); setReportNotice(''); }}>Report &amp; block</button>
        </div>}
        <dialog className="dashboard-photo-modal dashboard-chat-dialog" ref={aiInfo} aria-label="AI in chat">
          <header className="dashboard-photo-modal-head"><h2>AI in chat</h2>
            <button type="button" className="button secondary" onClick={() => aiInfo.current?.close()}>Close</button></header>
          <p>Hocalist is testing AI screening for safety. Hocalist staff review relevant reported messages and flagged photos.</p>
          <Link href="/legal/community-safety">Read the safety and moderation policy</Link>
        </dialog>
      </> : <p>{thread ? 'Loading this conversation…' : 'Choose a conversation or open a deal chat from Offers.'}</p>}
      {(error || (loadError && !blockState?.theirs)) && <p role="alert">{error || loadError}
        {role === 'seller' && error.includes('Plans & Credits') && <> <a href="/billing?desktop=1#desktop-credits" target="_blank" rel="noopener noreferrer">Add credits or upgrade</a> in a new tab, then retry your reply.</>}
        {loadError && <button className="button secondary" type="button"
        onClick={() => { setLoadError(''); setRefresh(value => value + 1); }}>Refresh chats</button>}</p>}
    </section>
  </div>;
}

const pinMessages: Record<string, string> = {
  confirmed: 'Purchase confirmed.', completed_elsewhere: 'This request was completed with another seller.',
  meeting_not_accepted: 'Both sides need to confirm the meetup first.', expired: 'This meetup’s purchase PIN has expired.',
  buyer_must_open_pin: 'Ask the buyer to open the purchase PIN for this meetup.',
  invoice_acceptance_required: 'Accept the invoice before using the PIN.',
  invoice_checkout_required: 'Open invoice checkout before using the PIN.',
  invoice_case_open: 'This invoice is under review. Contact Hocalist support.',
  invoice_fee_unavailable: 'The invoice fee is unavailable. Check Plans & Credits.',
  purchase_seller_required: 'The buyer needs to select this seller for the purchase.',
  support_required: 'PIN attempts are paused. Contact Hocalist support.',
  locked: 'Too many attempts. Try again after the waiting period.',
  invalid_format: 'Enter the five-digit purchase PIN.', incorrect: 'That PIN is incorrect.',
};

function scheduleTime(value: Schedule) {
  const timestamp = new Date(value.instant ?? '');
  return Number.isNaN(timestamp.getTime()) ? `${value.date} ${value.time}` :
    new Intl.DateTimeFormat('en-US', { dateStyle: 'medium', timeStyle: 'short', timeZone: value.zone || undefined }).format(timestamp);
}

function scheduleLabel(value: Schedule) {
  return [scheduleTime(value), value.zone, value.place, value.address].filter(Boolean).join(' · ');
}

function MeetupMaps({ schedule, label }: { schedule: Schedule | null; label?: string }) {
  const query = schedule?.address || schedule?.place;
  return query ? <a className="button secondary" aria-label={label}
    href={'https://www.google.com/maps/search/?api=1&query=' + encodeURIComponent(query)}
    target="_blank" rel="noopener noreferrer"><DashboardIcon name="place" />Maps</a> :
    <button type="button" className="button secondary" aria-label={label} disabled>Maps</button>;
}

function MeetupReviewSchedule({ title, schedule, proposed, children }: {
  title: string; schedule: Schedule; proposed?: boolean; children?: ReactNode;
}) {
  return <section className="dashboard-meetup-review-schedule" data-proposed={proposed || undefined}>
    <h4>{title}</h4>
    <p><strong>{scheduleTime(schedule)}</strong>{schedule.zone && <span>{schedule.zone}</span>}</p>
    {(schedule.place || schedule.address) && <address>
      {schedule.place && <span>{schedule.place}</span>}
      {schedule.address && schedule.address !== schedule.place && <span>{schedule.address}</span>}
    </address>}
    <div className="dashboard-meetup-review-actions">
      <MeetupMaps schedule={schedule} label={proposed ? 'Open proposed meetup location in Maps' : 'Open agreed meetup location in Maps'} />
      {children}
    </div>
  </section>;
}

export function MeetupTools({ id, role, onChat, onRewards, card, onChanged, activityId, startWithPin }: {
  id: string; role: DashboardRole; onChat: (target: ChatTarget) => void; onRewards: () => void;
  card?: { title: string; party?: string | null; avatar?: string | null };
  onChanged?: () => void;
  activityId?: string;
  startWithPin?: boolean;
}) {
  const { busy, error, run } = useAction(role);
  const [meeting, setMeeting] = useState<Meeting | null>(null);
  const [loadError, setLoadError] = useState('');
  const [notice, setNotice] = useState('');
  const [refresh, setRefresh] = useState(0);
  const [mode, setMode] = useState<'reschedule' | 'cancel' | 'pin' | 'selectSeller' | null>(startWithPin && role === 'seller' ? 'pin' : null);
  const [managing, setManaging] = useState(false);
  const [reviewing, setReviewing] = useState(false);
  const reviewId = useId();
  const [pin, setPin] = useState<{ pin: string; expires: string } | null>(null);
  const [review, setReview] = useState<{ value?: string; terms: Record<string, unknown>; early: boolean }>();
  const [approval, setApproval] = useState('');
  useEffect(() => {
    const controller = new AbortController();
    deal<Meeting>(role, 'meeting', { id }, controller.signal).then(value => {
      if (!controller.signal.aborted) setMeeting(value);
    }).catch(problem => { if (!controller.signal.aborted) setLoadError(problem.message); });
    return () => controller.abort();
  }, [role, id, refresh, activityId]);
  useEffect(() => {
    if (!pin) return;
    const expiry = Date.parse(pin.expires);
    const timer = window.setTimeout(() => setPin(null), Math.min(300000, Math.max(0, expiry - Date.now())));
    return () => window.clearTimeout(timer);
  }, [pin]);
  async function update(action: string, params: Record<string, unknown>, message: string) {
    if (!meeting) return;
    setNotice('');
    const result = await run(action, { id, revision: meeting.revision, ...params });
    if (result) {
      setPin(null);
      setReview(undefined);
      setApproval('');
      setMode(null);
      if (action === 'respond') setReviewing(false);
      setNotice(message);
      setRefresh(value => value + 1);
      if (action === 'cancel') onChanged?.();
    }
  }
  async function usePin(value?: string) {
    setNotice('');
    const result = await run<{ status: string; pin: string; expires: string; review?: Record<string, unknown> }>('pin',
      { id, pin: value, review: review?.terms, approval: review?.early ? approval : review ? 'paid_and_received' : undefined });
    if (!result) return;
    setReview(undefined);
    setApproval('');
    if (result.review && ['early_approval_required', 'invoice_confirmation_required'].includes(result.status)) {
      setReview({ value, terms: result.review, early: result.status === 'early_approval_required' });
      return;
    }
    if (result.status === 'ready') setPin({ pin: result.pin, expires: result.expires });
    else {
      setPin(null);
      setNotice(pinMessages[result.status] ?? 'Could not confirm the purchase.');
      if (result.status === 'confirmed' || result.status === 'locked' || result.status === 'support_required') {
        setMode(null);
        setRefresh(value => value + 1);
      }
    }
  }
  if (!meeting) return <p role={loadError ? 'alert' : 'status'}>{loadError || 'Loading meetup details…'}</p>;
  const concluded = meeting.purchaseStatus === 'confirmed' || meeting.purchaseStatus === 'completed_elsewhere';
  const active = !concluded && meeting.status === 'accepted';
  const manageable = !concluded && (active || meeting.status === 'proposed' || meeting.status === 'reschedule_proposed');
  const pinLocked = meeting.purchaseStatus === 'locked' || meeting.purchaseStatus === 'support_required';
  const schedule = meeting.accepted;
  const showReview = meeting.pending && (!card || !meeting.awaitingYou || reviewing);
  const pinAction = active && (role === 'buyer' || (meeting.purchaseSelected && !pinLocked));
  return <div className={card ? 'dashboard-card dashboard-meetup-day' : 'dashboard-deal-tool'}>
    {card && <>
      <header className="dashboard-meetup-heading">
        <span className="dashboard-party-avatar" aria-hidden="true">{card.avatar
          ? <img src={privatePhotoPath(card.avatar)} alt="" />
          : card.party?.[0] || <DashboardIcon name="profile" />}</span>
        <div><h2>Your meetup is today</h2>{card.party && <p>{card.party}</p>}</div>
      </header>
      <div className="dashboard-meetup-body">
        <div><h3>{card.title}</h3><p className="dashboard-meetup-meta">
          {schedule?.instant && <span><DashboardIcon name="clock" />{new Date(schedule.instant).toLocaleTimeString([], {
            hour: 'numeric', minute: '2-digit', timeZone: schedule.zone || undefined,
          })}</span>}
          {schedule?.place && <span><DashboardIcon name="place" />{schedule.place}</span>}
        </p></div>
        <div className="dashboard-meetup-shortcuts" role="group" aria-label="Quick meetup actions">
          <MeetupMaps schedule={schedule} />
          <button className="button secondary" disabled={!meeting.offer || !meeting.conversation} onClick={() => {
            if (meeting.offer && meeting.conversation) onChat({ offer: meeting.offer, conversation: meeting.conversation });
          }}><DashboardIcon name="chats" />Chat</button>
        </div>
        <div className="dashboard-meetup-main-actions" role="group" aria-label="Purchase and meetup options">
          {pinAction && <button className="button primary" disabled={busy} onClick={() => {
            if (role === 'seller') setMode('pin');
            else if (!meeting.purchaseSelected) setMode('selectSeller');
            else { setMode(null); if (pin) setPin(null); else void usePin(); }
          }}><DashboardIcon name="key" />{role === 'seller' ? 'Enter buyer’s PIN' : !meeting.purchaseSelected ? 'Choose seller for purchase' :
            pin ? 'Hide purchase PIN' : 'Show purchase PIN'}</button>}
          {meeting.pending && meeting.awaitingYou ? <button type="button" className="button primary" aria-expanded={reviewing}
            aria-controls={reviewing ? reviewId : undefined} onClick={() => setReviewing(value => !value)}>Review change</button> :
          <button className="button secondary" aria-expanded={managing} onClick={() => {
            setManaging(value => !value); setMode(null); setPin(null);
          }}><DashboardIcon name="manage" />Manage</button>}
        </div>
      </div>
    </>}
    {(!card || managing || mode || pin || showReview || concluded || notice || error || loadError) && <div className={card ? 'dashboard-meetup-extra' : undefined}>
    {(!card || managing) && schedule && !showReview && <p><strong>Agreed meetup</strong><br />{scheduleLabel(schedule)}</p>}
    {showReview && meeting.pending && <section className="dashboard-meetup-review" id={reviewId} aria-labelledby={`${reviewId}-heading`}>
      <header><h3 id={`${reviewId}-heading`}>{meeting.awaitingYou ? 'Review meetup change' : 'Waiting for the other person'}</h3></header>
      <div className="dashboard-meetup-review-schedules">
        {schedule && <MeetupReviewSchedule title="Agreed meetup" schedule={schedule}>
          {meeting.awaitingYou && <button type="button" className="button secondary" disabled={busy}
            onClick={() => void update('respond', { accept: false }, 'Original meetup kept.')}>Keep This</button>}
        </MeetupReviewSchedule>}
        <MeetupReviewSchedule title="Proposed meetup" schedule={meeting.pending} proposed>
          {meeting.awaitingYou && <>
            {!schedule && <button type="button" className="button secondary" disabled={busy}
              onClick={() => void update('respond', { accept: false }, 'Meetup proposal declined.')}>Decline</button>}
            <button type="button" className="button primary" disabled={busy}
              onClick={() => void update('respond', { accept: true }, 'Meetup change accepted.')}>Accept Change</button>
          </>}
        </MeetupReviewSchedule>
      </div>
    </section>}
    {(!card || managing) && <><p>Meet in a public place. Share the purchase PIN only after completing the exchange.</p>
    {active && !meeting.pending && <MeetupSafety key={id} meeting={id}/>}
    <div className="dashboard-row-actions">
      <button className="button secondary" disabled={busy} onClick={() => { setPin(null); setLoadError(''); setRefresh(value => value + 1); }}>Refresh meetup</button>
      {!card && meeting.offer && meeting.conversation && <button className="button secondary" onClick={() => onChat({
        offer: meeting.offer!, conversation: meeting.conversation!,
      })}>Open meetup chat</button>}
      {manageable && <><button className="button secondary" disabled={busy} onClick={() => { setPin(null); setMode('reschedule'); }}>Reschedule</button>
        <button className="dashboard-close" disabled={busy} onClick={() => { setPin(null); setMode('cancel'); }}>Cancel meetup</button></>}
      {!card && active && meeting.purchaseSelected && role === 'buyer' && <button className="button primary" disabled={busy}
        onClick={() => { setMode(null); if (pin) setPin(null); else void usePin(); }}>{pin ? 'Hide purchase PIN' : 'Show purchase PIN'}</button>}
      {!card && active && !meeting.purchaseSelected && role === 'buyer' && <button className="button primary" disabled={busy}
        onClick={() => setMode('selectSeller')}>Choose seller for purchase</button>}
      {!card && active && meeting.purchaseSelected && role === 'seller' && !pinLocked && <button className="button primary" disabled={busy}
        onClick={() => setMode('pin')}>Enter buyer’s PIN</button>}
    </div></>}
    {concluded && <p role="status"><strong>{pinMessages[meeting.purchaseStatus]}</strong></p>}
    {!card && meeting.purchaseStatus === 'confirmed' && <PurchaseReview key={id+role} meeting={id} role={role}/>}
    {role === 'seller' && meeting.purchaseStatus === 'confirmed' && <button className="button secondary" disabled={busy}
      onClick={async () => {
        const result = await fetch('/api/dashboard/seller-home', {method:'POST', headers:{'Content-Type':'application/json'},
          body:JSON.stringify({action:'bookmark', id, saved:true})}).catch(() => null);
        setNotice(result?.ok ? 'Buyer saved in Customers.' : 'Saving customers requires an eligible Pro or Elite sale.');
      }}>Bookmark buyer</button>}
    {role === 'buyer' && meeting.purchaseStatus === 'confirmed' &&
      <button className="button secondary" type="button" onClick={onRewards}>View buyer rewards</button>}
    {pinLocked && <p role="status">{pinMessages[meeting.purchaseStatus]} {meeting.retry && new Date(meeting.retry).toLocaleTimeString()}</p>}
    {pin && <p className="dashboard-purchase-pin"><strong>{pin.pin}</strong> <span>Purchase PIN</span></p>}
    {mode === 'selectSeller' && active && !meeting.purchaseSelected && <div className="dashboard-confirm">
      <p>Choose this seller for the purchase? This makes the purchase PIN available for this meetup.</p>
      <button className="button primary" disabled={busy} onClick={() => void update('selectSeller', {}, 'Seller selected for this purchase.')}>
        Confirm seller choice
      </button>
    </div>}
    {mode === 'reschedule' && manageable && <form className="dashboard-editor" onSubmit={event => {
      event.preventDefault();
      void update('reschedule', { schedule: scheduleFrom(new FormData(event.currentTarget)) }, 'New time sent for approval.');
    }}>
      <ScheduleFields initial={meeting.pending ?? meeting.accepted} />
      <button className="button primary" disabled={busy}>Propose meetup change</button>
    </form>}
    {mode === 'cancel' && manageable && <form className="dashboard-editor" onSubmit={event => {
      event.preventDefault();
      void update('cancel', { reason: new FormData(event.currentTarget).get('reason') }, 'Meetup cancelled.');
    }}>
      <label>Reason<select name="reason" required defaultValue="">
        <option value="" disabled>Choose a reason</option><option>Scheduling conflict</option><option>I can no longer make it</option>
        <option>I changed my mind</option><option>Safety concern</option><option>Other</option>
      </select></label>
      <button className="button primary" disabled={busy}>Confirm cancellation</button>
    </form>}
    {active && meeting.conversation && <CallButtons conversation={meeting.conversation} />}
    {!card && meeting.offer && <InvoicePanel key={meeting.offer} id={meeting.offer} role={role} onChanged={() => {
      setPin(null); setReview(undefined); setApproval(''); setRefresh(value => value + 1);
    }} />}
    {review && <div className="dashboard-confirm">
      {review.early ? <>
        <p>Verifying this PIN before {String(review.terms.date)} ({String(review.terms.timezone)}) confirms the purchase and commits the remaining fee.
          {review.terms.funding === 'prepaid' && <> Remaining fee: {Number(review.terms.remaining_minor) / 200} HC.</>}</p>
        <label>Type I APPROVE to confirm early<input value={approval} onChange={event => setApproval(event.target.value)} /></label>
      </> : <p>Confirm you paid {usd(Number(review.terms.amount))} and received the item or service before sharing the PIN.</p>}
      <button type="button" className="button primary" disabled={busy || (review.early && approval !== 'I APPROVE')}
        onClick={() => usePin(review.value)}>Confirm and continue</button>
      <button type="button" className="button secondary" disabled={busy} onClick={() => { setReview(undefined); setApproval(''); setMode(null); }}>Cancel</button>
    </div>}
    {!review && mode === 'pin' && active && meeting.purchaseSelected && !pinLocked && <form className="dashboard-editor" onSubmit={event => {
      event.preventDefault();
      const form = event.currentTarget;
      const value = new FormData(form).get('pin');
      form.reset();
      if (typeof value === 'string') void usePin(value);
    }}>
      <label>Buyer’s five-digit PIN<input autoFocus={startWithPin} name="pin" inputMode="numeric" pattern="[0-9]{5}" autoComplete="off" maxLength={5} required /></label>
      <button className="button primary" disabled={busy}>Confirm purchase</button>
    </form>}
    {mode && !review && <button className="dashboard-close" disabled={busy} onClick={() => setMode(null)}>Go back</button>}
    {notice && notice !== pinMessages[meeting.purchaseStatus] && <p role="status">{notice}</p>}
    {(error || loadError) && <p role="alert">{error || loadError}</p>}
    </div>}
  </div>;
}
