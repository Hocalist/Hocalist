import { uuidHint } from './website-rules';

export type BillingMode = 'test' | 'live';
type Fields = Record<string, unknown>;

// Desktop clients display hundredths of HC. Older wallets already used that unit.
export function desktopBalanceMinor(wallet: Fields | null): number | null {
  const balance = wallet?.available_minor;
  const scale = wallet?.hc_scale ?? 100;
  if (typeof balance !== 'number' || !Number.isSafeInteger(balance) || balance < 0 ||
      (scale !== 100 && scale !== 1000000)) return null;
  return balance / (scale / 100);
}

export function desktopBillingMode(env: NodeJS.ProcessEnv = process.env): BillingMode | null {
  if (env.HOCALIST_DESKTOP_BILLING_MODE === 'test' && env.VERCEL_ENV !== 'production') return 'test';
  if (env.HOCALIST_DESKTOP_BILLING_MODE === 'live' && env.VERCEL_ENV === 'production' &&
      env.HOCALIST_WEBSITE_ORIGIN === 'https://www.hocalist.com') return 'live';
  return null;
}

export const desktopBillingFunction = (mode: BillingMode) =>
  mode === 'live' ? 'hocalist-stripe-native-billing' : 'hocalist-stripe-native-billing-test';

export function billingObject(value: unknown): Fields | null {
  return value && typeof value === 'object' && !Array.isArray(value) ? value as Fields : null;
}

export function desktopBillingRequest(input: unknown, mode: BillingMode): Fields | null {
  const body = billingObject(input);
  if (!body) return null;
  const { action, request_key, plan, choice, amount_minor, intent_id, checkout_id } = body;
  const planSelected = plan === 'pro' || plan === 'elite';
  const key = uuidHint(request_key);
  const validFields = (...keys: string[]) => Object.keys(body).length === keys.length + 1 &&
    keys.every(value => Object.hasOwn(body, value));
  const intent = (prefix: 'pi' | 'seti') => typeof intent_id === 'string' &&
    new RegExp(`^${prefix}_[a-zA-Z0-9]+$`).test(intent_id);
  switch (action) {
    case 'status':
      return validFields() ? { action } : null;
    case 'wallet':
      return validFields() ? { action: 'credit_status' } : null;
    case 'start_subscription':
      if (!validFields('request_key', 'plan', 'choice') || !key || !planSelected ||
          (choice !== 'trial' && choice !== 'pay_now')) return null;
      return mode === 'live' ? { action, request_key: key, plan, choice } :
        { action: 'setup_card', purpose: choice, request_key: key, plan };
    case 'finish_subscription':
      if (!validFields('intent_id') || !intent('seti')) return null;
      return { action: mode === 'live' ? action : 'finish_setup', intent_id };
    case 'complete_payment':
      if (mode === 'test') return validFields() ? { action } : null;
      return validFields('checkout_id') && uuidHint(checkout_id) ? { action, checkout_id } : null;
    case 'discard_subscription_setup':
      return mode === 'live' && validFields('checkout_id') && uuidHint(checkout_id) ? { action, checkout_id } : null;
    case 'cancel_subscription':
      return validFields('request_key') && key
        ? { action: mode === 'live' ? action : 'cancel', request_key: key } : null;
    case 'credit_begin':
      return validFields('request_key', 'amount_minor') && key && typeof amount_minor === 'number' &&
        Number.isSafeInteger(amount_minor) && amount_minor > 0 ? { action, request_key: key, amount_minor } : null;
    case 'credit_status':
      return validFields('intent_id') && intent('pi') ? { action, intent_id } : null;
    default:
      return null;
  }
}

export function desktopBillingReply(value: unknown, mode: BillingMode): Fields | null {
  const data = billingObject(value);
  if (!data || data.test_mode !== (mode === 'test')) return null;
  if (data.kind != null) {
    if (data.kind !== 'setup' && data.kind !== 'payment') return null;
    const id = data.intent_id;
    const prefix = data.kind === 'setup' ? 'seti' : 'pi';
    if (typeof id !== 'string' || !new RegExp(`^${prefix}_[a-zA-Z0-9]+$`).test(id) ||
        typeof data.client_secret !== 'string' || !data.client_secret.startsWith(`${id}_secret_`) ||
        typeof data.publishable_key !== 'string' ||
        !new RegExp(`^pk_${mode}_[a-zA-Z0-9]+$`).test(data.publishable_key)) return null;
  }
  return data;
}
