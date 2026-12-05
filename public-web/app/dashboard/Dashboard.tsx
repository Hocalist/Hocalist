'use client';

import Link from 'next/link';
import { useEffect, useState, type FormEvent } from 'react';
import { BrandLoading } from '../brand-loading';
import type { DashboardEntry, DashboardRole, DashboardSection } from '../lib/marketplace-dashboard';
import ProfilePhoto, { privatePhotoPath } from './ProfilePhoto';
import RequestEditor from './RequestEditor';
import BuyerRewards from './BuyerRewards';
import StoreEditor, { StoreActions } from './StoreEditor';
import SellerReviews from './SellerReviews';
import { DealChat, MeetupTools, OfferChatButton, OfferComposer, type ChatTarget } from './DealTools';
import { NotificationList, useDashboardNotifications } from './DashboardNotifications';
import LeadInsights from './LeadInsights';
import AccountAccess, { AccountSetup } from './AccountAccess';

type Selection = {
  role: DashboardRole | null;
  section: DashboardSection | null;
  request?: Pick<DashboardEntry, 'id' | 'title'>;
  chat?: { conversation: string; offer: string | null };
  focus?: string;
};
type Page = {
  ok: true;
  role: DashboardRole;
  roles: DashboardRole[];
  section: DashboardSection;
  entries: DashboardEntry[];
  nextCursor: string | null;
  recommendationState?: 'locked' | 'no_basis' | 'available';
};
type Load = { state: 'signIn' | 'setup' | 'restricted' | 'error' } | { state: 'ready'; page: Page };

const copy = {
  requests: { label: 'My requests', description: 'See your product and service requests and open the offers for each one.', empty: 'You have no requests yet.' },
  offers: { label: 'Offers', description: 'Review offer prices, details, and current status.', empty: 'There are no offers here yet.' },
  chats: { label: 'Chats', description: 'Talk to the buyer or seller about a specific deal.', empty: 'You have no deal conversations yet.' },
  rewards: { label: 'Rewards', description: 'See rewards from confirmed purchases.', empty: 'You have no rewards yet.' },
  meetups: { label: 'Meetups', description: 'See the time and status of your marketplace meetups.', empty: 'You have no meetups yet.' },
  leads: { label: 'Browse requests', description: 'See what buyers are looking for and where they need it.', empty: 'There are no eligible requests to browse right now.' },
  store: { label: 'My store', description: 'Create and manage your product and service listings.', empty: 'You have no store listings yet.' },
  notifications: { label: 'Notifications', description: 'Offers, messages, meetup changes, and other marketplace updates.', empty: 'No activity yet.' },
  recommended: { label: 'Recommended Leads', description: 'Requests matched to your seller categories and service area.', empty: 'No matching requests right now.' },
};
const navigation: Record<DashboardRole, DashboardSection[]> = {
  buyer: ['requests', 'offers', 'chats', 'meetups', 'rewards', 'notifications'],
  seller: ['leads', 'recommended', 'offers', 'chats', 'meetups', 'store', 'notifications'],
};
const initialSelection: Selection = { role: null, section: null };

function dashboardUrl(selection: Selection, cursor?: string) {
  const query = new URLSearchParams();
  if (selection.role) query.set('role', selection.role);
  if (selection.section) query.set('section', selection.section);
  if (selection.request) query.set('request', selection.request.id);
  if (selection.focus) query.set('focus', selection.focus);
  if (cursor) query.set('cursor', cursor);
  return '/api/dashboard?' + query.toString();
}

function readableLabel(value: string) {
  return value.replaceAll('_', ' ').replace(/^./, letter => letter.toUpperCase());
}

function readableDate(value: string | null) {
  if (!value) return null;
  const date = new Date(value);
  return Number.isNaN(date.getTime()) ? null : new Intl.DateTimeFormat('en-US', {
    dateStyle: 'medium', timeStyle: 'short',
  }).format(date);
}

