'use client';

import { useEffect, useState, type FormEvent, type ReactNode } from 'react';
import AccountAccess from './dashboard/AccountAccess';
import './dashboard/mobile-sign-in.css';

const phone = '(max-width: 767px), (pointer: coarse) and (max-height: 600px)';
const mobilePath = '/dashboard/mobile/';
function selectedRole() {
  const role = new URLSearchParams(location.search).get('role');
  return role === 'seller' || role === 'buyer' ? '?role=' + role : '';
}

export default function MobileDashboard({ children }: { children: ReactNode }) {
  const [state, setState] = useState<'desktop' | 'loading' | 'login' | 'error'>('desktop');
  const [busy, setBusy] = useState(false);
  const [notice, setNotice] = useState('');

  useEffect(() => {
    // Keep the responsive web dashboard available on older browsers that
    // cannot launch the mobile renderer or its companion scripts.
    if (!window.matchMedia(phone).matches || typeof Intl.Segmenter !== 'function') return;
    const controller = new AbortController();
    setState('loading');
    const query = selectedRole();
    fetch(mobilePath + 'session' + query, { cache: 'no-store', signal: controller.signal })
      .then(response => {
        if (response.ok) window.location.replace(mobilePath + 'index.html' + query);
        else setState(response.status === 401 ? 'login' : 'error');
      })
      .catch(() => { if (!controller.signal.aborted) setState('error'); });
    return () => controller.abort();
  }, []);

  async function signIn(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (busy) return;
    const form = new FormData(event.currentTarget);
    setBusy(true);
    setNotice('');
    try {
      const result = await fetch('/api/dashboard/login', {
        method: 'POST', headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ email: form.get('email'), password: form.get('password') }),
      });
      if (result.ok) {
        window.location.replace(mobilePath + 'index.html' + selectedRole());
        return;
      }
      setNotice(result.status === 401 ? 'Check your email and password.' : 'Could not sign in. Try again.');
    } catch { setNotice('Could not sign in. Try again.'); }
    setBusy(false);
  }

  if (state === 'desktop') return children;
  return <main className="dashboard-shell dashboard-welcome mobile-access">
    <section className="dashboard-card dashboard-sign-in">
      {state === 'loading' ? <p role="status">Opening Hocalist…</p> : state === 'error'
        ? <button className="button secondary" onClick={() => window.location.reload()}>Try again</button>
        : <AccountAccess passwordBusy={busy} mobile={{ signIn, notice }} />}
    </section>
  </main>;
}
