'use client';

import { useEffect, useState } from 'react';
import BuyerWithdrawals from './BuyerWithdrawals';
import DashboardIcon from './DashboardIcon';

type Wallet = {
  earned: number; available: number; held: number; pending: number | null;
  items: { id: string; title: string; amount: number; status: keyof typeof labels; date: string | null;
    pending: number | null; available: number | null; release: string | null }[];
};
const labels = { earned: 'Earned', held: 'On hold', reversed: 'Reversed', pending: 'Pending',
  review: 'Under review', withdrawal_review: 'Withdrawal under review' };
const money = new Intl.NumberFormat('en-US', { style: 'currency', currency: 'USD', maximumFractionDigits: 6 });

function useRewards(revision: number) {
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
  }, [refresh, revision]);
  return { wallet, error, refresh: () => { setError(false); setRefresh(value => value + 1); } };
}

export function RewardSummary({ revision, open }: { revision: number; open: () => void }) {
  const { wallet, error, refresh } = useRewards(revision);
  return <section className="dashboard-card buyer-rewards">
    <h2><DashboardIcon name="trophy" />Rewards</h2>
    {error ? <button type="button" onClick={refresh}>Could not load rewards. Retry</button> :
      <dl>{(['available', 'held'] as const).map(key => <div key={key}>
        <dt>{key === 'available' ? 'Available rewards' : 'Rewards on hold'}
          <button type="button" onClick={open} aria-label={key === 'available' ? 'About available rewards' : 'About rewards on hold'}>
            <DashboardIcon name="info" />
          </button>
        </dt>
        <dd>{wallet ? money.format(wallet[key] / 100) : '—'}</dd>
      </div>)}</dl>}
    <button className="buyer-soft" onClick={open}>View all rewards <DashboardIcon name="arrow" /></button>
  </section>;
}

export default function BuyerRewards() {
  const { wallet, error, refresh } = useRewards(0);
  return <div className="dashboard-deal-tool">
    <p>New rewards are held for 30 days after PIN confirmation. A seller dispute holds only that seller’s share. A sale dispute holds the entire reward until resolved. Earlier rewards keep their original dates.</p>
    <p>Only available rewards count toward the $20 withdrawal minimum. The withdrawal fee is $2.50.</p>
    <button type="button" className="button secondary" onClick={refresh}>Refresh rewards</button>
    {error && <p role="alert">Could not load your rewards. Try again.</p>}
    {!wallet && !error && <p role="status">Loading rewards…</p>}
    {wallet && <>
      <dl className="dashboard-reward-totals">
        <div><dt>Available rewards</dt><dd>{money.format(wallet.available / 100)}</dd></div>
        <div><dt>Total earned</dt><dd>{money.format(wallet.earned / 100)}</dd></div>
        <div><dt>On hold</dt><dd>{money.format(wallet.held / 100)}</dd>
          {wallet.pending !== null && wallet.pending > 0 && <small>Includes {money.format(wallet.pending / 100)} pending</small>}</div>
      </dl>
      {wallet.items.length === 0 ? <p>No purchase rewards yet.</p> : <ul className="dashboard-list" aria-label="Purchase rewards">
        {wallet.items.map(item => <li key={item.id}><div className="dashboard-row">
          <div><strong>{item.title}</strong>{item.date && <p><time dateTime={item.date}>{new Date(item.date).toLocaleDateString()}</time></p>}
            {item.release && <p>Expected release {new Date(item.release).toLocaleString('en-US', { dateStyle: 'medium', timeStyle: 'short' })}</p>}
            {item.pending !== null && item.pending > 0 && item.available !== null && item.available > 0 &&
              <p>{money.format(item.available / 100)} available · {money.format(item.pending / 100)} on hold</p>}</div>
          <div className="dashboard-row-end"><strong>{money.format(item.amount / 100)}</strong>
            <span className="dashboard-status">{labels[item.status]}</span></div>
        </div></li>)}
      </ul>}
    </>}
    <BuyerWithdrawals onBalanceChange={refresh} />
  </div>;
}