export default function Dashboard() {
  const [selection, setSelection] = useState<Selection>(initialSelection);
  const [load, setLoad] = useState<Load | null>(null);
  const [reload, setReload] = useState(0);
  const [busy, setBusy] = useState(false);
  const [notice, setNotice] = useState('');
  const [confirmation, setConfirmation] = useState<{
    action: 'close' | 'accept' | 'decline'; entry: DashboardEntry; key: string;
  } | null>(null);
  const [requestEditor, setRequestEditor] = useState<{ id?: string } | null>(null);
  const [tools, setTools] = useState<string | null>(null);
  const [listingEditor, setListingEditor] = useState<{ id?: string } | null>(null);
  const notifications = useDashboardNotifications(load?.state === 'ready');

  useEffect(() => {
    const controller = new AbortController();
    fetch(dashboardUrl(selection), { signal: controller.signal, cache: 'no-store' })
      .then(async response => {
        if (controller.signal.aborted) return;
        if (response.status === 401) setLoad({ state: 'signIn' });
        else if (response.status === 403) setLoad({ state: 'restricted' });
        else if (response.status === 428) setLoad({ state: 'setup' });
        else if (response.ok) {
          const page: Page = await response.json();
          if (!controller.signal.aborted) setLoad({ state: 'ready', page });
        } else setLoad({ state: 'error' });
      })
      .catch(() => {
        if (!controller.signal.aborted) setLoad({ state: 'error' });
      });
    return () => controller.abort();
  }, [selection, reload]);

  function change(next: Selection) {
    if (busy) return;
    setConfirmation(null);
    setRequestEditor(null);
    setTools(next.section === 'meetups' ? next.focus ?? null : null);
    setListingEditor(null);
    setNotice('');
    setLoad(null);
    setSelection(next);
  }

  async function signIn(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (busy) return;
    const credentials = new FormData(event.currentTarget);
    setBusy(true);
    setNotice('');
    try {
      const response = await fetch('/api/dashboard/login', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ email: credentials.get('email'), password: credentials.get('password') }),
      });
      if (!response.ok) {
        const body = await response.json().catch(() => null);
        setNotice(body?.message ?? 'Could not sign in. Please try again.');
        return;
      }
      notifications.clear();
      setLoad(null);
      setSelection(initialSelection);
      setReload(value => value + 1);
    } catch {
      setNotice('Could not reach Hocalist. Try again.');
    } finally {
      setBusy(false);
    }
  }

  async function signOut() {
    if (busy) return;
    setBusy(true);
    setNotice('');
    try {
      const response = await fetch('/api/session/logout', { method: 'POST' });
      if (!response.ok) throw new Error('logout');
      notifications.clear();
      setConfirmation(null);
      setRequestEditor(null);
      setListingEditor(null);
      setSelection(initialSelection);
      setLoad({ state: 'signIn' });
    } catch {
      setNotice('Could not sign out. Try again.');
    } finally {
      setBusy(false);
    }
  }

  async function loadNext(page: Page) {
    if (busy || !page.nextCursor) return;
    setBusy(true);
    setNotice('');
    try {
      const response = await fetch(dashboardUrl({
        ...selection, role: page.role, section: page.section,
      }, page.nextCursor), { cache: 'no-store' });
      if (response.status === 401) { setLoad({ state: 'signIn' }); return; }
      if (!response.ok) throw new Error('next');
      const next: Page = await response.json();
      const known = new Set(page.entries.map(entry => entry.id));
      setLoad({ state: 'ready', page: {
        ...next, entries: [...page.entries, ...next.entries.filter(entry => !known.has(entry.id))],
      } });
    } catch {
      setNotice('Could not load more activity. Try again.');
    } finally {
      setBusy(false);
    }
  }

  async function confirmAction() {
    if (busy || !confirmation) return;
    const { action, entry, key } = confirmation;
    setBusy(true);
    setNotice('');
    try {
      const response = await fetch(action === 'close' ? '/api/dashboard' : '/api/dashboard/offers', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ id: entry.id, revision: entry.revision, termsRevision: entry.termsRevision, key, action }),
      });
      if (response.status === 401) { setConfirmation(null); setLoad({ state: 'signIn' }); return; }
      if (response.status === 409) {
        setConfirmation(null);
        setNotice('This activity changed. Review its current status before trying again.');
        setReload(value => value + 1);
        return;
      }
      if (!response.ok) throw new Error('update');
      const result = await response.json();
      setConfirmation(null);
      setNotice(action === 'close' ? 'Request closed.' : action === 'accept'
        ? result.meetingStatus === 'proposed' ? 'Meetup sent for seller confirmation.' : 'Meetup confirmed.' : 'Offer declined.');
      setReload(value => value + 1);
    } catch {
      setNotice('Could not confirm this change. Review the current status or try again.');
    } finally {
      setBusy(false);
    }
  }

  if (!load) return <main className="dashboard-shell"><BrandLoading label="Opening your dashboard…" /></main>;
  if (load.state !== 'ready') {
    return <main className="dashboard-shell dashboard-welcome">
      <section className="dashboard-intro">
        <p className="eyebrow">My Hocalist</p>
        <h1>Your marketplace,<br />in one place.</h1>
        <p>Sign in with your Hocalist account to see your buyer or seller activity.</p>
      </section>
      <section className="dashboard-card dashboard-sign-in">
        {load.state === 'signIn' ? <>
          <h2>Sign in</h2>
          <form onSubmit={signIn}>
            <label>Email<input name="email" type="email" autoComplete="username" maxLength={254} required /></label>
            <label>Password<input name="password" type="password" autoComplete="current-password" maxLength={200} required /></label>
            <button type="submit" className="button primary" disabled={busy}>{busy ? 'Signing in…' : 'Sign in'}</button>
          </form>
          <AccountAccess passwordBusy={busy} />
        </> : load.state === 'setup' ? <AccountSetup busy={busy} onSignOut={signOut}
          onReady={role => change({ role, section: null })} /> : load.state === 'restricted' ? <>
          <h2>Dashboard access unavailable</h2>
          <p>An active buyer or seller account is required.</p>
          <button className="button secondary" disabled={busy} onClick={signOut}>Sign out</button>
        </> : <>
          <h2>Could not open the dashboard</h2>
          <button className="button secondary" onClick={() => setReload(value => value + 1)}>Try again</button>
        </>}
        {notice && <p className="dashboard-notice" role="status">{notice}</p>}
      </section>
    </main>;
  }

  const { page } = load;
  const section = copy[page.section];
  const leadSection = page.section === 'leads' || page.section === 'recommended';
  const openChat = (chat: ChatTarget) => change({ role: page.role, section: 'chats', chat });
  const listingSaved = (message: string) => {
    setListingEditor(null);
    setNotice(message);
    setReload(value => value + 1);
  };
  return <main className="dashboard-shell">
    <header className="dashboard-hero">
      <div>
        <p className="eyebrow">My Hocalist</p>
        <h1>{page.role === 'buyer' ? 'Buyer dashboard' : 'Seller dashboard'}</h1>
        <p>{page.role === 'buyer' ? 'Keep track of requests, offers, and meetups.' : 'Follow buyer requests, offers, meetups, and your store listings.'}</p>
      </div>
      {page.roles.length > 1 && <div className="dashboard-roles" role="group" aria-label="Dashboard role">
        {page.roles.map(role => <button key={role} type="button" aria-pressed={role === page.role} disabled={busy}
          onClick={() => change({ role, section: null })}>{readableLabel(role)}</button>)}
      </div>}
    </header>
    <div className="dashboard-grid">
      <aside className="dashboard-card dashboard-sidebar">
        <ProfilePhoto key={page.role} role={page.role} />
        <nav aria-label="Dashboard sections">
          {navigation[page.role].map(item => <button key={item} type="button"
            aria-current={item === page.section && !selection.request ? 'page' : undefined} disabled={busy || notifications.busy}
            onClick={() => change({ role: page.role, section: item })}>{copy[item].label}
            {item === 'notifications' && !!notifications.page?.unread &&
              <span className="dashboard-unread" aria-label={`${notifications.page.unread} unread`}>{notifications.page.unread}</span>}
          </button>)}
          {page.role === 'seller' && <Link href="/billing?desktop=1">Plans &amp; Credits <span aria-hidden="true">↗</span></Link>}
        </nav>
        <button type="button" className="dashboard-sign-out" disabled={busy || notifications.busy} onClick={signOut}>Sign out</button>
      </aside>
      <section className="dashboard-card dashboard-activity" aria-labelledby="dashboard-section-title">
        <header className="dashboard-section-head">
          <div>
            <h2 id="dashboard-section-title">{section.label}</h2>
            <p>{selection.request?.title ?? section.description}</p>
            {page.section === 'recommended' && <span className="dashboard-status dashboard-recommended-badge">Pro &amp; Elite benefit</span>}
          </div>
          {selection.request && <button type="button" className="button secondary" disabled={busy}
            onClick={() => change({ role: 'buyer', section: 'requests' })}>Back to requests</button>}
          {selection.focus && <button type="button" className="button secondary"
            onClick={() => change({ role: page.role, section: 'notifications' })}>Back to notifications</button>}
          {page.section === 'requests' && !requestEditor && <button type="button" className="button primary" disabled={busy}
            onClick={() => { setConfirmation(null); setNotice(''); setRequestEditor({}); }}>Post a new request</button>}
          {page.section === 'store' && !listingEditor && <button type="button" className="button primary"
            onClick={() => { setNotice(''); setListingEditor({}); }}>New listing</button>}
        </header>
        {notice && <p className="dashboard-notice" role="status">{notice}</p>}
        {page.section === 'notifications' ? <NotificationList notices={notifications} onOpen={change} /> :
        page.section === 'chats' ? <DealChat key={page.role} role={page.role} initial={selection.chat ?? null} /> :
        page.section === 'rewards' ? <BuyerRewards /> :
        page.section === 'store' && listingEditor ? <StoreEditor key={listingEditor.id ?? 'new'} id={listingEditor.id}
          onClose={() => setListingEditor(null)} onSaved={listingSaved} /> :
        requestEditor ? <RequestEditor key={requestEditor.id ?? 'new'} id={requestEditor.id}
          onClose={() => setRequestEditor(null)} onPosted={() => {
          setRequestEditor(null);
          setNotice(requestEditor.id ? 'Request updated.' : 'Request posted.');
          setReload(value => value + 1);
        }} /> : <>
        {(page.section === 'requests' || page.section === 'leads') && !selection.focus &&
          <NotificationList notices={notifications} recent onOpen={change} />}
        {page.entries.length === 0 && <p className="dashboard-empty">
          {page.recommendationState === 'locked' ? <>Recommended Leads is available on Pro and Elite. <Link href="/billing?desktop=1">View plans</Link></> :
            page.recommendationState === 'no_basis' ? 'Set your seller categories or service area to get recommendations.' : section.empty}
        </p>}
        {page.section === 'store' && <SellerReviews />}
        <ul className="dashboard-list" aria-label={section.label}>
          {page.entries.map(entry => {
            const date = readableDate(entry.date);
            return <li key={entry.id}>
              <div className="dashboard-row">
                <div>
                  <h3>{entry.title}</h3>
                  <p className="dashboard-meta">
                    {entry.detail && <span>{page.section === 'requests' ? readableLabel(entry.detail) : entry.detail}</span>}
                    {date && <time dateTime={entry.date!}>{date}</time>}
                  </p>
                </div>
                <div className="dashboard-row-end">
                  {entry.price && <strong>{entry.price}</strong>}
                  {entry.status && <span className="dashboard-status">{readableLabel(entry.status)}</span>}
                  {page.section === 'store' && entry.moderation && entry.status === 'active' &&
                    <span className="dashboard-status">{readableLabel(entry.moderation)}</span>}
                </div>
              </div>
              {entry.photos.length > 0 && <div className="dashboard-photo-strip">
                {entry.photos.map((photo, index) => <a key={photo} href={privatePhotoPath(photo)} target="_blank" rel="noopener noreferrer"
                  aria-label={`Open photo ${index + 1} for ${entry.title}`}>
                  <img src={privatePhotoPath(photo)} loading="lazy" width={144} height={112}
                    alt={page.section === 'offers' ? `Seller's product photo ${index + 1}` : `Photo ${index + 1} for ${entry.title}`} />
                </a>)}
              </div>}
              {entry.meeting && <p className="dashboard-meta">
                {entry.meeting.time && <span>Meetup {readableDate(entry.meeting.time)}</span>}
                {entry.meeting.place && <span>{entry.meeting.place}</span>}
              </p>}
              {entry.description && <details className="dashboard-details"><summary>Details</summary><p>{entry.description}</p></details>}
              {!!entry.matchReasons?.length && <p className="dashboard-meta">{entry.matchReasons.join(' · ')}</p>}
              {leadSection && <LeadInsights id={entry.id} />}
              {leadSection && (tools === entry.id
                ? <OfferComposer id={entry.id} onClose={() => setTools(null)} onSent={message => {
                  change({ role: 'seller', section: 'offers' });
                  setNotice(message);
                }} />
                : <div className="dashboard-row-actions"><button className="button primary" onClick={() => setTools(entry.id)}>Make an offer</button></div>)}
              {page.section === 'offers' && ((page.role === 'buyer' && (entry.status === 'submitted' || entry.status === 'selected')) ||
                (page.role === 'seller' && entry.status === 'selected' || entry.conversation)) &&
                <OfferChatButton id={entry.id} revision={entry.revision} termsRevision={entry.termsRevision}
                  beginsNegotiation={entry.status === 'submitted' && !entry.conversation} role={page.role} onChat={openChat} />}
              {page.role === 'seller' && page.section === 'offers' && entry.status === 'submitted' && (tools === entry.id
                ? <OfferComposer id={entry.id} editing onClose={() => setTools(null)} onSent={message => {
                  setTools(null); setNotice(message); setReload(value => value + 1);
                }} />
                : <div className="dashboard-row-actions"><button className="button secondary" onClick={() => {
                  setNotice(''); setTools(entry.id);
                }}>Edit offer</button></div>)}
              {page.section === 'meetups' && <div className="dashboard-row-actions">
                <button className="button secondary" aria-expanded={tools === entry.id}
                  onClick={() => setTools(tools === entry.id ? null : entry.id)}>
                  {tools === entry.id ? 'Hide meetup details' : 'Manage meetup'}
                </button>
              </div>}
              {page.section === 'meetups' && tools === entry.id && <MeetupTools id={entry.id} role={page.role} onChat={openChat}
                onRewards={() => change({ role: 'buyer', section: 'rewards' })} />}
              {page.section === 'store' && entry.revision !== null && <StoreActions id={entry.id} revision={entry.revision}
                status={entry.status} onEdit={() => { setNotice(''); setListingEditor({ id: entry.id }); }} onSaved={listingSaved} />}
              {page.section === 'requests' && <div className="dashboard-row-actions">
                <button type="button" className="button secondary" disabled={busy} onClick={() => change({
                  role: 'buyer', section: 'offers', request: entry,
                })}>View offers</button>
                {(entry.status === 'active' || entry.status === 'draft') && !confirmation &&
                  <button type="button" className="button secondary" disabled={busy} onClick={() => {
                    setNotice(''); setRequestEditor({ id: entry.id });
                  }}>Edit request</button>}
                {entry.status === 'active' && entry.revision !== null && !confirmation && <button type="button"
                  className="dashboard-close" disabled={busy}
                  onClick={() => { setNotice(''); setConfirmation({ action: 'close', entry, key: crypto.randomUUID() }); }}>Close request</button>}
              </div>}
              {page.role === 'buyer' && page.section === 'offers' && (entry.status === 'submitted' || entry.status === 'selected') &&
                entry.revision !== null && !confirmation && <div className="dashboard-row-actions">
                  {entry.meeting?.time && <button type="button" className="button primary" disabled={busy} onClick={() => {
                    setNotice(''); setConfirmation({ action: 'accept', entry, key: crypto.randomUUID() });
                  }}>{entry.meeting.needsSellerConfirmation ? 'Propose meetup' : 'Accept offer and meet'}</button>}
                  {entry.status === 'submitted' && <button type="button" className="dashboard-close" disabled={busy} onClick={() => {
                    setNotice(''); setConfirmation({ action: 'decline', entry, key: crypto.randomUUID() });
                  }}>Decline offer</button>}
                </div>}
              {confirmation?.entry.id === entry.id && <div className="dashboard-confirm" role="group" aria-label="Confirm change">
                <p>{confirmation.action === 'close' ? 'Close this request? Sellers will no longer be able to make new offers on it.'
                  : confirmation.action === 'accept' ? entry.meeting?.needsSellerConfirmation
                    ? 'Send this meetup time and place to the seller for confirmation?'
                    : 'Accept these offer terms and confirm the meetup?' : 'Decline this seller’s offer?'}</p>
                <button type="button" className="button primary" disabled={busy} onClick={confirmAction}>{busy ? 'Saving…' :
                  confirmation.action === 'close' ? 'Confirm close' : confirmation.action === 'accept'
                    ? entry.meeting?.needsSellerConfirmation ? 'Send meetup proposal' : 'Confirm meetup' : 'Confirm decline'}</button>
                <button type="button" className="button secondary" disabled={busy} onClick={() => setConfirmation(null)}>
                  {confirmation.action === 'close' ? 'Keep request' : 'Go back'}
                </button>
              </div>}
            </li>;
          })}
        </ul>
        {page.nextCursor && <button type="button" className="button secondary dashboard-more" disabled={busy}
          onClick={() => void loadNext(page)}>{busy ? 'Loading…' : 'Load more'}</button>}
        </>}
      </section>
    </div>
  </main>;
}
