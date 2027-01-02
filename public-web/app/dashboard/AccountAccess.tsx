'use client';

import { useEffect, useRef, useState, type FormEvent } from 'react';
import type { DashboardRole } from '../lib/marketplace-dashboard';
import { agreementSections, agreementVersion } from '../lib/agreement-policy';
import policies from '../legal/policies.json';

const messages: Record<string, string> = {
  google_failed: 'Google sign-in could not be completed. Try again.',
  recovery_failed: 'This reset link could not be opened. Request a new link and open it in this browser.',
  signup_failed: 'This signup link could not be opened. Open it in the same browser or create a new account link.',
  role_required: 'Dashboard access is unavailable for this Hocalist account.',
  reset_complete: 'Password updated. Sign in with your new password.',
  deletion_email: 'Check your email to finish reviewing your deletion request in Hocalist.',
};

type AccessProps = {
  passwordBusy: boolean;
  mobile?: { signIn: (event: FormEvent<HTMLFormElement>) => void; notice: string };
};

export default function AccountAccess({ passwordBusy, mobile }: AccessProps) {
  const [visible, setVisible] = useState(false);
  const [mode, setMode] = useState<'options' | 'recovery' | 'signup'>('options');
  const [busy, setBusy] = useState(false);
  const [notice, setNotice] = useState('');
  useEffect(() => {
    const query = new URLSearchParams(window.location.search);
    const status = query.get('deletion')==='email'?'deletion_email':query.get('auth');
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
        changeMode('options');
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

  function changeMode(next: typeof mode) {
    setNotice('');
    setVisible(false);
    setMode(next);
  }

  const google = <button type="button" className="button secondary" disabled={busy || passwordBusy}
    onClick={() => void start('google')}>
    {mobile && <img alt="" src="/dashboard/mobile/assets/assets/auth/social-google.png" width="26" height="26" />}
    Continue with Google
  </button>;

  if (mobile && mode !== 'recovery') {
    const creating = mode === 'signup';
    const disabled = busy || passwordBusy;
    return <>
      {creating ? <h1 className="access-signup">Create an <em>account.</em></h1> : <h1>Welcome <em>back.</em></h1>}
      <p className="access-intro">{creating ? 'Join Hocalist as a buyer or seller.' : 'Sign in to Hocalist'}</p>
      <div className="access-card">
        {google}
        <div className="access-divider">or</div>
        <form key={mode} onSubmit={creating ? submit : mobile.signIn}>
          <label htmlFor="login-email">Email</label>
          <div className="access-field">
            <svg viewBox="0 0 24 24" aria-hidden="true">
              <rect x="2" y="4" width="20" height="16" rx="3"/><path d="M2 6l10 7 10-7"/>
            </svg>
            <input id="login-email" name="email" type="email" autoComplete={creating ? 'email' : 'username'}
              placeholder="you@example.com" maxLength={254} required disabled={disabled} />
          </div>
          <div className="access-row">
            <label htmlFor="login-password">{creating ? 'New password' : 'Password'}</label>
            {!creating && <button type="button" disabled={disabled} onClick={() => changeMode('recovery')}>Forgot password?</button>}
          </div>
          <div className="access-field">
            <svg viewBox="0 0 24 24" aria-hidden="true">
              <rect x="4" y="10" width="16" height="12" rx="3"/><path d="M7 10V7a5 5 0 0110 0v3"/>
            </svg>
            <input id="login-password" name="password" type={visible ? 'text' : 'password'}
              autoComplete={creating ? 'new-password' : 'current-password'} spellCheck={false} autoCapitalize="none"
              placeholder={creating ? 'At least 8 characters' : 'Enter your password'}
              minLength={creating ? 8 : undefined} maxLength={200} required disabled={disabled} />
            <button type="button" aria-label={visible ? 'Hide password' : 'Show password'}
              disabled={disabled} onClick={() => setVisible(!visible)}>
              <svg viewBox="0 0 24 24" aria-hidden="true">
                <path d="M1 12Q12 -4 23 12Q12 28 1 12Z"/><circle cx="12" cy="12" r="3.5"/>
                {visible && <path d="M2 2l20 20"/>}
              </svg>
            </button>
          </div>
          <button type="submit" className="button primary" disabled={disabled}>
            {creating ? (busy ? 'Creating account…' : 'Create account') : (passwordBusy ? 'Signing in…' : 'Sign in')}
            <span aria-hidden="true">→</span>
          </button>
          {creating && <p className="access-confirm">We’ll email you a link to confirm your account.</p>}
        </form>
        {notice && <p role="status">{notice}</p>}
        {!creating && mobile.notice && <p role="alert">{mobile.notice}</p>}
      </div>
      <p className="access-create">{creating ? 'Already have an account?' : 'New to Hocalist?'}{' '}
        <button type="button" disabled={disabled} onClick={() => changeMode(creating ? 'options' : 'signup')}>
          {creating ? 'Sign in' : 'Create an account'}
        </button>
      </p>
    </>;
  }

  return <div className="dashboard-account-access">
    {mode === 'options' ? <div className="dashboard-row-actions">
      {google}
      <button type="button" className="button secondary" disabled={busy || passwordBusy}
        onClick={() => changeMode('signup')}>Create an account</button>
      <button type="button" className="dashboard-close" disabled={busy || passwordBusy}
        onClick={() => changeMode('recovery')}>Forgot password?</button>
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
          onClick={() => changeMode('options')}>Back</button>
      </div>
    </form>}
    {notice && <p role="status">{notice}</p>}
  </div>;
}

function FirstLogin({ onAccepted, onSignOut }: { onAccepted: () => void; onSignOut: () => void }) {
  const [opened, setOpened] = useState<string[]>([]);
  const [checked, setChecked] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState(false);
  const ready = agreementSections.every(slug => opened.includes(slug));
  async function accept() {
    if (!ready || !checked || busy) return;
    setBusy(true);
    setError(false);
    try {
      const response = await fetch('/api/dashboard/agreement', {
        method: 'POST', headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ version: agreementVersion, opened, agreed: true }),
      });
      if (!response.ok || !(await response.json()).accepted) throw Error('Agreement unavailable');
      onAccepted();
    } catch {
      setError(true);
      setBusy(false);
    }
  }
  return <section className="dashboard-agreement">
    <h2>Review Hocalist’s terms</h2>
    <h3>Who can see your requests?</h3>
    <p>Anyone can see a preview of new requests you publish in Find Local Buyers. Your budget, address and contact details stay out of the public feed.</p>
    <h3>How we use AI</h3>
    <p>We may use AI to check listing text and photos for unsafe or prohibited content and flag uncertain cases for our team.
      AI can make mistakes. Please report inappropriate content to Hocalist.</p>
    {agreementSections.map(slug => {
      const policy = policies.find(item => item.slug === slug)!;
      return <details key={slug} onToggle={event => {
        if (event.currentTarget.open) setOpened(list => list.includes(slug) ? list : [...list, slug]);
      }}>
        <summary data-read={opened.includes(slug)}>{policy.title}{opened.includes(slug) && ' ✓'}</summary>
        <div tabIndex={0} aria-label={policy.title}>
          <p>{policy.lead}</p>
          {policy.sections.map(section => <section key={section.title}>
            <h4>{section.title}</h4>
            {section.body.map(text => <p key={text}>{text}</p>)}
          </section>)}
        </div>
      </details>;
    })}
    <label><input type="checkbox" checked={checked} disabled={!ready || busy}
      onChange={event => setChecked(event.target.checked)} />
      I agree to the Terms of Service and Community, Safety &amp; Moderation rules. I’ve read the Privacy Policy and understand how Hocalist shares request previews and uses AI.</label>
    {error && <p role="alert">Could not save your acknowledgment. Try again.</p>}
    <div className="dashboard-row-actions">
      <button type="button" className="button primary" disabled={!ready || !checked || busy} onClick={accept}>OK</button>
      <button type="button" className="button secondary" disabled={busy} onClick={onSignOut}>Sign out</button>
    </div>
  </section>;
}

