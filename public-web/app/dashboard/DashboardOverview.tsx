'use client';

import { useEffect, useRef, useState, type ReactNode } from 'react';
import type { DashboardEntry, DashboardRole } from '../lib/marketplace-dashboard';
import { NotificationList, useDashboardNotifications } from './DashboardNotifications';
import { MeetupTools, OfferChatButton, type ChatTarget } from './DealTools';
import type { NotificationDestination } from '../lib/dashboard-notifications';
import { privatePhotoPath } from './ProfilePhoto';
import SavedSellers from './SavedSellers';
import DashboardIcon from './DashboardIcon';
import OfferPhotos from './OfferPhotos';

type SellerHomeSummary = {
  confirmedSales: number | null;
  ratingCount: number | null;
  averageRating: number | null;
  balanceMinor: number | null;
};

function FadeLabel({ children, heading }: { children: string; heading?: boolean }) {
  const ref = useRef<HTMLSpanElement>(null);
  const [overflow, setOverflow] = useState(false);
  useEffect(() => {
    const target = ref.current;
    if (!target) return;
    function measure() { if (target) setOverflow(target.scrollWidth > target.clientWidth); }
    measure();
    const observer = new ResizeObserver(measure);
    observer.observe(target);
    return () => observer.disconnect();
  }, [children]);
  const label = <span ref={ref} className="dashboard-fade-label" data-overflow={overflow || undefined}>{children}</span>;
  return heading ? <h3>{label}</h3> : <p>{label}</p>;
}

export function DashboardIdentity({ role, revision, action, toolbar }: {
  role: DashboardRole;
  revision: number;
  action: ReactNode;
  toolbar: (initials: string) => ReactNode;
}) {
  const [profile, setProfile] = useState<{ displayName: string | null; mediaId: string | null; health: string | null } | null>(null);
  useEffect(() => {
    const controller = new AbortController();
    fetch('/api/dashboard/profile?role=' + role, { cache: 'no-store', signal: controller.signal })
      .then(async response => { if (response.ok && !controller.signal.aborted) setProfile(await response.json()); })
      .catch(() => undefined);
    return () => controller.abort();
  }, [role, revision]);
  const label = role === 'buyer' ? 'Buyer' : 'Seller';
  const initials = profile?.displayName?.trim().split(/\s+/).slice(0, 2).map(word => word[0]).join('').toUpperCase() || label[0];
  return <>{toolbar(initials)}<header className="dashboard-profile-banner">
    {profile?.mediaId ? <img className="dashboard-avatar" src={privatePhotoPath(profile.mediaId)} alt="" /> :
      <span className="dashboard-avatar dashboard-avatar-placeholder" aria-hidden="true">{initials}</span>}
    <div><h1>{profile?.displayName || label + ' dashboard'}</h1><p><DashboardIcon name="profile" />{label}</p>
      {role === 'seller' && profile?.health && <p className="dashboard-seller-health">
        <strong>Account health</strong> <span>{profile.health === 'approved' ? 'Identity review approved' :
          profile.health === 'not_submitted' ? 'Identity review not submitted' : profile.health.replaceAll('_', ' ')}</span>
      </p>}
    </div>
    {action}
  </header></>;
}

