'use client';

import { useEffect, useState, type FormEvent } from 'react';
import { adminRpc } from '../lib/admin-client';

const labels = { real: 'Verified real', test: 'Test account', unclassified: 'Unclassified' } as const;
type Cohort = keyof typeof labels;
type ReportingState = { cohort: Cohort; revision: number; locked: boolean };

function decode(value: unknown): ReportingState | null {
  if (!value || typeof value !== 'object') return null;
  const { cohort, revision, locked } = value as Record<string, unknown>;
  return (cohort === 'real' || cohort === 'test' || cohort === 'unclassified') &&
    typeof revision === 'number' && Number.isSafeInteger(revision) && revision >= 0 && typeof locked === 'boolean'
    ? { cohort, revision, locked } : null;
}

export function ReportingCohort({ membership }: { membership: string }) {
  const [current, setCurrent] = useState<ReportingState | null>(null);
  const [cohort, setCohort] = useState<Cohort>('unclassified');
  const [reason, setReason] = useState('');
  const [busy, setBusy] = useState(true);
  const [message, setMessage] = useState('');
  const [reload, setReload] = useState(0);
  useEffect(() => {
    let active = true;
    void adminRpc('admin_reporting_cohort', { p_membership: membership }).then(result => {
      if (!active) return;
      const loaded = result.ok ? decode(result.data) : null;
      setCurrent(loaded);
      if (loaded) setCohort(loaded.cohort);
      setMessage(loaded ? '' : 'Reporting classification is unavailable.');
      setBusy(false);
    });
    return () => { active = false; };
  }, [membership, reload]);

  async function save(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!current || current.locked || current.cohort === cohort || !reason.trim() || busy) return;
    setBusy(true);
    const result = await adminRpc('admin_reporting_cohort', {
      p_membership: membership, p_cohort: cohort, p_expected: current.revision, p_reason: reason.trim(),
    });
    const updated = result.ok ? decode(result.data) : null;
    setCurrent(updated);
    setMessage(updated ? 'Reporting classification saved.' : 'Could not confirm the change. Reload the classification before retrying.');
    if (updated) setReason('');
    setBusy(false);
  }

  return <section>
    <h3>Reporting classification</h3>
    {!current && <p role="status">{busy ? 'Loading classification…' : message}</p>}
    {!current && !busy && <button type="button" onClick={() => { setBusy(true); setReload(value => value + 1); }}>Reload classification</button>}
    {current?.locked && <p><strong>Test or pilot account.</strong> Billing or payout records keep this account out of verified real totals.</p>}
    {current && !current.locked && <form className="form-grid" onSubmit={save}>
      <p>This applies to all roles and past activity on this account. Verify the account’s purpose before saving.</p>
      <label>Classification<select value={cohort} onChange={event => setCohort(event.target.value as Cohort)} disabled={busy}>
        {(Object.keys(labels) as Cohort[]).map(value => <option key={value} value={value}>{labels[value]}</option>)}
      </select></label>
      <label>Reason<textarea value={reason} onChange={event => setReason(event.target.value)} required maxLength={240} disabled={busy} /></label>
      <div className="form-actions"><button className="primary" disabled={busy || cohort === current.cohort || !reason.trim()}>Save classification</button></div>
      {message && <p role="status">{message}</p>}
    </form>}
  </section>;
}
