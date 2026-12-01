import { liveBackend } from '../_shared/stripe-test-billing.ts';
import { createDeletionHandler } from './handler.ts';
import type { DeletionEmailConfig } from './email.ts';
import { googleWorkspaceSender } from './google-workspace-mail.ts';

function emailConfig(): DeletionEmailConfig | undefined {
  const appPassword = Deno.env.get('HOCALIST_DELETION_GOOGLE_APP_PASSWORD')?.replace(/\s/g, '');
  if (appPassword?.length !== 16) return;
  return {
    linkUrl: 'https://www.hocalist.com/confirm-account-deletion',
    appScheme: 'com.hocalist.app',
    send: googleWorkspaceSender('support@hocalist.com', appPassword),
    authorizeWorker: async (api, secret) =>
      await api.rpc('deletion_email_authorize_worker', {p_secret: secret}) === true,
  };
}

const email = emailConfig();

Deno.serve(createDeletionHandler({
  enabled: Deno.env.get('HOCALIST_VERIFIED_DELETION_ENABLED') !== 'false' && email !== undefined,
  email,
  prices: {
    pro: Deno.env.get('HOCALIST_STRIPE_LIVE_PRO_MONTHLY_PRICE') ?? '',
    elite: Deno.env.get('HOCALIST_STRIPE_LIVE_ELITE_MONTHLY_PRICE') ?? '',
  },
}, liveBackend));