export default function DashboardOverview({ role, revision, notices, openChat, openRewards, openRecommended, navigate, onNotice, primary, requests }: {
  role: DashboardRole;
  revision: number;
  notices: ReturnType<typeof useDashboardNotifications>;
  openChat: (chat: ChatTarget) => void;
  openRewards: () => void;
  openRecommended: (id: string, prepare: boolean) => void;
  navigate: (section: 'meetups' | 'recommended' | 'offers' | 'chats') => void;
  onNotice: (destination: NotificationDestination) => void;
  primary: (meetingRequests: ReadonlySet<string>) => ReactNode;
  requests: DashboardEntry[];
}) {
  const [data, setData] = useState<{ offers: DashboardEntry[]; meetups: DashboardEntry[]; recommended: DashboardEntry[];
    recommendationState?: 'locked' | 'no_basis' | 'available' } | null>(null);
  const [unavailable, setUnavailable] = useState(false);
  const [sales, setSales] = useState<SellerHomeSummary | null>(null);
  const latestMeetupNotice = notices.page?.items.find(item => item.target?.kind === 'meeting')?.id;
  useEffect(() => {
    const controller = new AbortController();
    async function entries(section: string): Promise<{ entries: DashboardEntry[]; recommendationState?: 'locked' | 'no_basis' | 'available' }> {
      const result = await fetch('/api/dashboard?role=' + role + '&section=' + section +
        (role === 'buyer' && section === 'offers' ? '&home=1' : ''), {
        cache: 'no-store', signal: controller.signal,
      });
      if (!result.ok) throw new Error('dashboard information unavailable');
      return result.json();
    }
    void Promise.allSettled([entries('offers'), entries('meetups'), ...(role === 'seller' ? [entries('recommended')] : [])])
      .then(result => {
        if (controller.signal.aborted) return;
        const read = (index: number) => result[index]?.status === 'fulfilled' ? result[index].value : null;
        setData({ offers: read(0)?.entries ?? [], meetups: read(1)?.entries ?? [],
          recommended: read(2)?.entries ?? [], recommendationState: read(2)?.recommendationState });
        setUnavailable(result.some(item => item.status === 'rejected'));
      });
    if (role === 'seller') {
      void fetch('/api/dashboard/profile?role=seller&view=home-summary', { cache: 'no-store', signal: controller.signal })
        .then(async response => {
          if (!response.ok) return;
          const result: SellerHomeSummary = await response.json();
          if (!controller.signal.aborted) setSales(result);
        }).catch(() => undefined);
    }
    return () => controller.abort();
  }, [role, revision, latestMeetupNotice]);

  const offersById = new Map(data?.offers.map(offer => [offer.id, offer]));
  const confirmedMeetups = data?.meetups.filter(item => (item.status === 'accepted' || item.status === 'reschedule_proposed') && item.offerId &&
    offersById.get(item.offerId)?.status === 'selected') ?? [];
  const meetingRequests = new Set(confirmedMeetups.flatMap(item => item.requestId ? [item.requestId] : []));
  const activeMeeting = confirmedMeetups.find(item => {
    if (!item.date) return false;
    const dayFormat = new Intl.DateTimeFormat('en-US', { dateStyle: 'short', timeZone: item.meeting?.zone ?? undefined });
    return dayFormat.format(new Date(item.date)) === dayFormat.format(new Date());
  });
  const deals = data?.offers.filter(item => item.conversation && ['submitted', 'selected'].includes(item.status ?? '') &&
    (role === 'seller' || item.buyerReplied === true)) ?? [];
  const requestTitles = new Map(requests.map(request => [request.id, request.title]));
  const meetupOffer = activeMeeting?.offerId ? offersById.get(activeMeeting.offerId) : null;
  const activeMeetingNotice = notices.page?.items.find(item => item.target?.kind === 'meeting' && item.target.id === activeMeeting?.id)?.id;
  const today = activeMeeting ? <MeetupTools key={activeMeeting.id} id={activeMeeting.id} role={role}
    onChat={openChat} onRewards={openRewards} card={{ title: activeMeeting.title, party: meetupOffer?.partyName, avatar: meetupOffer?.partyMediaId }}
    activityId={activeMeetingNotice} onChanged={() => navigate('meetups')} /> : <section className="dashboard-card dashboard-meetup-day dashboard-meetup-locked" aria-label="Meetup card locked">
      <header className="dashboard-meetup-heading">
        <span className="dashboard-party-avatar dashboard-meetup-lock-icon"><DashboardIcon name="lock" /></span>
        <div><h2>Meetup day</h2><p>{data ? 'No meetup to manage today' : 'Loading meetups…'}</p></div>
        <span className="dashboard-status">Locked</span>
      </header>
      <div className="dashboard-meetup-body">
        <strong>Your meetup card will unlock here</strong>
        <p>Meetup actions are available on the day of a confirmed meetup.</p>
      </div>
    </section>;
  const progress = <section className="dashboard-card dashboard-overview-panel dashboard-deal-panel">
      <h2>Deals in progress</h2>
      {!deals.length && <p>{data ? 'No active conversations yet.' : 'Loading deals…'}</p>}
      <div className="dashboard-overview-deals">
        {deals.slice(0, 3).map(item => {
          const meeting = data?.meetups.find(entry => entry.offerId === item.id);
          const status = meeting?.status === 'reschedule_proposed' ? 'Meetup change requested' :
            meeting?.status === 'accepted' ? 'Meetup confirmed' : 'In conversation';
          const title = requestTitles.get(item.requestId ?? '') ?? item.title;
          const chat = (onChat: (target: ChatTarget) => void) => <OfferChatButton id={item.id}
            revision={item.revision} termsRevision={item.termsRevision} beginsNegotiation={false}
            role={role} onChat={onChat} compact />;
          function card(action: ReactNode) {
            return <>
            <div className="dashboard-deal-image">
              {item.photos[0] ? <img src={privatePhotoPath(item.photos[0])} alt="" loading="lazy" /> :
                <span>No photo</span>}
              {item.price && <strong>{item.price}</strong>}
            </div>
            <div className="dashboard-deal-identity">
              <span className="dashboard-party-avatar" aria-hidden="true">
                {item.partyMediaId ? <img src={privatePhotoPath(item.partyMediaId)} alt="" loading="lazy" /> :
                  item.partyName?.[0] || <DashboardIcon name="profile" />}
              </span>
              <div>{item.partyName && <FadeLabel>{item.partyName}</FadeLabel>}
                <FadeLabel heading>{title}</FadeLabel></div>
            </div>
            <div className="dashboard-deal-footer">
              <span className="dashboard-status" data-state={meeting?.status}>{status}</span>
              {action}
            </div>
            </>;
          }
          return <article key={item.id} className={role === 'buyer' ? 'dashboard-home-deal-card' : undefined}>
            {role === 'buyer' ? <OfferPhotos id={item.id} title={title} photos={item.photos}
              seller={item.partyName} price={item.price} description={item.description}
              actions={close => <>
                {chat(target => { close(); openChat(target); })}
                {meeting && <MeetupTools id={meeting.id} role={role} onChat={target => { close(); openChat(target); }}
                  onRewards={() => { close(); openRewards(); }} />}
              </>}
              trigger={open => card(<button type="button" className="button secondary dashboard-home-deal-details"
                onClick={open} aria-label={'View details for ' + title}>View details</button>)} />
              : card(chat(openChat))}
          </article>;
        })}
      </div>
    </section>;
  const recommended = <section className="dashboard-card dashboard-overview-panel">
    <header className="dashboard-overview-card-head">
      <h2>Recommended leads</h2>
      <button className="dashboard-overview-link" type="button" onClick={() => navigate('recommended')} aria-label="View all recommended leads">
        <DashboardIcon name="arrow" />View all
      </button>
    </header>
    {data?.recommended.slice(0, 2).map(item => <article key={item.id} className="dashboard-overview-match">
      <div className="dashboard-overview-match-person">
        <span className="dashboard-party-avatar" aria-hidden="true">{item.partyName?.[0] ?? <DashboardIcon name="profile" />}</span>
        <div>{item.partyName && <strong>{item.partyName}</strong>}<p>{item.title}</p></div>
      </div>
      <p className="dashboard-overview-match-label">{[item.matchReasons?.[0], item.price].filter(Boolean).join(' · ')}</p>
      <div className="dashboard-row-actions">
        <button className="button secondary" type="button" onClick={() => openRecommended(item.id, false)}>Open request</button>
        <button className="button primary" type="button" onClick={() => openRecommended(item.id, true)}>Prepare offer</button>
      </div>
    </article>)}
    {data?.recommendationState === 'locked' && <><p>Get matched to buyer requests with Pro or Elite.</p>
      <a className="button secondary" href="/billing?desktop=1">See seller plans</a></>}
    {data?.recommendationState !== 'locked' && !data?.recommended.length && <p>
      {data ? 'No matching requests right now.' : 'Loading recommendations…'}</p>}
  </section>;
  const salesCard = <section className="dashboard-card dashboard-overview-panel">
        <h2>Sales overview</h2>
        <dl className="dashboard-sales-metrics">
          <div><dt>Confirmed sales</dt><dd>{sales?.confirmedSales ?? '—'}</dd></div>
          <div><dt>Average rating</dt><dd>{sales?.averageRating != null && <DashboardIcon name="star" />}
            {sales?.averageRating?.toFixed(1) ?? (sales?.ratingCount === 0 ? 'No reviews yet' : '—')}
            {!!sales?.ratingCount && <small> {sales.ratingCount} {sales.ratingCount === 1 ? 'review' : 'reviews'}</small>}</dd></div>
        </dl>
      </section>;
  const credits = <section className="dashboard-card dashboard-overview-panel dashboard-overview-credits">
        <h2>HocaCredits</h2>
        <div className="dashboard-overview-card-head">
          <div><strong>{sales?.balanceMinor == null ? '—' : (sales.balanceMinor / 100).toFixed(2) + ' HC'}</strong><p>Available balance</p></div>
          <a className="button primary" href="/billing?desktop=1#desktop-credits"><DashboardIcon name="plus" />Add credits</a>
        </div>
        <a className="dashboard-overview-link" href="/billing?desktop=1"><DashboardIcon name="arrow" />Plans &amp; Credits</a>
      </section>;
  const activity = <div className="dashboard-card dashboard-overview-activity"><NotificationList notices={notices} recent onOpen={onNotice} /></div>;
  const loadNotice = unavailable && <p role="status">Some dashboard sections could not be loaded. Try opening the section directly.</p>;
  if (role === 'seller') {
    const unreadChat = notices.combined.find(item => !item.read && item.target?.kind === 'chat');
    const target = unreadChat?.target;
    const activeDeal = deals[0];
    const chat = target?.deal ? { conversation: target.id, offer: target.deal } :
      activeDeal?.conversation ? { conversation: activeDeal.conversation, offer: activeDeal.id } : null;
    return <div className="dashboard-seller-action-hub">
      <section className="dashboard-card dashboard-overview-panel dashboard-attention">
        <h2>Needs attention</h2>
        <div className="dashboard-overview-card-head">
          <div><h3>{unreadChat?.title ?? activeDeal?.title ?? (data ? 'You’re caught up' : 'Loading deals…')}</h3>
            {unreadChat?.body && <p>{unreadChat.body}</p>}</div>
          {chat && <button type="button" className="button primary" onClick={() => openChat(chat)}>
            <DashboardIcon name="chats" />Open chat
          </button>}
        </div>
      </section>
      <div className="dashboard-seller-action-grid">{recommended}<div>{today}</div>{salesCard}{credits}</div>
      {activity}
      {loadNotice}
    </div>;
  }
  return <div className="dashboard-home-layout">
    <div className="dashboard-overview-rail">
      {primary(meetingRequests)}
      {progress}
    </div>
    <div className="dashboard-overview-rail">
      {today}
      <SavedSellers />
      {activity}
      {loadNotice}
    </div>
  </div>;
}
