import { record } from './marketplace-dashboard';
import { functionsBase, type SiteConfig } from './website-session';
import { uuidHint } from './website-rules';

type WithdrawalMode = 'test' | 'live';
const productionBackend = 'https://icqwbzswokoulatomgql.supabase.co';

// Preview deployments must never enqueue withdrawals on the hosted marketplace.
export function desktopWithdrawalMode(config: SiteConfig): WithdrawalMode | null {
  const mode = process.env.HOCALIST_DESKTOP_WITHDRAWALS;
  if (mode === 'live') {
    return process.env.VERCEL_ENV === 'production' &&
      process.env.HOCALIST_WEBSITE_ORIGIN === 'https://www.hocalist.com' &&
      config.url === productionBackend && functionsBase(config) === productionBackend + '/functions/v1'
      ? 'live' : null;
  }
  if (mode !== 'test' || process.env.VERCEL_ENV === 'production') return null;
  try {
    return [config.url, functionsBase(config)].every(value => {
      const url = new URL(value);
      return url.protocol === 'http:' && url.hostname === '127.0.0.1' && !url.username && !url.password;
    }) ? 'test' : null;
  } catch {
    return null;
  }
}

export function minorUnits(value: unknown): value is number {
  return typeof value === 'number' && Number.isSafeInteger(value) && value >= 0;
}

export function withdrawalStatus(value: unknown) {
  const status = record(value);
  if (!status || !minorUnits(status.minimum_minor) || !minorUnits(status.fee_minor) ||
      !minorUnits(status.available_minor) || !minorUnits(status.processing_minor) ||
      typeof status.email_verified !== 'boolean' || typeof status.phone_verified !== 'boolean' ||
      !Array.isArray(status.requests)) return null;
  const requests = status.requests.map(value => {
    const row = record(value);
    const id = uuidHint(row?.id);
    if (!row || !id || !minorUnits(row.amount_minor) || !minorUnits(row.fee_minor) || !minorUnits(row.net_minor) ||
        (row.status !== 'processing' && row.status !== 'paid' && row.status !== 'failed') ||
        typeof row.created_at !== 'string' || Number.isNaN(Date.parse(row.created_at))) return null;
    const state: 'processing' | 'paid' | 'failed' = row.status;
    return { id, amount: row.amount_minor, fee: row.fee_minor, net: row.net_minor, status: state,
      date: row.created_at };
  });
  if (requests.some(row => !row)) return null;
  return { minimum: status.minimum_minor, fee: status.fee_minor, available: status.available_minor,
    processing: status.processing_minor, emailVerified: status.email_verified,
    phoneVerified: status.phone_verified, requests: requests.flatMap(row => row ? [row] : []) };
}

export async function payoutRecipient(config: SiteConfig, token: string, action: 'status' | 'manage', mode: WithdrawalMode) {
  try {
    const response = await fetch(functionsBase(config) + '/hocalist-reward-recipient', {
      method: 'POST', cache: 'no-store', redirect: 'error', signal: AbortSignal.timeout(10000),
      headers: { apikey: config.anonKey, Authorization: 'Bearer ' + token, 'Content-Type': 'application/json' },
      body: JSON.stringify(mode === 'live' ? { action, required_environment: 'live' } : { action }),
    });
    if (!response.ok) return { ok: false as const, status: response.status === 401 ? 401 : 503 };
    const data = record(await response.json());
    if (mode === 'live' && data?.environment !== 'live') return { ok: false as const, status: 503 };
    if (action === 'status' && typeof data?.saved === 'boolean' && typeof data.ready === 'boolean') {
      return { ok: true as const, ready: data.saved && data.ready, saved: data.saved };
    }
    if (action === 'manage' && typeof data?.url === 'string') {
      const url = new URL(data.url);
      if (url.protocol === 'https:' && url.hostname.endsWith('.stripe.com') && !url.port &&
          !url.username && !url.password) return { ok: true as const, url: url.href };
    }
  } catch {
    // Leave payout controls disabled until the recipient service responds.
  }
  return { ok: false as const, status: 503 };
}
