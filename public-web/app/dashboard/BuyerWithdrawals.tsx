'use client';

import { useEffect, useRef, useState, type FormEvent } from 'react';
import type { withdrawalStatus } from '../lib/desktop-withdrawals';

type View = { enabled: true; buyer: string; status: NonNullable<ReturnType<typeof withdrawalStatus>>;
  recipient: { ready: boolean; saved: boolean } | null } | { enabled: false };
const endpoint = '/api/dashboard/rewards/withdrawals';
const money = new Intl.NumberFormat('en-US', { style: 'currency', currency: 'USD' });
const usd = (minor: number) => money.format(minor / 100);
const states = { processing: 'Processing', paid: 'Paid', failed: 'Failed' };

export default function BuyerWithdrawals({ onBalanceChange }: { onBalanceChange: () => void }) {
  const [view, setView] = useState<View>({ enabled: false });
  const [busy, setBusy] = useState(false);
  const [checking, setChecking] = useState(false);
  const [error, setError] = useState('');
  const [notice, setNotice] = useState('');
  const [setupLink, setSetupLink] = useState('');
  const [draft, setDraft] = useState('');
  const [confirmedAmount, setConfirmedAmount] = useState<number | null>(null);
  const [refresh, setRefresh] = useState(0);
  const pending = useRef<{ scope: string; key: string } | null>(null);
  const writing = useRef(false);

  useEffect(() => {
    const focus = () => setRefresh(value => value + 1);
    window.addEventListener('focus', focus);
    return () => window.removeEventListener('focus', focus);
  }, []);

  useEffect(() => {
    const controller = new AbortController();
    setChecking(true);
    fetch(endpoint, { cache: 'no-store', signal: controller.signal }).then(async response => {
      if (!response.ok) throw Error('status');
      const next: View = await response.json();
      if (!controller.signal.aborted) setView(next);
    }).catch(() => {
      if (!controller.signal.aborted) setError('Could not load withdrawal status. Refresh to try again.');
    }).finally(() => {
      if (!controller.signal.aborted) setChecking(false);
    });
    return () => controller.abort();
  }, [refresh]);

  if (!view.enabled) return error ? <p role="status">{error}</p> : null;
  const { status, buyer, recipient } = view;
  const eligible = recipient?.ready && status.emailVerified && status.phoneVerified && status.available >= status.minimum;
  const match = /^(\d{1,8})(?:\.(\d{1,2}))?$/.exec(draft.trim());
  const amount = match ? Number(match[1]) * 100 + Number((match[2] ?? '').padEnd(2, '0')) : 0;
  const valid = amount >= status.minimum && amount <= status.available && amount > status.fee;

  async function act(action: 'manage' | 'withdraw', amount?: number) {
    if (writing.current) return;
    writing.current = true;
    setBusy(true);
    setError('');
    setNotice('');
    let scope = '';
    try {
      let key: string | undefined;
      if (action === 'withdraw') {
        scope = `hocalist-withdrawal:${buyer}:${amount}`;
        key = window.sessionStorage.getItem(scope) ?? (pending.current?.scope === scope ? pending.current.key : crypto.randomUUID());
        window.sessionStorage.setItem(scope, key);
        pending.current = { scope, key };
      }
      const response = await fetch(endpoint, { method: 'POST', cache: 'no-store',
        headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ action, amount, key }) });
      const result = await response.json();
      if (!response.ok || !result.ok) throw Error(result.message ?? 'Could not complete this action. Try again.');
      if (action === 'manage') {
        setSetupLink(result.url);
      } else {
        window.sessionStorage.removeItem(scope);
        pending.current = null;
        setConfirmedAmount(null);
        setDraft('');
        setNotice('Withdrawal requested. You can track it here or in the Hocalist app.');
        setRefresh(value => value + 1);
        onBalanceChange();
      }
    } catch (problem) {
      setError(problem instanceof Error ? problem.message : 'Could not complete this action. Try again.');
      if (action === 'withdraw') setRefresh(value => value + 1);
    } finally {
      writing.current = false;
      setBusy(false);
    }
  }

  function review(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (eligible && valid) setConfirmedAmount(amount);
  }

  return <section className="dashboard-confirm" aria-label="Withdraw rewards">
    <h3>Withdraw rewards</h3>
    <p>Minimum withdrawal {usd(status.minimum)}. Processing {usd(status.processing)}.</p>
    <div className="dashboard-row-actions">
      <button type="button" className="button secondary" disabled={busy || checking || !recipient}
        onClick={() => { setSetupLink(''); void act('manage'); }}>
        {recipient?.saved ? 'Manage payout details' : 'Set up payouts'}
      </button>
      <button type="button" className="button secondary" disabled={busy || checking}
        onClick={() => { setError(''); setRefresh(value => value + 1); onBalanceChange(); }}>Refresh withdrawal status</button>
    </div>
    {setupLink && <p><a href={setupLink} target="_blank" rel="noopener noreferrer">Continue to Stripe</a> to complete payout setup, then return here.</p>}
    {!recipient ? <p>Payout setup status is unavailable. Refresh to try again.</p> :
      !recipient.ready && <p>Complete your bank account setup in Stripe to withdraw.</p>}
    {(!status.emailVerified || !status.phoneVerified) && <p>Verify your email and phone in the Hocalist app before withdrawing.</p>}
    {status.available < status.minimum && <p>You need {usd(status.minimum - status.available)} more in available rewards to withdraw.</p>}
    {eligible && confirmedAmount === null && <form className="dashboard-editor" onSubmit={review}>
      <label>Withdrawal amount (USD)
        <input inputMode="decimal" value={draft} onChange={event => setDraft(event.target.value)}
          placeholder={(status.minimum / 100).toFixed(2)} required />
      </label>
      <button className="button primary" disabled={!valid || busy || checking}>Review withdrawal</button>
    </form>}
    {confirmedAmount !== null && eligible && <div className="dashboard-confirm">
      <p>Withdraw {usd(confirmedAmount)}. Fee {usd(status.fee)}. You receive {usd(Math.max(0, confirmedAmount - status.fee))}.</p>
      <div className="dashboard-row-actions">
        <button type="button" className="button primary"
          disabled={busy || checking || confirmedAmount > status.available || confirmedAmount < status.minimum || confirmedAmount <= status.fee}
          onClick={() => void act('withdraw', confirmedAmount)}>Confirm withdrawal</button>
        <button type="button" className="button secondary" disabled={busy} onClick={() => setConfirmedAmount(null)}>Go back</button>
      </div>
    </div>}
    {error && <p role="alert">{error}</p>}
    {notice && <p role="status">{notice}</p>}
    <h3>Withdrawal history</h3>
    {status.requests.length === 0 ? <p>No withdrawals yet.</p> : <ul className="dashboard-list" aria-label="Withdrawal history">
      {status.requests.map(row => <li key={row.id}><div className="dashboard-row">
        <div><strong>{usd(row.amount)}</strong> <time dateTime={row.date}>{new Date(row.date).toLocaleDateString()}</time>
          <p className="dashboard-meta">Fee {usd(row.fee)} · Net {usd(row.net)}</p>
          {row.status === 'processing' && <p className="dashboard-meta">Your rewards are reserved while this withdrawal is processed.</p>}
          {row.status === 'failed' && <p className="dashboard-meta">This withdrawal couldn’t be completed. Check your available rewards before trying again.</p>}
        </div>
        <span className="dashboard-status">{states[row.status]}</span>
      </div></li>)}
    </ul>}
  </section>;
}
