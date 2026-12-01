import { liveBackend } from '../_shared/stripe-test-billing.ts';
import { createDeletionHandler } from './handler.ts';
import type { DeletionEmailConfig } from './email.ts';
import { googleWorkspaceSender } from './google-workspace-mail.ts';

function emailConfig(): DeletionEmailConfig | undefined {
  const appPassword = Deno.env.get('HOCALIST_DELETION_GOOGLE_APP_PASSWORD')?.replace(/\s/g, '');
  const from = Deno.env.get('HOCALIST_DELETION_EMAIL_FROM');
  const workerSecret = Deno.env.get('HOCALIST_DELETION_EMAIL_WORKER_SECRET');
  const linkUrl = Deno.env.get('HOCALIST_DELETION_EMAIL_LINK_URL');
  if (appPassword?.length !== 16 || from !== 'support@hocalist.com' || !workerSecret || workerSecret.length < 32 || !linkUrl ||
      !/^https:\/\/(www\.)?hocalist\.com\/confirm-account-deletion\/?$/.test(linkUrl)) return;
  return {
    linkUrl, workerSecret, appScheme: 'com.hocalist.app',
    send: googleWorkspaceSender(from, appPassword),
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
