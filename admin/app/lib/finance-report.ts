export const financeFields = {
  subscriptions: 'Paid subscriptions',
  targeting: 'Earned targeting fees',
  confirmation: 'Additional PIN-confirmation fees',
  stripeFees: 'Stripe fees',
  refunds: 'Refunds and disputes',
  rewardsEarned: 'Buyer rewards earned',
  overhead: 'Operating expenses',
} as const;

export type FinanceField = keyof typeof financeFields;
export const financeKeys = Object.keys(financeFields) as FinanceField[];
export type Totals = Record<FinanceField, number | null>;
export type MonthlyEntry = Totals & { testStripeFees?: number | null; testPaymentCount?: number };
type TestActivity = {
  count: number;
  unresolved: number;
  subscriptions: number;
  pro: number;
  elite: number;
  deposits: number;
  stripeFees: number | null;
};
export type Impact = {
  buyersWithOffers: number;
  confirmedPurchases: number;
  buyersRewarded: number;
  sellersReachingBuyers: number;
  sellersClosingDeals: number;
  creditsReturned: number;
  belowMinimum: number;
  readyToWithdraw: number;
};
export type Month = {
  month: string;
  noCustomerSubscriptions?: boolean;
  testActivity?: TestActivity | null;
  otherCohorts?: Partial<Record<'test' | 'unclassified', {
    targeting: number; refunds: number; rewards_earned: number; rewards_pending: number;
    rewards_refunded: number; rewards_under_review: number;
  }>>;
  automaticLedger?: boolean;
  rewardsPending?: number;
  rewardsRefunded?: number;
  rewardsUnderReview?: number;
  deposits: number;
  excludedPilotDeposits?: number;
  subscriptionReconciled?: boolean;
  stripeRefunds?: number | null;
  stripeCreditRefunds?: number | null;
  paidNet: number;
  paidBuyers: number;
  payoutCount: number;
  payoutDeductions: number;
  revision: number;
  totals: Totals | null;
  note: string | null;
  activity?: Record<'real' | 'test' | 'unclassified', Record<'requests' | 'offers' | 'confirmations', number>>;
  impact?: Impact;
  planContributions?: Record<'Free' | 'Pro' | 'Elite', number>;
};
export type FinanceReport = { months: Month[]; processingGross: number; capturedAt?: string; sandboxPaidPayouts?: number; privateTest?: boolean };
export type FinanceReview = { report: FinanceReport; capturedAt: string; sandboxPaidPayouts: number };

const formatWhole = new Intl.NumberFormat('en-US');
// The ledger stores up to four decimal places of a cent. Keep sums in integer units.
const units = (cents: number) => Math.round(cents * 10000);
export const difference = (a: number, b: number) => (units(a) - units(b)) / 10000;
const formatMonth = new Intl.DateTimeFormat('en-US', { month: 'short', year: 'numeric', timeZone: 'UTC' });
export function money(cents: number | null) {
  if (cents === null) return '—';
  const amount = Math.abs(units(cents));
  const dollars = formatWhole.format(Math.floor(amount / 1000000));
  const fraction = String(amount % 1000000).padStart(6, '0').replace(/0+$/, '').padEnd(2, '0');
  return (cents < 0 ? '-$' : '$') + dollars + '.' + fraction;
}
export const monthLabel = (month: string) => formatMonth.format(new Date(month + '-01T00:00:00Z'));

function sumComplete(values: Array<number | null | undefined>) {
  return values.every((value): value is number => typeof value === 'number')
    ? values.reduce((sum, value) => sum + units(value), 0) / 10000
    : null;
}

export function profitFor(month: Month) {
  const { totals, payoutDeductions } = month;
  const revenue = sumComplete([totals?.subscriptions, totals?.targeting, totals?.confirmation, payoutDeductions]);
  const directCosts = sumComplete([totals?.stripeFees, totals?.refunds, totals?.rewardsEarned,
    month.stripeRefunds === undefined ? 0 : month.stripeRefunds]);
  const contribution = revenue === null || directCosts === null ? null : difference(revenue, directCosts);
  const profit = contribution === null || totals?.overhead == null ? null : difference(contribution, totals.overhead);
  return { revenue, directCosts, contribution, profit };
}

