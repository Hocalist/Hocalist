'use client';

import { useEffect, useRef, useState, type ReactNode } from 'react';
import type { DashboardEntry, DashboardSection } from '../lib/marketplace-dashboard';
import type { useDashboardNotifications } from './DashboardNotifications';
import type { ChatTarget } from './DealTools';
import DashboardIcon from './DashboardIcon';
import { privatePhotoPath } from './ProfilePhoto';
import { ResumePaymentLink } from './Payments';
import SellerPanels, { type Panel } from './SellerPanels';
import './seller-home.css';

type Offer = DashboardEntry & { budget?: string | null };
type SellerProfile = { displayName: string | null; mediaId: string | null; health: string | null };
export type SellerProfileCache = { profile: SellerProfile; fetchedAt: number; revision: number };
type Summary = {
  user: string; leads: number | null; closed: number | null; timezone: string; score: number | null;
  restricted: boolean; plan: string; unread: number | null; canEnterPin: boolean; mapsPlace: string;
  recent: Offer[]; deals: Offer[]; upcoming: { meeting: DashboardEntry; offer: Offer }[];
};
type Props = {
  profileCache: { current: SellerProfileCache | null };
  showPlans: boolean; onPlansOpened: () => void;
  section: DashboardSection | null; search: ReactNode; children: ReactNode; revision: number;
  notices: ReturnType<typeof useDashboardNotifications>;
  onNavigate: (section: DashboardSection | null, id?: string, pin?: boolean) => void;
  onChat: (chat: ChatTarget) => void; onSignOut: () => void; onBuyer?: () => void; onProfileSaved: () => void;
};

function Avatar({ name, photo }: {name?: string | null; photo?: string | null}) {
  const initials = name?.trim().split(/\s+/).slice(0, 2).map(part => part[0]).join('').toUpperCase();
  return <span className="sh-avatar" aria-hidden="true">{photo
    ? <img alt="" src={privatePhotoPath(photo)} /> : initials || <DashboardIcon name="profile" />}</span>;
}

function when(item: DashboardEntry) {
  const date = new Date(item.date!);
  const options = { timeZone: item.meeting?.zone ?? undefined };
  try {
    const day = new Intl.DateTimeFormat('en-US', { ...options, dateStyle: 'short' });
    const label = day.format(date) === day.format(new Date()) ? 'Today' :
      new Intl.DateTimeFormat('en-US', { ...options, month: 'short', day: 'numeric' }).format(date);
    return { today: label === 'Today', label: label + ', ' + new Intl.DateTimeFormat('en-US', { ...options, timeStyle: 'short' }).format(date) };
  } catch { return { today: false, label: 'View meetup details' }; }
}

function status(offer: Offer, summary: Summary) {
  const meeting = summary.upcoming.find(row => row.offer.id === offer.id)?.meeting;
  if (meeting) return meeting.status === 'accepted' ? 'Meetup confirmed' : 'Change proposed';
  if (offer.status === 'selected') return 'Offer accepted';
  if (offer.status === 'submitted') return offer.conversation ? 'In conversation' : 'Offer sent';
  return offer.status?.replaceAll('_', ' ') || 'View offer';
}

function Status({ offer, data }: { offer: Offer; data: Summary }) {
  const label = status(offer, data);
  return <span className="sh-status" data-green={['In conversation','Offer accepted','completed'].includes(label)}>{label}</span>;
}

