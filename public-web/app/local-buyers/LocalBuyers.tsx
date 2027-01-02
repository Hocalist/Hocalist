'use client';

import { useEffect, useRef, useState } from 'react';
import { MobileMenu } from '../MobileMenu';
import { siteNav } from '../site-content';
import type { BuyerRequest } from './types';

const sellerLogin = '/dashboard?role=seller';
const ranges = { 1: 'Within 1 mi', 2: '1–2 mi', 5: '2–5 mi', 10: '5–10 mi' };
const images: Record<string, string> = {
  'Mowers & trimmers': 'mower', 'Lawn mowing': 'mower',
  'Chairs & recliners': 'chair', 'Lighting & décor': 'lamp', 'Tables & desks': 'table',
};

function timeAgo(posted: number) {
  const minutes = Math.max(0, Math.floor(Date.now() / 60000) - posted);
  if (!minutes) return 'Just now';
  if (minutes < 60) return minutes + ' min ago';
  if (minutes < 1440) return Math.floor(minutes / 60) + ' hr ago';
  const days = Math.floor(minutes / 1440);
  return days + (days === 1 ? ' day ago' : ' days ago');
}

function RequestSummary({ request }: { request: BuyerRequest }) {
  const image = images[request.category];
  return <>
    <span className="request-meta">
      <span className="buyer-avatar" aria-hidden="true">LB</span>
      <span><strong>Local buyer</strong>{request.radius && <> · {ranges[request.radius]}</>}</span>
      <time>{timeAgo(request.posted)}</time>
    </span>
    <span className="request-body">
      <span className="request-art" aria-hidden="true">
        {image ? <img src={'/mobile-home/' + image + '.webp'} alt="" /> :
          <span>{request.kind === 'product' ? 'P' : 'S'}</span>}
      </span>
      <span className="request-copy">
        <span className="request-title">
          <span>{request.category}</span>
          <span className="locked-budget" role="img" aria-label="Budget locked">
            $<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.4" aria-hidden="true">
              <rect x="5" y="10" width="14" height="11" rx="3" />
              <path d="M8 10V7a4 4 0 0 1 8 0v3" />
            </svg>
          </span>
        </span>
        <span>{request.kind === 'product' ? 'Product request' : 'Service request'}</span>
      </span>
    </span>
  </>;
}

