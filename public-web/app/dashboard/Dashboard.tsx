'use client';

import { useEffect, useRef, useState, type FormEvent } from 'react';
import { BrandLoading } from '../brand-loading';
import type { DashboardEntry, DashboardRole, DashboardSection } from '../lib/marketplace-dashboard';
import ProfilePhoto, { privatePhotoPath } from './ProfilePhoto';
import RequestEditor from './RequestEditor';
import BuyerRewards from './BuyerRewards';
import { PaymentLinks } from './Payments';
import { CallService } from './Calls';
import StoreEditor, { StoreActions } from './StoreEditor';
import SellerReviews from './SellerReviews';
import { TrustedContacts } from './MeetupSafety';
import AccountTools from './AccountTools';
import { VehicleDetails } from './ProfileVerification';
import { DealChat, MeetupTools, OfferChatButton, OfferComposer, OfferWithdrawal, type ChatTarget } from './DealTools';
import { NotificationList, useDashboardNotifications } from './DashboardNotifications';
import LeadInsights from './LeadInsights';
import AccountAccess, { AccountSetup } from './AccountAccess';
import DashboardOverview, { DashboardIdentity } from './DashboardOverview';
import OfferPhotos from './OfferPhotos';
import DashboardIcon from './DashboardIcon';
import SellerHome, { type SellerProfileCache } from './SellerHome';
import SellerPanels from './SellerPanels';
import BuyerTrends from './BuyerTrends';
import SavedSellers from './SavedSellers';
import './buyer-home.css';

type Selection = {
  role: DashboardRole | null;
  section: DashboardSection | null;
  request?: Pick<DashboardEntry, 'id' | 'title'>;
  chat?: { conversation: string; offer: string | null };
  focus?: string;
  jumpTo?: string;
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
  return value.replace(/_/g, ' ').replace(/^./, letter => letter.toUpperCase());
}

function readableDate(value: string | null) {
  if (!value) return null;
  const date = new Date(value);
  return Number.isNaN(date.getTime()) ? null : new Intl.DateTimeFormat('en-US', {
    dateStyle: 'medium', timeStyle: 'short',
  }).format(date);
}

function DashboardSearch({ role, onOpen }: { role: DashboardRole; onOpen: (section: DashboardSection, entry: DashboardEntry) => void }) {
  const dialog = useRef<HTMLDialogElement>(null);
  const [query, setQuery] = useState('');
  const [results, setResults] = useState<{ section: DashboardSection; entry: DashboardEntry }[] | null>(null);
  const [failed, setFailed] = useState(false);
  const [opened, setOpened] = useState(false);
  useEffect(() => {
    if (!opened) return;
    const controller = new AbortController();
    const sections: DashboardSection[] = role === 'buyer' ? ['requests', 'offers', 'meetups'] : ['leads', 'offers', 'meetups'];
    void Promise.allSettled(sections.map(async section => {
      const response = await fetch(dashboardUrl({ role, section }), { signal: controller.signal, cache: 'no-store' });
      if (!response.ok) throw new Error('Could not load dashboard entries');
      const page: Page = await response.json();
      return page.entries.map(entry => ({ section, entry }));
    })).then(pages => {
      if (controller.signal.aborted) return;
      setFailed(pages.some(page => page.status === 'rejected'));
      setResults(pages.flatMap(page => page.status === 'fulfilled' ? page.value : []));
    });
    return () => controller.abort();
  }, [opened, role]);

  const term = query.trim().toLowerCase();
  const matches = term ? results?.filter(({ entry }) => [entry.title, entry.partyName, entry.location]
    .some(value => value?.toLowerCase().includes(term))).slice(0, 12) : [];
  return <>
    <button className="button secondary" type="button" onClick={() => {
      setQuery(''); setResults(null); setFailed(false); setOpened(true); dialog.current?.showModal();
    }}><DashboardIcon name="search" />Search Hocalist</button>
    <dialog ref={dialog} className="dashboard-photo-modal dashboard-search" aria-labelledby="dashboard-search-title" onClose={() => setOpened(false)}>
      <header className="dashboard-photo-modal-head"><h2 id="dashboard-search-title">Search your recent dashboard items</h2>
        <button type="button" className="button secondary" onClick={() => dialog.current?.close()}>Close</button>
      </header>
      <input autoFocus type="search" aria-label="Search dashboard items" placeholder="Search requests, offers, and meetups" value={query}
        onChange={event => setQuery(event.target.value)} />
      {failed && <p role="status">Some results are unavailable.</p>}
      {term && !results && <p role="status">Loading dashboard items…</p>}
      {term && results && !matches?.length && <p role="status">No matching items.</p>}
      {!!matches?.length && <ul>{matches.map(({ section, entry }) => <li key={section + entry.id}>
        <button type="button" onClick={() => { dialog.current?.close(); onOpen(section, entry); }}>
          <strong>{entry.title}</strong><small>{copy[section].label}</small>
        </button>
      </li>)}</ul>}
    </dialog>
  </>;
}