function SellerOverview({ data, navigate, chat, panel }: {
  data: Summary; navigate: Props['onNavigate']; chat: Props['onChat']; panel: (name: Panel) => void;
}) {
  const next = data.upcoming[0];
  const place = data.mapsPlace;
  const time = next ? when(next.meeting) : null;
  const health = data.restricted ? 'Review restrictions' : data.score === 100 ? 'Good standing' :
    data.score === null ? 'Unavailable' : 'Needs attention';
  const period = data.timezone === 'UTC' ? 'This month (UTC)' : 'This month';
  return <>
    <ResumePaymentLink open={() => panel('Payment links')} />
    <div className="sh-grid">
      <div className="sh-column">
        <section className="sh-card sh-find">
          <h2>Find more buyers</h2><p>Browse new buyer requests.</p>
          <img src="/brand/seller/home-hero-art.png" alt="" />
          <button className="sh-primary" onClick={() => navigate('leads')}>Browse requests <DashboardIcon name="arrow" /></button>
        </section>
        <section className="sh-card sh-meet">
          <h2><DashboardIcon name="meeting" />Your next meetup</h2>
          {next ? <>
            <h3>{time?.label}</h3>
            <div className="sh-person"><Avatar name={next.offer.partyName} photo={next.offer.partyMediaId} />
              <span>{next.offer.partyName || 'Buyer'}<small>{next.offer.title}{next.offer.price && ' · ' + next.offer.price}</small></span></div>
            <div className="sh-quick">
              <button onClick={() => navigate('meetups', next.meeting.id)}><DashboardIcon name="product" />Details</button>
              {place ? <a href={'https://www.google.com/maps/search/?api=1&query=' + encodeURIComponent(place)}
                target="_blank" rel="noreferrer"><DashboardIcon name="place" />Maps</a> :
                <button disabled><DashboardIcon name="place" />Maps</button>}
              <button disabled={!next.offer.conversation} onClick={() => chat({ conversation: next.offer.conversation!, offer: next.offer.id })}>
                <DashboardIcon name="chats" />Message</button>
            </div>
            {data.canEnterPin && time?.today ? <button className="sh-primary" onClick={() => navigate('meetups', next.meeting.id, true)}>
              <DashboardIcon name="key" />Type buyer’s PIN</button> :
              <button className="sh-primary" onClick={() => navigate('meetups', next.meeting.id)}>
                {time?.today ? 'Manage meetup' : 'View upcoming meetup'}
              </button>}
          </> : <><p>No confirmed meetup to manage.</p><button className="sh-link" onClick={() => navigate('meetups')}>View meetups</button></>}
        </section>
      </div>
      <section className="sh-card sh-deals">
        <div className="sh-heading"><h2>Deals in progress</h2><button className="sh-link" onClick={() => navigate('offers')}>View all</button></div>
        {data.deals.length === 0 && <p>Deals appear here when a buyer opens a conversation.</p>}
        {data.deals.map(offer => <button key={offer.id} className="sh-deal" onClick={() => navigate('offers', offer.id)}>
          <span className="sh-photo">{offer.photos[0] ? <img src={privatePhotoPath(offer.photos[0])} alt="" /> : <DashboardIcon name="product" />}
            {offer.price && <b>{offer.price}</b>}</span>
          <span className="sh-deal-copy"><strong>{offer.title}</strong>
            <span className="sh-person"><Avatar name={offer.partyName} photo={offer.partyMediaId} />{offer.partyName || 'Buyer'}</span>
            <span className="sh-heading"><Status offer={offer} data={data} /><DashboardIcon name="arrow" /></span>
          </span>
        </button>)}
      </section>
      <section className="sh-column sh-metrics" aria-label="Seller activity">
        {(['Leads targeted','Deals closed'] as const).map((name,i) =>
          <button key={name} className="sh-card sh-stat" onClick={() => navigate(i ? 'offers' : 'leads')}>
            <img src={'/brand/seller/home-metric-' + (i ? 'deals' : 'target') + '.png'} alt="" />
            <span>{name}<strong>{(i ? data.closed : data.leads) ?? '—'}</strong><small>{period}</small></span>
          </button>)}
        <button className="sh-card sh-stat sh-health" onClick={() => panel('Account health')}>
          <span className="sh-medal"><DashboardIcon name="star" /></span>
          <span>Account health<strong>{data.score === null ? '—' : data.score + '/100'}</strong><small>{health}</small></span>
          {data.score !== null && <span className="sh-track"><span style={{width: data.score + '%'}} data-warning={data.restricted || data.score < 100} /></span>}
        </button>
      </section>
    </div>
    <section className="sh-recent">
      <div className="sh-heading"><h2>Recent leads</h2><button className="sh-link" onClick={() => navigate('offers')}>View all</button></div>
      <div className="sh-card sh-table">
        <div className="sh-line sh-labels" aria-hidden="true"><span>Buyer</span><span>Request</span><span>Location</span><span>Budget</span><span>Status</span></div>
        {data.recent.length === 0 && <p>Your recent offers will appear here.</p>}
        {data.recent.map(offer => <button className="sh-line" key={offer.id} onClick={() => navigate('offers', offer.id)}>
          <span className="sh-person"><Avatar name={offer.partyName} photo={offer.partyMediaId} />{offer.partyName || 'Buyer'}</span>
          <span>{offer.title}</span><span>{offer.location || '—'}</span><span>{offer.budget || '—'}</span>
          <Status offer={offer} data={data} /><DashboardIcon name="arrow" />
        </button>)}
      </div>
    </section>
  </>;
}