export default function LocalBuyers() {
  const [requests, setRequests] = useState<BuyerRequest[]>([]);
  const [state, setState] = useState<'loading' | 'ready' | 'error'>('loading');
  const [distance, setDistance] = useState('');
  const [sort, setSort] = useState('newest');
  const [category, setCategory] = useState('');
  const [draft, setDraft] = useState('');
  const [selected, setSelected] = useState<BuyerRequest | null>(null);
  const filters = useRef<HTMLDialogElement>(null);
  const details = useRef<HTMLDialogElement>(null);

  useEffect(() => {
    const controller = new AbortController();
    let timer: ReturnType<typeof setTimeout>;
    async function refresh() {
      try {
        const response = await fetch('/api/local-buyers', {
          cache: 'no-store', signal: controller.signal,
        });
        if (!response.ok) throw new Error('Unavailable');
        const rows: BuyerRequest[] = await response.json();
        if (controller.signal.aborted) return;
        setRequests(rows);
        setState('ready');
      } catch {
        if (controller.signal.aborted) return;
        setRequests([]);
        setState('error');
      }
      timer = setTimeout(refresh, 15000);
    }
    refresh();
    return () => { controller.abort(); clearTimeout(timer); };
  }, []);

  useEffect(() => {
    if (!selected) return;
    if (requests.some(row => row.category === selected.category && row.posted === selected.posted &&
        row.kind === selected.kind && row.radius === selected.radius)) {
      details.current?.showModal();
    } else {
      details.current?.close();
      setSelected(null);
    }
  }, [selected, requests]);

  const visible = requests.filter(row =>
    (!distance || (row.radius !== null && row.radius <= Number(distance))) &&
    (!category || row.kind === category || row.category === category));
  if (sort === 'closest') visible.sort((a, b) => (a.radius ?? 11) - (b.radius ?? 11));

  return <main id="local-buyers">
    <header className="buyer-header">
      <a href="/" aria-label="Back to home">
        <img src="/brand/hocalist-concept-wordmark.png" alt="Hocalist" />
      </a>
      <MobileMenu navItems={siteNav} ctaItems={[
        { href: '/', label: 'Back to home' }, { href: sellerLogin, label: 'Log in / Sign up' },
      ]} />
      <a className="buyer-login" href={sellerLogin}>Log in</a>
    </header>
    <h1>Find Local <em>Buyers</em></h1>
    <p className="buyer-intro">Browse local requests. Join as a seller to send a free offer.</p>
    <div className="buyer-controls">
      <select value={distance} aria-label="Search radius around Orlando" onChange={event => setDistance(event.target.value)}>
        <option value="">All areas</option>
        {[1, 2, 5, 10].map(mi => <option key={mi} value={mi}>Orlando · {mi} mi</option>)}
      </select>
      <button type="button" aria-haspopup="dialog" aria-pressed={!!category} onClick={() => {
        setDraft(category);
        filters.current?.showModal();
      }}>
        <svg width="20" height="20" viewBox="0 0 24 24" stroke="currentColor" strokeWidth="2" fill="none" aria-hidden="true">
          <path d="M2 7h11m6 0h3M2 17h3m6 0h11"/><circle cx="16" cy="7" r="3"/><circle cx="8" cy="17" r="3"/>
        </svg>
        Filters
      </button>
    </div>
    <div className="buyer-heading">
      <h2>Latest requests</h2>
      <select aria-label="Sort requests" value={sort} onChange={event => setSort(event.target.value)}>
        <option value="newest">Newest first</option>
        <option value="closest">Closest first</option>
      </select>
    </div>
    <div className="buyer-feed" aria-label="Open buyer requests">
      {visible.map((row, index) => <button type="button" key={index} className="request-card"
        aria-haspopup="dialog" onClick={() => setSelected(row)}>
        <RequestSummary request={row} />
        <span className="view-request">View request →</span>
      </button>)}
      {!visible.length && <p className="feed-status" role="status">
        {state === 'loading' ? 'Loading buyer requests…' :
          state === 'error' ? 'Buyer requests are temporarily unavailable. Retrying…' :
          requests.length ? 'No matching requests. Try a wider radius or clear your filters.' :
          'No open requests yet. New requests will appear here automatically.'}
      </p>}
    </div>
    <dialog ref={filters} aria-labelledby="filter-title">
      <button className="close" type="button" aria-label="Close filters" onClick={() => filters.current?.close()}>×</button>
      <h2 id="filter-title">Filters</h2>
      <label>Category
        <select value={draft} onChange={event => setDraft(event.target.value)}>
          <option value="">All requests</option>
          {(['product','service'] as const).map(kind => <optgroup key={kind} label={kind === 'product' ? 'Products' : 'Services'}>
            <option value={kind}>All {kind}s</option>
            {[...new Set(requests.filter(row => row.kind === kind).map(row => row.category))].sort()
              .map(label => <option key={label}>{label}</option>)}
          </optgroup>)}
        </select>
      </label>
      <button className="primary" type="button" onClick={() => { setCategory(draft); filters.current?.close(); }}>Apply filters</button>
      <button className="clear" type="button" onClick={() => { setCategory(''); setDistance(''); filters.current?.close(); }}>Clear filters</button>
    </dialog>
    <dialog ref={details} aria-labelledby="details-title" onClose={() => setSelected(null)}>
      <button className="close" type="button" aria-label="Close request" onClick={() => details.current?.close()}>×</button>
      <h2 id="details-title">Buyer request</h2>
      {selected && <RequestSummary request={selected} />}
      <div className="seller-invite">
        <strong>Can you help this buyer?</strong>
        <a className="primary" href={sellerLogin}>Join as a seller →</a>
        <p>Sign in or create a seller account to see the buyer’s budget and send a free offer.</p>
      </div>
    </dialog>
  </main>;
}
