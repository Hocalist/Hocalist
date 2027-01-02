export const providers = [
  { name: 'Stripe', prefix: 'https://buy.stripe.com/', home: 'https://dashboard.stripe.com/payment-links',
    pattern: /^https:\/\/buy\.stripe\.com\/[A-Za-z0-9]{12,80}$/ },
  { name: 'Square', prefix: 'https://square.link/u/', home: 'https://squareup.com/dashboard/payment-links',
    pattern: /^https:\/\/(?:square\.link\/u\/|checkout\.square\.site\/)[A-Za-z0-9_-]{6,100}$/ },
  { name: 'PayPal', prefix: 'https://www.paypal.com/ncp/payment/', home: 'https://www.paypal.com/businessmanage/overview',
    pattern: /^https:\/\/www\.paypal\.com\/ncp\/payment\/[A-Za-z0-9]{8,64}(?:\?locale\.x=[a-z]{2}_[A-Z]{2}(?:&country\.x=[A-Z]{2})?)?$/ },
];

export function provider(url: unknown) {
  return typeof url === 'string' && url.trim() === url ? providers.find(row => row.pattern.test(url)) : undefined;
}

export function fixedAmount(value: string) {
  const match = /^\$?(\d{1,7})(?:\.(\d{1,2}))?$/.exec(value.trim());
  if (!match) return null;
  return Number(match[1]) * 100 + Number((match[2] ?? '').padEnd(2, '0')) || null;
}

export type PaymentLink = { id: string; label: string; url: string; amount: number | null };
export type Checkout = { provider: string; domain: string; amount: number; flexible: boolean; token: string; seller: string };
export type Invoice = {
  status: string; terms: string; amount: number; currency: string; meeting: string | null; schedule: string | null;
  can_request: boolean; can_send: boolean; invoice_requested: boolean; label: string; early: boolean;
  provider: string; domain: string; link_fingerprint: string; checkout_opened: boolean; flexible: boolean;
  meetup_date: string; timezone: string; confirmed_by: string | null;
};
export const usd = (minor: number) => (minor / 100).toLocaleString('en-US', { style: 'currency', currency: 'USD' });
