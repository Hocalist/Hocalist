'use client';

import Link from 'next/link';
import { useEffect, useState } from 'react';

type Insight = { state: 'locked' | 'limited' } | { state: 'available'; confirmed: number; ended: number; ongoing: number };
export default function LeadInsights({ id }: { id: string }) {
  const [open, setOpen] = useState(false);
  const [insight, setInsight] = useState<Insight | null>(null);
  const [error, setError] = useState(false);
  const [retry, setRetry] = useState(0);
  useEffect(() => {
    if (!open) return;
    const controller = new AbortController();
    fetch(`/api/dashboard/lead-insights?request=${encodeURIComponent(id)}`, { signal: controller.signal, cache: 'no-store' })
      .then(async response => {
        if (!response.ok) throw new Error('insights');
        const data: Insight = await response.json();
        if (!controller.signal.aborted) { setInsight(data); setError(false); }
      }).catch(() => { if (!controller.signal.aborted) setError(true); });
    return () => controller.abort();
  }, [id, open, retry]);
  return <div className="dashboard-lead-insight">
    <button type="button" className="button secondary" aria-expanded={open} onClick={() => {
      setInsight(null); setError(false); setOpen(value => !value);
    }}>Customer Insights</button>
    {open && <div className="dashboard-confirm">
      <span className="dashboard-status dashboard-insight-badge">Elite benefit</span>
      <h4>About this customer</h4>
      {!insight && !error && <p role="status">Loading customer history…</p>}
      {error && <p role="alert">Could not load customer history. <button className="dashboard-close" onClick={() => {
        setError(false); setRetry(value => value + 1);
      }}>Try again</button></p>}
      {insight?.state === 'locked' && <p>Customer Insights is available on the Elite plan. <Link href="/billing">View plans</Link></p>}
      {insight?.state === 'limited' && <p>This buyer hasn’t concluded enough requests to show a purchase history yet.</p>}
      {insight?.state === 'available' && <>
        <p><strong>{insight.confirmed} of {insight.ended}</strong> of this buyer’s concluded requests ended in a PIN-confirmed purchase.</p>
        {!!insight.ongoing && <p>{insight.ongoing} ongoing {insight.ongoing === 1 ? 'request' : 'requests'}.</p>}
      </>}
    </div>}
  </div>;
}
