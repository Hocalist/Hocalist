'use client';

import { useEffect, useRef, useState, type FormEvent } from 'react';
import type { DashboardRole } from '../lib/marketplace-dashboard';

const messages: Record<string, string> = {
  google_failed: 'Google sign-in could not be completed. Try again.',
  recovery_failed: 'This reset link could not be opened. Request a new link and open it in this browser.',
  signup_failed: 'This signup link could not be opened. Open it in the same browser or create a new account link.',
  role_required: 'Dashboard access is unavailable for this Hocalist account.',
  reset_complete: 'Password updated. Sign in with your new password.',
};

export default function AccountAccess({ passwordBusy }: { passwordBusy: boolean }) {
  const [mode, setMode] = useState<'options' | 'recovery' | 'signup'>('options');
  const [busy, setBusy] = useState(false);
  const [notice, setNotice] = useState('');
  useEffect(() => {
    const query = new URLSearchParams(window.location.search);
    const status = query.get('auth');
    if (status && Object.hasOwn(messages, status)) setNotice(messages[status]);
  }, []);

  async function start(flow: 'google' | 'recovery' | 'signup', fields?: FormData) {
    if (busy || passwordBusy) return;
    setBusy(true);
    setNotice('');
    try {
      const response = await fetch('/api/dashboard/auth', {
        method: 'POST', headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ mode: flow, email: fields?.get('email'), password: fields?.get('password') }),
      });
      if (!response.ok) {
        if (flow === 'signup' && response.status === 422) { setNotice('Choose a stronger password and try again.'); return; }
        if (flow === 'signup' && response.status === 429) { setNotice('Too many signup attempts. Wait before trying again.'); return; }
        throw new Error('auth_unavailable');
      }
      const info = await response.json();
      if (flow === 'google') {
        if (typeof info.url !== 'string') throw new Error('auth_unavailable');
        window.location.assign(info.url);
      } else if (flow === 'signup') {
        setMode('options');
        setNotice('Check your inbox for a confirmation link and open it in this browser. If you already have an account, sign in.');
      } else setNotice('If the email matches an account, you’ll receive a reset link. Open it in this browser.');
    } catch {
      setNotice(flow === 'google' ? messages.google_failed : flow === 'signup'
        ? 'Could not create your account. Check your details and try again.' : 'Could not request a reset link. Try again.');
    }
    finally { setBusy(false); }
  }
  function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (mode !== 'options') void start(mode, new FormData(event.currentTarget));
  }

  return <div className="dashboard-account-access">
    {mode === 'options' ? <div className="dashboard-row-actions">
      <button type="button" className="button secondary" disabled={busy || passwordBusy}
        onClick={() => void start('google')}>Continue with Google</button>
      <button type="button" className="button secondary" disabled={busy || passwordBusy}
        onClick={() => { setNotice(''); setMode('signup'); }}>Create an account</button>
      <button type="button" className="dashboard-close" disabled={busy || passwordBusy}
        onClick={() => { setNotice(''); setMode('recovery'); }}>Forgot password?</button>
    </div> : <form onSubmit={submit} key={mode}>
      {mode === 'signup' && <h3>Create your Hocalist account</h3>}
      <label>{mode === 'signup' ? 'Account email' : 'Recovery email'}
        <input name="email" type="email" autoComplete="email" required maxLength={254} /></label>
      {mode === 'signup' && <label>New password
        <input name="password" type="password" autoComplete="new-password" minLength={8} maxLength={200} required />
        <small>Use at least 8 characters.</small>
      </label>}
      <div className="dashboard-row-actions">
        <button type="submit" className="button primary" disabled={busy || passwordBusy}>
          {mode === 'signup' ? 'Send confirmation email' : 'Send reset link'}
        </button>
        <button type="button" className="button secondary" disabled={busy}
          onClick={() => { setNotice(''); setMode('options'); }}>Back</button>
      </div>
    </form>}
    {notice && <p role="status">{notice}</p>}
  </div>;
}

export function AccountSetup({ busy, onReady, onSignOut }: {
  busy: boolean; onReady: (role: DashboardRole) => void; onSignOut: () => void;
}) {
  const [role, setRole] = useState<DashboardRole>('buyer');
  const [sending, setSending] = useState(false);
  const [notice, setNotice] = useState('');
  const attempt = useRef<{ name: string; role: DashboardRole; key: string } | null>(null);

  async function create(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (busy || sending) return;
    const name = String(new FormData(event.currentTarget).get('name') ?? '').trim();
    if (!name) { setNotice('Enter the name you want to show on Hocalist.'); return; }
    if (attempt.current?.name !== name || attempt.current.role !== role) {
      attempt.current = { name, role, key: crypto.randomUUID() };
    }
    setSending(true);
    setNotice('');
    try {
      const response = await fetch('/api/dashboard/onboard', {
        method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(attempt.current),
      });
      if (response.status === 409) { window.location.reload(); return; }
      if (!response.ok) throw new Error('setup_unavailable');
      onReady(role);
    } catch { setNotice('Could not set up your profile. Try again.'); }
    finally { setSending(false); }
  }

  return <>
    <h2>Set up your Hocalist profile</h2>
    <form onSubmit={create}>
      <label>How will you use Hocalist?
        <select value={role} disabled={sending} onChange={event => setRole(event.currentTarget.value as DashboardRole)}>
          <option value="buyer">Buyer</option><option value="seller">Seller</option>
        </select>
      </label>
      <label>Display name<input name="name" autoComplete="name" maxLength={200} required disabled={sending} /></label>
      <div className="dashboard-row-actions">
        <button type="submit" className="button primary" disabled={busy || sending}>{sending ? 'Setting up…' : 'Open my dashboard'}</button>
        <button type="button" className="button secondary" disabled={busy || sending} onClick={onSignOut}>Sign out</button>
      </div>
    </form>
    {notice && <p role="status">{notice}</p>}
  </>;
}
