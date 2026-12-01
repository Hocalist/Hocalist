import { type Backend, object, uuid } from '../_shared/stripe-test-billing.ts';
export class SmtpRejectedError extends Error {}

export type DeletionEmail = {
  to: string;
  subject: string;
  text: string;
  key: string;
};

export type DeletionEmailConfig = {
  linkUrl: string;
  appScheme: 'com.hocalist.app' | 'com.hocalist.app.jonsdev';
  send: (message: DeletionEmail) => Promise<void>;
  workerSecret?: string;
  authorizeWorker?: (api: Backend, secret: string) => Promise<boolean>;
};

function hex(bytes: Uint8Array) {
  return Array.from(bytes, (value) => value.toString(16).padStart(2, '0')).join('');
}

export async function digest(value: string) {
  return hex(new Uint8Array(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(value))));
}

export function newLinkToken() {
  return hex(crypto.getRandomValues(new Uint8Array(32)));
}

export function confirmationPage(scheme: DeletionEmailConfig['appScheme']) {
  return new Response(`<!doctype html><html lang="en"><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Confirm account deletion | Hocalist</title>
<style>body{font:1.1rem system-ui;color:#14162e;background:#f6f7fc;margin:0;padding:32px 20px}main{max-width:32rem;margin:8vh auto;background:white;border:1px solid #e2e3ee;border-radius:18px;padding:24px}p{line-height:1.5}a{display:inline-block;background:#2214ce;color:white;padding:12px 18px;border-radius:10px;text-decoration:none}</style>
<main><h1>Confirm account deletion</h1><p>Open Hocalist on your phone to sign in again and confirm your request.</p>
<a id="open" hidden>Continue in Hocalist</a><p id="invalid" hidden>This link is incomplete. Request a new email in Hocalist.</p></main>
<script>const token=location.hash.slice(1);if(/^[a-f0-9]{64}$/.test(token)){const open=document.getElementById('open');open.href='${scheme}://confirm-deletion/#'+token;open.hidden=false;}else{document.getElementById('invalid').hidden=false;}</script>`, {
    headers: {
      'Content-Type': 'text/html; charset=utf-8',
      'Cache-Control': 'no-store',
      'Referrer-Policy': 'no-referrer',
      'Content-Security-Policy': "default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; base-uri 'none'; frame-ancestors 'none'",
    },
  });
}

export async function deliverReceipts(api: Backend, send: DeletionEmailConfig['send']) {
  const batch = await api.rpc('deletion_email_claim');
  if (!Array.isArray(batch)) throw new Error('deletion_email_queue_unavailable');
  let sent = 0;
  for (const raw of batch) {
    const receipt = object(raw);
    const id = uuid(receipt.request_id);
    if (typeof receipt.email !== 'string' || !['requested', 'completed'].includes(String(receipt.kind))) continue;
    const completed = receipt.kind === 'completed';
    try {
      await send({
        to: receipt.email,
        subject: completed ? 'Hocalist account deletion completed' : 'Hocalist account deletion requested',
        text: completed
          ? 'We finished deleting your Hocalist marketplace profile. Your marketplace access is closed. We may keep records required for payments, payouts, security, or legal obligations. Keep this email for your records.'
          : 'We received your request to delete your Hocalist marketplace account. You can check its status in Hocalist. Pending payouts or other account holds can delay completion. We will email you when deletion is complete. If you did not request this, contact Hocalist Data Support.',
        key: `hocalist-deletion-${receipt.kind}-${id}`,
      });
      await api.rpc('deletion_email_sent', {p_request: id, p_kind: receipt.kind});
      sent++;
    } catch (error) {
      if (error instanceof SmtpRejectedError) {
        await api.rpc('deletion_email_retry', {p_request: id, p_kind: receipt.kind});
      } else {
        console.warn('Deletion receipt delivery needs review');
      }
    }
  }
  return sent;
}
