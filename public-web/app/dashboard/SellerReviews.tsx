'use client';

import { useEffect, useState } from 'react';

type Review = { id: string; rating: number; body: string; reviewer: string };
type ReviewState = 'loading' | 'unavailable' | 'disabled' | Review[];

export default function SellerReviews() {
  const [state, setState] = useState<ReviewState>('loading');

  useEffect(() => {
    const request = new AbortController();
    async function load() {
      try {
        const response = await fetch('/api/dashboard/seller-reviews', {
          signal: request.signal,
          cache: 'no-store',
        });
        if (response.status === 404) {
          if (!request.signal.aborted) setState('disabled');
          return;
        }
        if (!response.ok) throw new Error('Could not load seller reviews');
        const result = await response.json() as { reviews: Review[] };
        if (!request.signal.aborted) setState(result.reviews);
      } catch {
        if (!request.signal.aborted) setState('unavailable');
      }
    }
    void load();
    return () => request.abort();
  }, []);

  if (state === 'disabled') return null;
  return <section aria-labelledby="seller-reviews-heading">
    <h3 id="seller-reviews-heading">Seller reviews</h3>
    {state === 'loading' && <p role="status">Loading reviews…</p>}
    {state === 'unavailable' && <p role="status">Reviews could not be loaded. Reopen My store to try again.</p>}
    {Array.isArray(state) && (state.length > 0
      ? <ul className="dashboard-list" aria-label="Reviews from confirmed purchases">
        {state.map(review => <li key={review.id}>
          <strong>{review.rating} out of 5 stars</strong>
          <p>{review.body}</p>
          <p>{review.reviewer}</p>
        </li>)}
      </ul>
      : <p>No reviews from confirmed purchases yet.</p>)}
  </section>;
}