export default function Dashboard({ openRewards = false, preferSeller = false }: { openRewards?: boolean; preferSeller?: boolean }) {
  const [selection, setSelection] = useState<Selection>(
    openRewards ? { role: 'buyer', section: 'rewards' } : initialSelection,
  );
  const [load, setLoad] = useState<Load | null>(null);
  const [reload, setReload] = useState(0);
  const [busy, setBusy] = useState(false);
  const [notice, setNotice] = useState('');
  const [confirmation, setConfirmation] = useState<{
    action: 'close' | 'decline'; entry: DashboardEntry; key: string;
  } | null>(null);
  const [requestEditor, setRequestEditor] = useState<{ id?: string } | null>(null);
  const [tools, setTools] = useState<string | null>(null);
  const [startWithPin, setStartWithPin] = useState(false);
  const [showPlans, setShowPlans] = useState(false);
  const buyerDialog = useRef<HTMLDialogElement>(null);
  const [panel, setPanel] = useState<'Feed' | 'Hocatrends' | null>(null);
  function showPanel(name: 'Feed' | 'Hocatrends') {
    setPanel(name);
    buyerDialog.current?.showModal();
  }
  const sellerProfile = useRef<SellerProfileCache | null>(null);
  const [listingEditor, setListingEditor] = useState<{ id?: string } | null>(null);
  const notifications = useDashboardNotifications(load?.state === 'ready');

  useEffect(() => {
    if (load?.state === 'ready' && selection.jumpTo) {
      document.getElementById('dashboard-item-' + selection.jumpTo)?.scrollIntoView({ block: 'nearest' });
    }
  }, [load, selection.jumpTo]);

  useEffect(() => {
    const controller = new AbortController();
    fetch(dashboardUrl(selection), { signal: controller.signal, cache: 'no-store' })
      .then(async response => {
        if (controller.signal.aborted) return;
        if (response.status === 401) {
          sellerProfile.current = null;
          setLoad({ state: 'signIn' });
        }
        else if (response.status === 403) setLoad({ state: 'restricted' });
        else if (response.status === 428) setLoad({ state: 'setup' });
        else if (response.ok) {
          const page: Page = await response.json();
          if (controller.signal.aborted) return;
          if (preferSeller && !selection.role && page.roles.includes('seller')) {
            setSelection({ role: 'seller', section: null });
          } else setLoad({ state: 'ready', page });
        } else setLoad({ state: 'error' });
      })
      .catch(() => {
        if (!controller.signal.aborted) setLoad({ state: 'error' });
      });
    return () => controller.abort();
  }, [selection, reload, preferSeller]);

  useEffect(() => {
    if (load?.state !== 'ready' || load.page.section !== 'store' || listingEditor ||
        !load.page.entries.some(entry => entry.status === 'active' && entry.moderation === 'pending_review')) return;
    const controller = new AbortController();
    const timer = setTimeout(async () => {
      try {
        const response = await fetch(dashboardUrl(selection), { signal: controller.signal, cache: 'no-store' });
        if (!response.ok) return;
        const latest: Page = await response.json();
        if (controller.signal.aborted || latest.role !== 'seller' || latest.section !== 'store') return;
        const updates = new Map(latest.entries.map(entry => [entry.id, entry]));
        setLoad(current => current === load ? { state: 'ready', page: {
          ...load.page, entries: load.page.entries.map(entry => updates.get(entry.id) ?? entry),
        } } : current);
      } catch {
        // Keep the last known status when the store is offline.
      }
    }, 15000);
    return () => { controller.abort(); clearTimeout(timer); };
  }, [load, selection, listingEditor]);

  function change(next: Selection) {
    if (busy) return;
    setConfirmation(null);
    setRequestEditor(null);
    setStartWithPin(false);
    setTools(next.section === 'meetups' ? next.focus ?? next.jumpTo ?? null : null);
    setListingEditor(null);
    setNotice('');
    if (next.role !== selection.role) {
      notifications.clear();
      sellerProfile.current = null;
    }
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
      sellerProfile.current = null;
      setLoad(null);
      setSelection(openRewards ? { role: 'buyer', section: 'rewards' } : initialSelection);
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
      try {
        for (const key of Object.keys(sessionStorage)) if (key.startsWith('hocalist:payment-link:')) sessionStorage.removeItem(key);
      } catch { /* Browser storage may be unavailable. */ }
      notifications.clear();
      sellerProfile.current = null;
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
      setConfirmation(null);
      setNotice(action === 'close' ? 'Request closed.' : 'Offer declined.');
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
          onAccepted={() => { setLoad(null); setReload(value => value + 1); }}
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
  const isHome = selection.section === null;
  const hour = new Date().getHours();
  const greeting = hour < 12 ? 'Good morning' : hour < 18 ? 'Good afternoon' : 'Good evening';
  const compactRequests = isHome && page.role === 'buyer' && page.section === 'requests' && !requestEditor;
  const hasPhotoCards = page.role === 'buyer' && page.section === 'offers';
  const leadSection = page.section === 'leads' || page.section === 'recommended';
  const isChats = page.section === 'chats';
  const openChat = (chat: ChatTarget) => change({ role: page.role, section: 'chats', chat });
  const listingSaved = (message: string) => {
    setListingEditor(null);
    setNotice(message);
    setReload(value => value + 1);
  };
  const renderPanel = (meetingRequests?: ReadonlySet<string>) => compactRequests ? (
    <section className="dashboard-card buyer-requests" aria-label="My requests">
      <header><h2>My requests</h2><button className="buyer-link" onClick={() => change({ role: 'buyer', section: 'requests' })}>View all</button></header>
      {!page.entries.length && <p>No requests yet. Post a request to get offers from sellers.</p>}
      <ul>{page.entries.slice(0,4).map(entry => <li key={entry.id}>
        <button onClick={() => change({ role: 'buyer', section: 'offers', request: entry })}>
          <span className="buyer-request-icon"><DashboardIcon name="product" /></span>
          <span><strong>{entry.title}</strong>{entry.price && <small>{entry.price}</small>}</span>
          <span className="buyer-status" data-active={entry.status === 'active'}>
            {meetingRequests?.has(entry.id) ? 'Meetup confirmed' : entry.status ? readableLabel(entry.status) : 'View offers'}
          </span>
          <DashboardIcon name="arrow" />
        </button>
      </li>)}</ul>
    </section>
  ) : (
      <section className={isChats ? 'dashboard-chats-section' : 'dashboard-card dashboard-activity'} aria-labelledby="dashboard-section-title">
        <header className="dashboard-section-head">
          <div>
            <h2 id="dashboard-section-title">{section.label}</h2>
            {!isChats && <p>{selection.request?.title ?? section.description}</p>}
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
        isChats ? <DealChat key={`${page.role}:${selection.chat?.conversation ?? ''}:${selection.chat?.offer ?? ''}`}
          role={page.role} initial={selection.chat ?? null}
          onMeetups={() => change({ role: page.role, section: 'meetups' })}
          onRewards={() => change({ role: 'buyer', section: 'rewards' })} /> :
        page.section === 'rewards' ? <BuyerRewards /> :
        page.section === 'store' && listingEditor ? <StoreEditor key={listingEditor.id ?? 'new'} id={listingEditor.id}
          onClose={() => setListingEditor(null)} onSaved={listingSaved} /> :
        requestEditor ? <RequestEditor key={requestEditor.id ?? 'new'} id={requestEditor.id}
          onClose={() => setRequestEditor(null)} onPosted={() => {
          setRequestEditor(null);
          setNotice(requestEditor.id ? 'Request updated.' : 'Request posted.');
          setReload(value => value + 1);
        }} /> : <>
        {!isHome && (page.section === 'requests' || page.section === 'leads') && !selection.focus &&
          <NotificationList notices={notifications} recent onOpen={change} />}
        {page.entries.length === 0 && <p className="dashboard-empty">
          {page.recommendationState === 'locked' ? <>Recommended Leads is available on Pro and Elite. <a href="/billing?desktop=1">View plans</a></> :
            page.recommendationState === 'no_basis' ? 'Set your seller categories or service area to get recommendations.' : section.empty}
        </p>}
        {page.section === 'store' && <><PaymentLinks /><SellerReviews /></>}
        <ul className={'dashboard-list' + (hasPhotoCards || leadSection ? ' dashboard-tile-list' : '')} aria-label={section.label}>
          {page.entries.map(entry => {
            const date = readableDate(entry.date);
            return <li key={entry.id} id={'dashboard-item-' + entry.id} data-search-match={selection.jumpTo === entry.id || undefined}>
              {hasPhotoCards && <OfferPhotos key={entry.termsRevision ?? entry.id} id={entry.id} title={entry.title} photos={entry.photos} price={entry.price} seller={entry.partyName} description={entry.description} />}
              <div className="dashboard-row">
                <div>
                  {leadSection && entry.partyName && <p className="dashboard-meta">{entry.partyName}</p>}<h3>{entry.title}</h3>
                  <p className="dashboard-meta">
                    {entry.detail && <span>{page.section === 'requests' ? readableLabel(entry.detail) : entry.detail}</span>}
                    {date && <time dateTime={entry.date!}>{date}</time>}
                  </p>
                </div>
                <div className="dashboard-row-end">
                  {entry.price && <strong>{entry.price}</strong>}
                  {entry.status && <span className="dashboard-status">
                    {page.section === 'store' && entry.status === 'active'
                      ? entry.moderation === 'approved' ? 'Published' : entry.moderation === 'rejected' ? 'Not approved' : 'In review'
                      : readableLabel(entry.status)}</span>}
                </div>
              </div>
              {!hasPhotoCards && entry.photos.length > 0 && <div className="dashboard-photo-strip">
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
              {!compactRequests && entry.description && <details className="dashboard-details"><summary>Details</summary><p>{entry.description}</p></details>}
              {!!entry.matchReasons?.length && <p className="dashboard-meta">{entry.matchReasons.join(' · ')}</p>}
              {leadSection && <LeadInsights id={entry.id} onUpgrade={() => setShowPlans(true)} />}
              {leadSection && (tools === entry.id
                ? <OfferComposer id={entry.id} onClose={() => setTools(null)} onSent={message => {
                  change({ role: 'seller', section: 'offers' });
                  setNotice(message);
                }} />
                : <div className="dashboard-row-actions"><button className="button primary" onClick={() => setTools(entry.id)}>Prepare offer</button></div>)}
              {page.section === 'offers' && ((page.role === 'buyer' && (entry.status === 'submitted' || entry.status === 'selected')) ||
                (page.role === 'seller' && entry.status === 'selected' || entry.conversation)) &&
                <OfferChatButton id={entry.id} revision={entry.revision} termsRevision={entry.termsRevision}
                  beginsNegotiation={entry.status === 'submitted' && !entry.conversation} role={page.role} onChat={openChat} />}
              {page.role === 'seller' && page.section === 'offers' && entry.canWithdraw && entry.revision && tools !== entry.id &&
                (tools === 'withdraw-' + entry.id ? <OfferWithdrawal id={entry.id} revision={entry.revision}
                  onClose={() => setTools(null)} onSent={message => {
                    setTools(null); setNotice(message); setReload(value => value + 1);
                  }} /> : <button className="button secondary" type="button" onClick={() => {
                    setNotice(''); setTools('withdraw-' + entry.id);
                  }}>Withdraw offer</button>)}
              {page.role === 'seller' && page.section === 'offers' && entry.status === 'submitted' && tools !== 'withdraw-' + entry.id && (tools === entry.id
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
              {page.section === 'meetups' && tools === entry.id && <MeetupTools id={entry.id} role={page.role} onChat={openChat} startWithPin={startWithPin}
                onRewards={() => change({ role: 'buyer', section: 'rewards' })} />}
              {page.section === 'store' && entry.revision !== null && <StoreActions id={entry.id} revision={entry.revision}
                status={entry.status} moderation={entry.moderation}
                onEdit={() => { setNotice(''); setListingEditor({ id: entry.id }); }} onSaved={listingSaved} />}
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
              {page.role === 'buyer' && page.section === 'offers' && entry.status === 'submitted' &&
                entry.revision !== null && !confirmation && <div className="dashboard-row-actions">
                  <button type="button" className="dashboard-close" disabled={busy} onClick={() => {
                    setNotice(''); setConfirmation({ action: 'decline', entry, key: crypto.randomUUID() });
                  }}>Decline offer</button>
                </div>}
              {confirmation?.entry.id === entry.id && <div className="dashboard-confirm" role="group" aria-label="Confirm change">
                <p>{confirmation.action === 'close' ? 'Close this request? Sellers will no longer be able to make new offers on it.'
                  : 'Decline this seller’s offer?'}</p>
                <button type="button" className="button primary" disabled={busy} onClick={confirmAction}>{busy ? 'Saving…' :
                  confirmation.action === 'close' ? 'Confirm close' : 'Confirm decline'}</button>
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
  );
  if (page.role === 'seller') {
    return <CallService key={page.role} role={page.role}>
      <SellerHome profileCache={sellerProfile} showPlans={showPlans} onPlansOpened={() => setShowPlans(false)} section={isHome ? null : page.section} revision={reload} notices={notifications}
        onSignOut={signOut} onProfileSaved={() => {
          sellerProfile.current = null;
          setReload(value => value + 1);
        }}
        onNavigate={(section, id, pin) => {
          change({ role: 'seller', section, ...(id ? { jumpTo: id } : {}) });
          setStartWithPin(!!pin);
        }}
        onChat={openChat} onBuyer={page.roles.includes('buyer') ? () => change({ role: 'buyer', section: null }) : undefined}
        search={<DashboardSearch role="seller" onOpen={(section, entry) => change({ role: 'seller', section, jumpTo: entry.id })} />}>
        {!isHome && renderPanel()}
      </SellerHome>
    </CallService>;
  }
  function postRequest() {
    change({ role: 'buyer', section: 'requests' });
    setRequestEditor({});
  }
  const links = (section: DashboardSection | null) => change({ role: 'buyer', section });
  return <CallService key={page.role} role={page.role}><main className="dashboard-shell dashboard-integrated buyer-home">
    <DashboardIdentity role={page.role} revision={reload} toolbar={(name, avatar) => <>
      <header className="buyer-header">
        <a href="/" aria-label="Hocalist home"><img src="/brand/hocalist-concept-wordmark.png" alt="Hocalist" /></a>
        <nav aria-label="Dashboard sections">
          <button aria-current={isHome ? 'page' : undefined} onClick={() => links(null)}><DashboardIcon name="home" />Home</button>
          <button onClick={() => showPanel('Hocatrends')}><DashboardIcon name="sparkle" />Hocatrends</button>
          {(['offers','chats','Feed','rewards'] as const).map(item => item === 'Feed'
            ? <button key={item} onClick={() => showPanel(item)}><DashboardIcon name="product" />Feed</button>
            : <button key={item} aria-current={!isHome && page.section === item ? 'page' : undefined}
                onClick={() => links(item)}><DashboardIcon name={item} />{copy[item].label}</button>)}
        </nav>
        <details className="dashboard-profile-menu">
          <summary aria-label="Profile">{avatar}<span>{name}</span></summary>
          <div className="dashboard-card">
            <ProfilePhoto role="buyer" onSaved={() => setReload(value => value + 1)} />
            <SavedSellers />
            <VehicleDetails role="buyer" />
            <TrustedContacts/>
            <AccountTools/>
            {page.roles.includes('seller') && <button onClick={() => change({role:'seller',section:null})}>Switch to seller</button>}
            <button type="button" className="dashboard-sign-out" disabled={busy || notifications.busy} onClick={signOut}>Sign out</button>
          </div>
        </details>
      </header>
      <div className="buyer-title">
        <h1>{isHome ? greeting + ', ' + name.split(/\s+/)[0] : name}</h1>
        <DashboardSearch role="buyer" onOpen={(section, entry) => change({ role: 'buyer', section, jumpTo: entry.id })} />
        <button className="buyer-bell" aria-label="Notifications" onClick={() => links('notifications')}>
          <DashboardIcon name="bell" />{!!notifications.page?.unread && <span className="dashboard-unread">{notifications.page.unread}</span>}
        </button>
      </div>
    </>} />
    <dialog ref={buyerDialog} className="dashboard-photo-modal buyer-dialog" aria-labelledby="buyer-panel-title" onClose={() => setPanel(null)}>
      {panel && <><header><h2 id="buyer-panel-title">{panel}</h2>
        <button className="buyer-link" onClick={() => buyerDialog.current?.close()}>Close</button></header>
        {panel === 'Feed' ? <SellerPanels panel="Feed" buyer open={() => {}} onSignOut={signOut} onSaved={() => {}} /> : <BuyerTrends />}
      </>}
    </dialog>

      {isHome ? <DashboardOverview key={`overview-${page.role}`} role={page.role} revision={reload} notices={notifications}
        postRequest={postRequest} onNotice={change} openChat={openChat} openRewards={() => change({ role: 'buyer', section: 'rewards' })}
        openRecommended={(id, prepare) => {
          change({ role: 'seller', section: 'recommended', jumpTo: id });
          if (prepare) setTools(id);
        }}
        navigate={(next, id) => change({ role: page.role, section: next, focus: id })} primary={renderPanel}
        requests={page.section === 'requests' ? page.entries : []} /> : renderPanel()}
  </main></CallService>;
}
