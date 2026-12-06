'use client';

import { useEffect, useState } from 'react';
import BuyerWithdrawals from './BuyerWithdrawals';

type Wallet = {
  earned: number; available: number; held: number;
  items: { id: string; title: string; amount: number; status: 'earned' | 'held' | 'reversed'; date: string | null }[];
};
const money = new Intl.NumberFormat('en-US', { style: 'currency', currency: 'USD' });

export default function BuyerRewards() {
  const [wallet, setWallet] = useState<Wallet | null>(null);
  const [error, setError] = useState(false);
  const [refresh, setRefresh] = useState(0);
  useEffect(() => {
    const controller = new AbortController();
    fetch('/api/dashboard/rewards', { cache: 'no-store', signal: controller.signal }).then(async response => {
      if (!response.ok) throw new Error('wallet unavailable');
      const data: Wallet = await response.json();
      if (!controller.signal.aborted) setWallet(data);
    }).catch(() => { if (!controller.signal.aborted) setError(true); });
    return () => controller.abort();
  }, [refresh]);
  return <div className="dashboard-deal-tool">
    <p>Eligible rewards become available after the purchase PIN is confirmed and the targeting fees settle.</p>
    <button type="button" className="button secondary" onClick={() => { setError(false); setRefresh(value => value + 1); }}>Refresh rewards</button>
    {error && <p role="alert">Could not load your rewards. Try again.</p>}
    {!wallet && !error && <p role="status">Loading rewards…</p>}
    {wallet && <>
      <dl className="dashboard-reward-totals">
        <div><dt>Available rewards</dt><dd>{money.format(wallet.available / 100)}</dd></div>
        <div><dt>Total earned</dt><dd>{money.format(wallet.earned / 100)}</dd></div>
        <div><dt>On hold</dt><dd>{money.format(wallet.held / 100)}</dd></div>
      </dl>
      {wallet.items.length === 0 ? <p>No purchase rewards yet.</p> : <ul className="dashboard-list" aria-label="Purchase rewards">
        {wallet.items.map(item => <li key={item.id}><div className="dashboard-row">
          <div><strong>{item.title}</strong>{item.date && <p><time dateTime={item.date}>{new Date(item.date).toLocaleDateString()}</time></p>}</div>
          <div className="dashboard-row-end"><strong>{money.format(item.amount / 100)}</strong>
            <span className="dashboard-status">{item.status === 'held' ? 'On hold' : item.status === 'reversed' ? 'Reversed' : 'Earned'}</span></div>
        </div></li>)}
      </ul>}
    </>}
    <BuyerWithdrawals onBalanceChange={() => setRefresh(value => value + 1)} />
  </div>;
}
