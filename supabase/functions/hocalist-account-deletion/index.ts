import { liveBackend } from '../_shared/stripe-test-billing.ts';
import { createDeletionHandler } from './handler.ts';
import type { DeletionEmailConfig } from './email.ts';

function emailConfig(): DeletionEmailConfig | undefined {
  const key = Deno.env.get('HOCALIST_DELETION_RESEND_KEY');
  const from = Deno.env.get('HOCALIST_DELETION_EMAIL_FROM');
  const workerSecret = Deno.env.get('HOCALIST_DELETION_EMAIL_WORKER_SECRET');
  const linkUrl = Deno.env.get('HOCALIST_DELETION_EMAIL_LINK_URL');
  if (!key || !from || !workerSecret || workerSecret.length < 32 || !linkUrl ||
      !/^https:\/\/(www\.)?hocalist\.com\/confirm-account-deletion\/?$/.test(linkUrl)) return;
  return {
    linkUrl, workerSecret, appScheme: 'com.hocalist.app',
    send: async (message) => {
      const response = await fetch('https://api.resend.com/emails', {
        method: 'POST',
        headers: {Authorization: `Bearer ${key}`, 'Content-Type': 'application/json', 'Idempotency-Key': message.key},
        body: JSON.stringify({from, to: [message.to], subject: message.subject, text: message.text}),
        signal: AbortSignal.timeout(10000),
      });
      if (!response.ok) throw new Error('deletion_email_delivery_failed');
    },
  };
}

const email = emailConfig();

Deno.serve(createDeletionHandler({
  enabled: Deno.env.get('HOCALIST_VERIFIED_DELETION_ENABLED') === 'true' && email !== undefined,
  email,
  prices: {
    pro: Deno.env.get('HOCALIST_STRIPE_LIVE_PRO_MONTHLY_PRICE') ?? '',
    elite: Deno.env.get('HOCALIST_STRIPE_LIVE_ELITE_MONTHLY_PRICE') ?? '',
  },
}, liveBackend));