export function parseMoneyInput(input: string) {
  if (input.trim() === '') return null;
  if (!/^\d{1,8}(\.\d{1,2})?$/.test(input.trim())) return undefined;
  const [whole, decimal = ''] = input.trim().split('.');
  return Number(whole) * 100 + Number(decimal.padEnd(2, '0'));
}

function record(value: unknown): value is Record<string, unknown> {
  return typeof value === 'object' && value !== null && !Array.isArray(value);
}

function count(value: unknown): value is number {
  return typeof value === 'number' && Number.isSafeInteger(value) && value >= 0;
}

function validActivity(value: unknown) {
  return record(value) && ['real', 'test', 'unclassified'].every(key => {
    const cohort = value[key];
    return record(cohort) && [cohort.requests, cohort.offers, cohort.confirmations].every(count);
  });
}

function ledgerAmount(value: unknown) {
  return typeof value === 'number' && value >= 0 && Number.isSafeInteger(units(value)) && units(value) / 10000 === value;
}

function isMonth(value: unknown): value is Month {
  return record(value) && typeof value.month === 'string' && /^\d{4}-(0[1-9]|1[0-2])$/.test(value.month) &&
    (value.noCustomerSubscriptions === undefined || typeof value.noCustomerSubscriptions === 'boolean') &&
    (value.testActivity == null || (record(value.testActivity) &&
      [value.testActivity.count, value.testActivity.unresolved, value.testActivity.subscriptions,
        value.testActivity.pro, value.testActivity.elite, value.testActivity.deposits].every(count) &&
      (value.testActivity.stripeFees === null || count(value.testActivity.stripeFees)))) &&
    (value.otherCohorts === undefined || (record(value.otherCohorts) &&
      Object.entries(value.otherCohorts).every(([key, item]) =>
        ['test', 'unclassified'].includes(key) && record(item) &&
        [item.targeting, item.refunds, item.rewards_earned, item.rewards_pending,
          item.rewards_refunded, item.rewards_under_review].every(ledgerAmount)))) &&
    (value.automaticLedger === undefined || typeof value.automaticLedger === 'boolean') &&
    (value.rewardsUnderReview === undefined || ledgerAmount(value.rewardsUnderReview)) &&
    (!value.automaticLedger || (ledgerAmount(value.rewardsPending) && ledgerAmount(value.rewardsRefunded) && record(value.totals))) &&
    [value.deposits, value.paidNet, value.paidBuyers, value.payoutCount, value.payoutDeductions, value.revision].every(count) &&
    (value.excludedPilotDeposits === undefined || count(value.excludedPilotDeposits)) &&
    (value.subscriptionReconciled === undefined || typeof value.subscriptionReconciled === 'boolean') &&
    [value.stripeRefunds, value.stripeCreditRefunds].every(amount => amount == null || count(amount)) &&
    (value.activity === undefined || validActivity(value.activity)) &&
    (value.note === null || typeof value.note === 'string') &&
    (value.totals === null || (record(value.totals) &&
      financeKeys.every(key => (value.totals as Record<string, unknown>)[key] === null ||
        (key === 'stripeFees' && Number.isSafeInteger((value.totals as Record<string, unknown>)[key])) ||
        (value.automaticLedger && ['targeting', 'refunds', 'rewardsEarned'].includes(key)
          ? ledgerAmount((value.totals as Record<string, unknown>)[key])
          : count((value.totals as Record<string, unknown>)[key])))));
}

export function parseFinanceReport(value: unknown): FinanceReport | null {
  if (!record(value) || !Array.isArray(value.months) || value.months.length !== 6 ||
      !value.months.every(isMonth) || !count(value.processingGross) ||
      !value.months.every((month, i, rows) => i === 0 || rows[i - 1].month < month.month)) return null;
  const capturedAt = value.capturedAt;
  if (capturedAt !== undefined && (typeof capturedAt !== 'string' || !Number.isFinite(Date.parse(capturedAt)))) return null;
  const sandboxPaidPayouts = value.sandboxPaidPayouts;
  if (sandboxPaidPayouts !== undefined && !count(sandboxPaidPayouts)) return null;
  return { months: value.months, processingGross: value.processingGross,
    ...(value.privateTest === true ? { privateTest: true } : {}),
    ...(typeof capturedAt === 'string' ? { capturedAt } : {}),
    ...(typeof sandboxPaidPayouts === 'number' ? { sandboxPaidPayouts } : {}) };
}
