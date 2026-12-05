'use client';

import { useState, type FormEvent } from 'react';

export default function ResetPassword() {
  const [notice, setNotice] = useState('');
  const [busy, setBusy] = useState(false);

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (busy) return;
    const form = new FormData(event.currentTarget);
    const password = form.get('password');
    if (password !== form.get('repeat')) { setNotice('The passwords must match.'); return; }
    setBusy(true);
    setNotice('');
    try {
      const response = await fetch('/api/dashboard/auth/reset', {
        method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ password }),
      });
      if (response.ok) window.location.replace('/dashboard?auth=reset_complete');
      else setNotice(response.status === 401 ? 'This reset link expired. Return to sign in and request another link.' :
        response.status === 422 ? 'Choose a stronger password that you haven’t used before.' : 'Could not update your password. Try again.');
    } catch { setNotice('Could not update your password. Try again.'); }
    finally { setBusy(false); }
  }
  return <form onSubmit={submit}>
    <label>New password<input name="password" type="password" autoComplete="new-password" required minLength={8} maxLength={200} /></label>
    <label>Confirm password<input name="repeat" type="password" autoComplete="new-password" required minLength={8} maxLength={200} /></label>
    <button type="submit" className="button primary" disabled={busy}>{busy ? 'Saving…' : 'Update password'}</button>
    {notice && <p role="alert">{notice}</p>}
  </form>;
}
