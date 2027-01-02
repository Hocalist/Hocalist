'use client';

import { useRef, useState } from 'react';
import { MobileMenu } from '../MobileMenu';
import { siteNav } from '../site-content';
import { samples, type BuyerRequest } from './types';

const sellerLogin = '/dashboard?role=seller';
const ranges = { 1: 'Within 1 mi', 2: '1–2 mi', 5: '2–5 mi', 10: '5–10 mi' };
function timeAgo(minutes: number) {
  return minutes < 60 ? minutes + ' min ago' : Math.floor(minutes / 60) + ' hr ago';
}

function RequestSummary({ request }: { request: BuyerRequest }) {
  const x = (request.index % 5) * 25 + '%';
  const row = Math.floor(request.index / 5);
  return <>
    <span className="request-meta">
      <span className="buyer-avatar" aria-hidden="true" style={{ backgroundPosition: x + ' ' + row * 100 / 3 + '%' }} />
      <span><strong>{request.name}</strong> · {ranges[request.radius]}</span>
      <time>{timeAgo(request.minutes)}</time>
    </span>
    <span className="request-body">
      <span className="request-art" aria-hidden="true" style={{ backgroundPosition: x + ' ' + (row + 2) * 100 / 3 + '%' }} />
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
        <span>{request.summary}</span>
      </span>
    </span>
  </>;
}

export default function LocalBuyers() {
  const [distance, setDistance] = useState('');
  const [sort, setSort] = useState('newest');
  const [category, setCategory] = useState('');
  const [draft, setDraft] = useState('');
  const [selected, setSelected] = useState<BuyerRequest | null>(null);
  const filters = useRef<HTMLDialogElement>(null);
  const details = useRef<HTMLDialogElement>(null);

  const visible = samples.filter(row =>
    (!distance || (row.radius <= Number(distance))) &&
    (!category || row.kind === category || row.category === category));
  if (sort === 'closest') visible.sort((a, b) => a.radius - b.radius);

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
    <p className="buyer-intro">Explore sample requests. Join as a seller to send free offers to real buyers.</p>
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
      <h2>Sample requests</h2>
      <select aria-label="Sort requests" value={sort} onChange={event => setSort(event.target.value)}>
        <option value="newest">Newest first</option>
        <option value="closest">Closest first</option>
      </select>
    </div>
    <div className="buyer-feed" aria-label="Sample buyer requests">
      {visible.map(row => <button type="button" key={row.index} className="request-card"
        aria-haspopup="dialog" onClick={() => { setSelected(row); details.current?.showModal(); }}>
        <RequestSummary request={row} />
        <span className="view-request">View request →</span>
      </button>)}
      {!visible.length && <p className="feed-status" role="status">
        No matching samples. Try a wider radius or clear your filters.
      </p>}
    </div>
    <p className="sample-note">These requests, names and portraits are fictional.</p>
    <dialog ref={filters} aria-labelledby="filter-title">
      <button className="close" type="button" aria-label="Close filters" onClick={() => filters.current?.close()}>×</button>
      <h2 id="filter-title">Filters</h2>
      <label>Category
        <select value={draft} onChange={event => setDraft(event.target.value)}>
          <option value="">All requests</option>
          {(['product','service'] as const).map(kind => <optgroup key={kind} label={kind === 'product' ? 'Products' : 'Services'}>
            <option value={kind}>All {kind}s</option>
            {[...new Set(samples.filter(row => row.kind === kind).map(row => row.category))].sort()
              .map(label => <option key={label}>{label}</option>)}
          </optgroup>)}
        </select>
      </label>
      <button className="primary" type="button" onClick={() => { setCategory(draft); filters.current?.close(); }}>Apply filters</button>
      <button className="clear" type="button" onClick={() => { setCategory(''); setDistance(''); filters.current?.close(); }}>Clear filters</button>
    </dialog>
    <dialog ref={details} aria-labelledby="details-title" onClose={() => setSelected(null)}>
      <button className="close" type="button" aria-label="Close request" onClick={() => details.current?.close()}>×</button>
      <h2 id="details-title">Sample request</h2>
      {selected && <RequestSummary request={selected} />}
      <div className="seller-invite">
        <strong>Ready to find real buyers?</strong>
        <a className="primary" href={sellerLogin}>Join as a seller →</a>
        <p>Sign in or create a seller account to browse real requests and see eligible budgets.</p>
      </div>
    </dialog>
  </main>;
}