export function AccountSetup({ busy, onReady, onSignOut, onAccepted }: {
  busy: boolean; onReady: (role: DashboardRole) => void; onSignOut: () => void;
  onAccepted: () => void;
}) {
  const [role, setRole] = useState<DashboardRole>('buyer');
  const [sending, setSending] = useState(false);
  const [notice, setNotice] = useState('');
  const attempt = useRef<{ name: string; role: DashboardRole; key: string } | null>(null);
  const [agreement, setAgreement] = useState<'loading' | 'required' | 'accepted' | 'error'>('loading');
  useEffect(() => {
    if (agreement !== 'loading') return;
    const controller = new AbortController();
    fetch('/api/dashboard/agreement', { cache: 'no-store', signal: controller.signal })
      .then(async response => {
        if (!response.ok) throw Error('Agreement unavailable');
        const data = await response.json();
        if (!controller.signal.aborted) setAgreement(data.accepted ? 'accepted' : 'required');
      }).catch(() => { if (!controller.signal.aborted) setAgreement('error'); });
    return () => controller.abort();
  }, [agreement]);
  if (agreement === 'loading') return <p role="status">Checking your account…</p>;
  if (agreement === 'error') return <button className="button secondary" onClick={() => setAgreement('loading')}>Try again</button>;
  if (agreement === 'required') return <FirstLogin onAccepted={onAccepted} onSignOut={onSignOut} />;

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