export default function SellerHome(props: Props) {
  const { section, onNavigate, onChat, notices, revision } = props;
  const [profile, setProfile] = useState<SellerProfile | undefined>(props.profileCache.current?.profile);
  const [data, setData] = useState<Summary>();
  const [error, setError] = useState(false);
  const [panel, setPanel] = useState<Panel | null>(null);
  const [retry, setRetry] = useState(0);
  const latest = notices.page?.items.find(item => item.target)?.id;
  const dialog = useRef<HTMLDialogElement>(null);
  useEffect(() => {
    const controller = new AbortController();
    const read = async (path: string) => {
      const response = await fetch('/api/dashboard/' + path, { signal: controller.signal, cache: 'no-store' });
      if (!response.ok) throw new Error('Unavailable');
      return response.json();
    };
    let pending = false;
    async function refresh() {
      if (pending || document.hidden) return;
      pending = true;
      try {
        const cached = props.profileCache.current;
        const fresh = cached && cached.revision === revision && Date.now() - cached.fetchedAt < 60000;
        const [person, summary] = await Promise.all([
          fresh ? cached.profile : read('profile?role=seller'),
          read('seller-home'),
        ]);
        if (controller.signal.aborted) return;
        if (!fresh) props.profileCache.current = { profile: person, fetchedAt: Date.now(), revision };
        setProfile(person);
        setData(summary);
        setError(false);
      } catch { if (!controller.signal.aborted) setError(true); }
      finally { pending = false; }
    }
    void refresh();
    document.addEventListener('visibilitychange', refresh);
    return () => { controller.abort(); document.removeEventListener('visibilitychange', refresh); };
  }, [revision, retry, latest, section, props.profileCache]);
  useEffect(() => {
    if (props.showPlans) {
      setPanel('Plans & Credits');
      dialog.current?.showModal();
      props.onPlansOpened();
    }
  }, [props.showPlans, props.onPlansOpened]);
  function open(name: Panel) { setPanel(name); dialog.current?.showModal(); }
  const now = new Date().getHours();
  const greeting = now < 12 ? 'Good morning' : now < 18 ? 'Good afternoon' : 'Good evening';
  const nav = (name: string, target: DashboardSection | null, icon: Parameters<typeof DashboardIcon>[0]['name']) =>
    <button aria-current={target === section ? 'page' : undefined} onClick={() => onNavigate(target)}>
      <DashboardIcon name={icon} />{name}
      {target === 'chats' && !!data?.unread && <span className="sh-count">{data.unread}</span>}
    </button>;
  return <main className="dashboard-shell dashboard-integrated seller-home">
    <nav className="sh-nav" aria-label="Seller dashboard">
      <a href="/" aria-label="Hocalist"><img className="sh-logo" src="/brand/hocalist-concept-wordmark.png" alt="Hocalist" /></a>
      {nav('Home', null, 'home')}{nav('Store', 'store', 'product')}{nav('Meets', 'meetups', 'meeting')}{nav('Chats', 'chats', 'chats')}
      <button onClick={() => open('Feed')}><DashboardIcon name="product" />Feed</button>
      <button onClick={() => open('Customers')}><DashboardIcon name="profile" />Customers</button>
      <button onClick={() => open('Plans & Credits')}><DashboardIcon name="rewards" />Plans &amp; Credits</button>
      <button className="sh-profile" onClick={() => open('Profile')}><Avatar name={profile?.displayName} photo={profile?.mediaId} />
        <span>{profile?.displayName || 'My profile'}<small>{data?.plan ? data.plan + ' seller' : 'Seller'}</small></span></button>
    </nav>
    <div className="sh-title">
      <h1>{greeting}{profile?.displayName ? ', ' + profile.displayName.split(/\s+/)[0] : ''}</h1>
      <div className="sh-tools">
        {!section && <button className="sh-link" onClick={() => {
          props.profileCache.current = null;
          setRetry(n => n + 1);
        }}>Refresh</button>}
        {props.search}
        <button className="sh-bell" aria-label="Notifications" onClick={() => onNavigate('notifications')}>
          <DashboardIcon name="bell" />{!!notices.page?.unread && <span className="sh-count">{notices.page.unread}</span>}
        </button>
      </div>
    </div>
    {error && <p role="alert">Could not refresh your dashboard. <button className="sh-link" onClick={() => setRetry(n => n + 1)}>Try again</button></p>}
    {section ? <>
      <div className="sh-links">
        <button className="sh-link" onClick={() => onNavigate(null)}>Back to Home</button>
        {section === 'leads' && <button className="sh-link" onClick={() => onNavigate('recommended')}>Recommended Leads</button>}
        {section === 'store' && <button className="sh-link" onClick={() => open('Google Search')}>Google Search</button>}
      </div>
      {props.children}
    </> : data ? <SellerOverview data={data} navigate={onNavigate} chat={onChat} panel={open} /> :
      !error && <p role="status">Loading your dashboard…</p>}
    <dialog ref={dialog} className="sh-dialog" aria-labelledby="sh-panel-title" onClose={() => setPanel(null)}>
      {panel && <><div className="sh-heading"><h2 id="sh-panel-title">{panel}</h2>
        <button className="sh-link" aria-label="Close" onClick={() => dialog.current?.close()}>Close</button></div>
        <SellerPanels key={panel} panel={panel} user={data?.user} open={open} score={data?.score} review={profile?.health}
          onSignOut={props.onSignOut} onBuyer={props.onBuyer} onSaved={props.onProfileSaved} />
      </>}
    </dialog>
  </main>;
}
