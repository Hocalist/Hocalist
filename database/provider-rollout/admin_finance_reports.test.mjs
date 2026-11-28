import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFile, writeFile } from 'node:fs/promises';
import { createDisposableDb, SYNTHETIC } from '../tests/fixture.mjs';
import { createFinanceReconciler } from '../../supabase/functions/hocalist-stripe-finance-reconcile/handler.ts';
import { createChargeCosts } from '../../supabase/functions/hocalist-stripe-finance-reconcile/charge-costs.ts';

async function setupReporting(db) {
    await db.exec(`
      GRANT USAGE ON SCHEMA hocalist TO authenticated;
      CREATE OR REPLACE FUNCTION auth.jwt() RETURNS jsonb LANGUAGE sql STABLE AS
        $$ SELECT jsonb_build_object('aal', current_setting('test.aal', true)) $$;
      CREATE FUNCTION hocalist.marketplace_assert_admin(p_user uuid) RETURNS void
        LANGUAGE plpgsql AS $$ BEGIN
          IF p_user IS DISTINCT FROM '${SYNTHETIC.a}'::uuid THEN
            RAISE EXCEPTION 'admin_required' USING ERRCODE='42501';
          END IF;
        END $$;
      ALTER TABLE auth.users ADD COLUMN raw_app_meta_data jsonb;
      INSERT INTO auth.users VALUES
        ('${SYNTHETIC.a}', '{}', '{"hocalist_reporting_cohort":"real"}'),
        ('${SYNTHETIC.b}', '{}', '{"hocalist_reporting_cohort":"real"}'),
        ('${SYNTHETIC.outsider}', '{"hocalist_reporting_cohort":"real"}', '{}'),
        ('${SYNTHETIC.ma}', '{"hocalist_reporting_cohort":"real"}', '{}');
      CREATE TABLE hocalist.credit_batches(id integer PRIMARY KEY, user_id uuid, live_billing boolean);
      CREATE TABLE hocalist.stripe_live_credit_payments(wallet_batch_id integer, amount_minor bigint, verified_at timestamptz);
      CREATE TABLE hocalist.stripe_live_billing_pilot(user_id uuid PRIMARY KEY);
      CREATE TABLE hocalist.sandbox_reward_credits(buyer_id uuid);
      CREATE TABLE hocalist.requests(created_at timestamptz, buyer_user_id uuid);
      CREATE TABLE hocalist.offers(created_at timestamptz, buyer_user_id uuid, seller_user_id uuid);
      CREATE TABLE hocalist.sale_confirmations(confirmed_at timestamptz, buyer_user_id uuid, seller_user_id uuid);
      CREATE TABLE hocalist.stripe_live_billing_receipts(stripe_account_id text, stripe_object_id text, stripe_created bigint, handling_state text, event_type text, user_id uuid);
      CREATE TABLE hocalist.withdrawal_requests(id integer PRIMARY KEY, user_id uuid, amount_minor bigint, net_minor bigint, fee_minor bigint, status text, provider text);
      CREATE TABLE hocalist.withdrawal_events(withdrawal_id integer, event text, created_at timestamptz);
      INSERT INTO hocalist.stripe_live_billing_pilot VALUES ('${SYNTHETIC.outsider}');
      INSERT INTO hocalist.credit_batches VALUES (1, '${SYNTHETIC.b}', true), (2, '${SYNTHETIC.b}', false), (3, '${SYNTHETIC.outsider}', true);
      INSERT INTO hocalist.stripe_live_credit_payments VALUES (1, 2000, now()), (2, 9999, now()), (3, 2500, now());
      INSERT INTO hocalist.requests VALUES (now(), '${SYNTHETIC.b}'), (now(), '${SYNTHETIC.outsider}'), (now(), '${SYNTHETIC.ma}');
      INSERT INTO hocalist.offers VALUES (now(), '${SYNTHETIC.b}', '${SYNTHETIC.a}'), (now(), '${SYNTHETIC.b}', '${SYNTHETIC.outsider}'), (now(), '${SYNTHETIC.b}', '${SYNTHETIC.ma}');
      INSERT INTO hocalist.sale_confirmations VALUES (now(), '${SYNTHETIC.b}', '${SYNTHETIC.outsider}');
      INSERT INTO hocalist.stripe_live_billing_receipts VALUES
        ('acct_example','in_verified',floor(extract(epoch FROM now())),'verified','invoice.paid','${SYNTHETIC.b}'),
        ('acct_example','in_verified',floor(extract(epoch FROM now())),'verified','invoice.paid','${SYNTHETIC.b}'),
        ('acct_example','in_pilot',floor(extract(epoch FROM now())),'verified','invoice.paid','${SYNTHETIC.outsider}');
      INSERT INTO hocalist.withdrawal_requests VALUES
        (1,'${SYNTHETIC.b}',2000,1750,250,'paid','stripe_global_live'),
        (2,'${SYNTHETIC.b}',2500,2250,250,'paid','stripe_global_live'),
        (3,'${SYNTHETIC.outsider}',2000,1750,250,'paid','stripe_global_sandbox'),
        (4,'${SYNTHETIC.b}',3000,2750,250,'processing','stripe_global_live');
      INSERT INTO hocalist.withdrawal_events VALUES
        (1,'paid',now()), (1,'paid',now()), (2,'paid',now()), (3,'paid',now()), (4,'requested',now());
    `);
    await db.exec(await readFile(new URL('./admin_finance_reports.sql', import.meta.url), 'utf8'));
}

test('finance reads and monthly inputs are restricted and live payout totals exclude sandbox', async () => {
  const db = await createDisposableDb();
  const totals = { subscriptions: null, targeting: 0, confirmation: 2000,
    stripeFees: 500, refunds: null, rewardsEarned: 1730, overhead: 2300 };
  try {
    await setupReporting(db);
    await db.exec(`
      INSERT INTO hocalist.admin_finance_stripe_invoices
        (account_id, invoice_id, paid_month, customer_revenue_minor)
      VALUES ('acct_example', 'in_verified', date_trunc('month', now() AT TIME ZONE 'America/New_York')::date, 5900),
        ('acct_example', 'in_pilot', date_trunc('month', now() AT TIME ZONE 'America/New_York')::date, 2000);
    `);
    await db.exec('SET ROLE authenticated');
    await db.query("SELECT set_config('request.jwt.claim.sub', $1, false)", [SYNTHETIC.b]);
    await assert.rejects(db.query('SELECT hocalist.admin_finance_overview()'), /admin_required/);
    await db.query("SELECT set_config('request.jwt.claim.sub', $1, false)", [SYNTHETIC.a]);
    await assert.rejects(db.query('SELECT hocalist.admin_finance_overview()'), /admin_mfa_required/);
    await db.exec("SET test.aal = 'aal2'");
    const read = async () => (await db.query('SELECT hocalist.admin_finance_overview() AS data')).rows[0].data;
    const before = await read();
    const month = before.months.at(-1);
    assert.equal(month.deposits, 2000);
    assert.equal(month.excludedPilotDeposits, 2500);
    assert.equal(month.paidBuyers, 1);
    assert.equal(month.payoutCount, 2);
    assert.equal(month.paidNet, 4000);
    assert.equal(before.processingGross, 3000);
    assert.equal(month.totals.subscriptions, 5900);
    assert.equal(month.subscriptionReconciled, true);
    assert.equal(before.sandboxPaidPayouts, 1);
    assert.deepEqual(month.activity, {
      real: { requests: 1, offers: 1, confirmations: 0 },
      test: { requests: 1, offers: 1, confirmations: 1 },
      unclassified: { requests: 1, offers: 1, confirmations: 0 },
    });

    const save = (revision, amounts) => db.query(
      "SELECT hocalist.admin_finance_save_month($1, $2, $3::jsonb, 'Test statement')",
      [month.month + '-01', revision, JSON.stringify(amounts)],
    );
    await assert.rejects(save(0, { ...totals, refunds: -100 }), /invalid_finance_totals/);
    await assert.rejects(save(0, { ...totals, subscriptions: 100 }), /finance_subscriptions_require_stripe/);
    await save(0, totals);
    await assert.rejects(save(0, totals), /finance_month_changed/);
    assert.deepEqual((await read()).months.at(-1).totals, { ...totals, subscriptions: 5900 });
    await assert.rejects(db.query('SELECT * FROM hocalist.admin_finance_month_entries'), /permission denied/);
    await assert.rejects(db.query('SELECT * FROM hocalist.admin_finance_stripe_invoices'), /permission denied/);
    await db.exec(`RESET ROLE;
      INSERT INTO hocalist.stripe_live_billing_receipts VALUES
        ('acct_example','in_new',floor(extract(epoch FROM now())),'verified','invoice.paid','${SYNTHETIC.b}');
      SET ROLE authenticated;
    `);
    const updated = (await read()).months.at(-1);
    assert.equal(updated.subscriptionReconciled, false);
    assert.equal(updated.totals.subscriptions, null);
  } finally {
    await db.close();
  }
});

test('checkout classifies payments and reconciles customer invoices, fees and refunds once', async () => {
  const db = await createDisposableDb();
  const testCheckout = '10000000-0000-0000-0000-000000000004';
  const unclassifiedCheckout = '10000000-0000-0000-0000-000000000005';
  const sandboxCheckout = '10000000-0000-0000-0000-000000000006';
  try {
    await setupReporting(db);
    await db.exec(`
      TRUNCATE hocalist.stripe_live_billing_receipts;
      GRANT USAGE ON SCHEMA hocalist TO service_role;
      ALTER TABLE hocalist.stripe_live_billing_pilot ADD COLUMN stripe_customer_id text;
      UPDATE hocalist.stripe_live_billing_pilot SET stripe_customer_id='cus_pilot';
      UPDATE auth.users SET raw_app_meta_data='{"hocalist_reporting_cohort":"real"}' WHERE id='${SYNTHETIC.outsider}';
      CREATE TABLE hocalist.stripe_live_billing_checkouts (
        id uuid PRIMARY KEY, user_id uuid, membership_id uuid, kind text, stripe_session_id text
      );
      INSERT INTO hocalist.stripe_live_billing_checkouts VALUES
        ('${SYNTHETIC.mb}', '${SYNTHETIC.outsider}', '${SYNTHETIC.outsider}', 'subscription', 'cs_live_pilot');
      ALTER TABLE hocalist.stripe_live_credit_payments ADD COLUMN checkout_id uuid,
        ADD COLUMN charge_id text, ADD COLUMN payment_intent_id text;
    `);
    await db.exec(await readFile(new URL('./admin_finance_subscription_reconciliation.sql', import.meta.url), 'utf8'));
    await db.exec(await readFile(new URL('./admin_finance_stripe_costs.sql', import.meta.url), 'utf8'));
    await db.exec(await readFile(new URL('./admin_reporting_cohorts.sql', import.meta.url), 'utf8'));
    await db.exec(await readFile(new URL('./admin_finance_checkout_classification.sql', import.meta.url), 'utf8'));
    await db.exec(`
      INSERT INTO hocalist.stripe_live_billing_pilot(user_id,stripe_customer_id) VALUES
        ('${SYNTHETIC.b}', 'cus_customer'), ('${SYNTHETIC.pending}', 'cus_test'),
        ('${SYNTHETIC.ma}', 'cus_unclassified'), ('${SYNTHETIC.a}', 'cus_sandbox');
      INSERT INTO auth.users VALUES ('${SYNTHETIC.pending}', '{}', '{"hocalist_reporting_cohort":"test"}');
      INSERT INTO hocalist.sandbox_reward_credits VALUES ('${SYNTHETIC.a}');
      INSERT INTO hocalist.stripe_live_billing_checkouts(id,user_id,membership_id,kind,stripe_session_id,finance_cohort) VALUES
        ('${SYNTHETIC.ma}', '${SYNTHETIC.b}', '${SYNTHETIC.b}', 'subscription', 'cs_live_customer', 'pilot'),
        ('${testCheckout}', '${SYNTHETIC.pending}', '${SYNTHETIC.pending}', 'subscription', 'cs_live_test', 'customer'),
        ('${unclassifiedCheckout}', '${SYNTHETIC.ma}', '${SYNTHETIC.ma}', 'subscription', 'cs_unknown', 'customer'),
        ('${sandboxCheckout}', '${SYNTHETIC.a}', '${SYNTHETIC.a}', 'subscription', 'cs_sandbox', 'customer');
    `);
    assert.deepEqual((await db.query(
      'SELECT finance_cohort FROM hocalist.stripe_live_billing_checkouts ORDER BY id',
    )).rows.map(row => row.finance_cohort), ['customer', 'pilot', 'pilot', 'pilot', 'pilot']);
    const paidAt = Math.floor(Date.now() / 1000) - 3;
    const rows = {};
    function fixture(suffix, amount, { live = true, evidence = true, seller = SYNTHETIC.b,
      checkout = SYNTHETIC.ma, customer = 'cus_customer' } = {}) {
      const invoice = 'in_' + suffix;
      const sub = 'sub_' + suffix;
      rows['invoices/' + invoice] = {
        id: invoice, livemode: live, parent: { subscription_details: { subscription: sub } },
        billing_reason: 'subscription_cycle', customer, status: 'paid',
        status_transitions: { paid_at: paidAt }, amount_paid: amount,
        amount_overpaid: 0, total_excluding_tax: amount, currency: 'usd',
      };
      rows['subscriptions/' + sub] = {
        id: sub, livemode: live, customer, metadata: {
          app: 'hocalist', billing_mode: 'live', checkout_id: checkout, membership_id: seller,
        },
      };
      rows[invoice] = { has_more: false, data: evidence ? [{
        id: 'inpay_' + suffix, livemode: live, currency: 'usd', status: 'paid', invoice, amount_paid: amount,
        payment: { type: 'payment_intent', payment_intent: {
          id: 'pi_' + suffix, livemode: live, currency: 'usd', status: 'succeeded',
          customer, amount_received: amount,
        } },
      }] : [] };
      return {
        id: 'evt_' + suffix, type: 'invoice.paid', livemode: live, account: 'acct_example',
        data: { object: { id: invoice, livemode: live } },
      };
    }
    const dependencies = {
      account: 'acct_example',
      verify: request => {
        if (request.headers.get('stripe-signature') !== 'fixture-verified') throw Error('invalid');
        return request.json();
      },
      stripe: async path => {
        const [route, query] = path.split('?');
        const key = route === 'invoice_payments' ? new URLSearchParams(query).get('invoice')
          : route === 'refunds' ? 'refunds/' + new URLSearchParams(query).get('charge') : route;
        assert.ok(rows[key]);
        return rows[key];
      },
      record: async args => {
        const { p_account, p_invoice, p_checkout, p_membership, p_customer, p_paid_at, p_amount_minor } = args;
        const data = await db.query(
          'SELECT hocalist.admin_finance_reconcile_subscription($1,$2,$3,$4,$5,$6,$7) AS state',
          [p_account, p_invoice, p_checkout, p_membership, p_customer, p_paid_at, p_amount_minor],
        );
        return data.rows[0].state;
      },
    };
    let run = createFinanceReconciler(dependencies);
    const send = async (event, verified = true) => {
      const response = await run(new Request('http://localhost/', {
        method: 'POST', headers: { 'stripe-signature': verified ? 'fixture-verified' : 'invalid' },
        body: JSON.stringify(event),
      }));
      return { status: response.status, ...(await response.json()) };
    };
    const read = async () => {
      await db.exec("SET ROLE authenticated; SET test.aal='aal2'");
      await db.query("SELECT set_config('request.jwt.claim.sub', $1, false)", [SYNTHETIC.a]);
      try {
        return (await db.query('SELECT hocalist.admin_finance_overview() AS report')).rows[0].report;
      } finally {
        await db.exec('RESET ROLE');
      }
    };

    const customer = fixture('customer', 5900);
    const sandbox = fixture('sandbox', 2900, { live: false });
    const pilot = fixture('pilot', 9900, { seller: SYNTHETIC.outsider, checkout: SYNTHETIC.mb, customer: 'cus_pilot' });
    const liveTest = fixture('test', 7900, { seller: SYNTHETIC.pending, checkout: testCheckout, customer: 'cus_test' });
    const unclassified = fixture('unknown', 6900, {
      seller: SYNTHETIC.ma, checkout: unclassifiedCheckout, customer: 'cus_unclassified',
    });
    const pending = fixture('pending', 4900, { evidence: false });
    assert.deepEqual(await send(customer, false), { status: 400, state: 'invalid_signature' });
    assert.deepEqual(await send({ ...customer, account: 'acct_other' }), { status: 200, state: 'excluded_account_or_mode' });
    await db.exec('SET ROLE service_role');
    assert.deepEqual(await send(sandbox), { status: 200, state: 'excluded_account_or_mode' });
    assert.deepEqual(await send(pilot), { status: 200, state: 'excluded' });
    assert.deepEqual(await send(liveTest), { status: 200, state: 'excluded' });
    assert.deepEqual(await send(unclassified), { status: 200, state: 'excluded' });
    for (const event of [customer, customer, { ...customer, id: 'evt_customerRetry' }]) {
      assert.deepEqual(await send(event), { status: 200, state: 'reconciled' });
    }
    await db.exec('RESET ROLE');
    const result = await read();
    const month = result.months.at(-1);
    assert.equal(month.totals.subscriptions, 5900);
    assert.equal(month.subscriptionReconciled, true);
    const ledger = await db.query('SELECT invoice_id, customer_revenue_minor::int AS amount FROM hocalist.admin_finance_stripe_invoices');
    assert.deepEqual(ledger.rows, [{ invoice_id: 'in_customer', amount: 5900 }]);
    const receipt = await db.query('SELECT invoice_id FROM hocalist.admin_finance_subscription_receipts');
    assert.deepEqual(receipt.rows, [{ invoice_id: 'in_customer' }]);

    assert.deepEqual(await send(pending), { status: 503, state: 'payment_requires_review' });
    assert.equal((await read()).months.at(-1).totals.subscriptions, null);
    assert.deepEqual((await db.query('SELECT invoice_id FROM hocalist.admin_finance_stripe_invoices')).rows,
      [{ invoice_id: 'in_customer' }]);
    if (process.env.HOCALIST_FINANCE_STRIPE_PREVIEW === '1') {
      await writeFile(new URL('../../admin/.finance-stripe-preview.local.json', import.meta.url),
        JSON.stringify({ capturedAt: result.capturedAt, amount: month.totals.subscriptions,
          invoiceCount: ledger.rows.length, deliveries: 3, sandbox: 'excluded', pilot: 'excluded' }), 'utf8');
    }

    await db.exec(`
      DELETE FROM hocalist.admin_finance_subscription_receipts WHERE invoice_id='in_pending';
      INSERT INTO hocalist.stripe_live_billing_checkouts (id,user_id,membership_id,kind,stripe_session_id)
      VALUES ('${SYNTHETIC.pending}','${SYNTHETIC.b}','${SYNTHETIC.b}','credit_deposit','cs_live_credit');
      UPDATE hocalist.stripe_live_credit_payments SET checkout_id='${SYNTHETIC.pending}',
        charge_id='ch_credit', payment_intent_id='pi_credit' WHERE wallet_batch_id=1;
    `);
    assert.equal((await read()).months.at(-1).totals.stripeFees, null);
    rows.in_customer.data[0].payment.payment_intent.latest_charge = 'ch_customer';
    function chargeFixture(suffix, amount, fee, refunds, metadata = {}) {
      const charge = 'ch_' + suffix;
      const makeBalance = (id, source, gross, feeMinor, category) =>
        ({ id, source, amount: gross, fee: feeMinor, net: gross - feeMinor, currency: 'usd',
          reporting_category: category, created: paidAt });
      rows['charges/' + charge] = {
        id: charge, payment_intent: 'pi_' + suffix, status: 'succeeded', livemode: true, paid: true, captured: true,
        currency: 'usd', amount_captured: amount, amount_refunded: refunds.reduce((sum, refund) => sum + refund.amount, 0),
        balance_transaction: makeBalance('txn_' + suffix, charge, amount, fee, 'charge'), metadata,
      };
      rows['refunds/' + charge] = { has_more: false, data: refunds.map(refund => ({
        id: refund.id, charge, currency: 'usd', status: 'succeeded', amount: refund.amount,
        balance_transaction: makeBalance('txn_' + refund.id.replace('_',''), refund.id, -refund.amount, refund.fee ?? 0, 'refund'),
      })) };
      return { id: 'evt_' + suffix + 'Refund', type: 'refund.updated', livemode: true, account: 'acct_example',
        data: { object: { charge } } };
    }
    chargeFixture('customer', 5900, 201, []);
    const creditPayment = chargeFixture('credit', 2000, 88, []);
    const pilotRefund = chargeFixture('pilot', 9900, 317, [{ id: 're_pilot', amount: 9900 }], {
      app: 'hocalist', billing_mode: 'live', checkout_id: SYNTHETIC.mb,
    });
    const pendingCredit = chargeFixture('unsettled', 2000, 88, [], {
      app: 'hocalist', billing_mode: 'live', checkout_id: SYNTHETIC.pending,
    });
    const testRefund = chargeFixture('test', 7900, 235, [{ id: 're_test', amount: 7900 }], {
      app: 'hocalist', billing_mode: 'live', checkout_id: testCheckout,
    });
    await db.exec('SET ROLE service_role');
    const rpc = async (name, params) => {
      if (name === 'admin_finance_link_charge_sources') {
        return db.query('SELECT hocalist.admin_finance_link_charge_sources($1,$2,$3::jsonb)',
          [params.p_account, params.p_invoice, JSON.stringify(params.p_sources)]);
      }
      assert.equal(name, 'admin_finance_charge_costs');
      return (await db.query('SELECT hocalist.admin_finance_charge_costs($1,$2,$3,$4,$5,$6::jsonb) AS result',
        [params.p_account, params.p_charge, params.p_intent, params.p_hint, params.p_observed_at,
          params.p_items ? JSON.stringify(params.p_items) : null])).rows[0].result;
    };
    run = createFinanceReconciler({ ...dependencies, costs: createChargeCosts('acct_example', dependencies.stripe, rpc) });
    assert.deepEqual(await send(pendingCredit), { status: 503, state: 'costs_pending' });
    assert.deepEqual(await send(customer), { status: 200, state: 'reconciled' });
    assert.deepEqual(await send(customer), { status: 200, state: 'reconciled' });
    assert.deepEqual(await send({ ...creditPayment, type: 'charge.succeeded', data: { object: { id: 'ch_credit' } } }),
      { status: 200, state: 'recorded' });
    await db.exec('RESET ROLE');
    const beforeRefund = (await read()).months.at(-1);
    assert.equal(beforeRefund.totals.subscriptions, 5900);
    assert.equal(beforeRefund.totals.stripeFees, 289);
    assert.equal(beforeRefund.stripeRefunds, 0);

    const subRefund = chargeFixture('customer', 5900, 201, [{ id: 're_customer', amount: 1000, fee: -10 }]);
    const creditRefund = chargeFixture('credit', 2000, 88, [{ id: 're_credit', amount: 500 }]);
    await db.exec('SET ROLE service_role');
    assert.deepEqual(await send(creditRefund), { status: 200, state: 'recorded' });
    assert.deepEqual(await send(subRefund), { status: 200, state: 'recorded' });
    assert.deepEqual(await send(subRefund), { status: 200, state: 'recorded' });
    assert.deepEqual(await send(pilotRefund), { status: 200, state: 'excluded' });
    assert.deepEqual(await send(testRefund), { status: 200, state: 'excluded' });
    assert.deepEqual(await send({ ...subRefund, livemode: false }), { status: 200, state: 'excluded_account_or_mode' });
    await db.exec('RESET ROLE');
    const costs = (await read()).months.at(-1);
    assert.equal(costs.totals.stripeFees, 279);
    assert.equal(costs.stripeRefunds, 1000);
    assert.equal(costs.stripeCreditRefunds, 500);
    assert.equal(costs.totals.subscriptions, 5900);
    assert.equal(costs.deposits, 2000);
    assert.equal(costs.excludedPilotDeposits, 2500);
    assert.equal(Number((await db.query('SELECT count(*) FROM hocalist.admin_finance_stripe_charge_costs')).rows[0].count), 2);
    assert.equal(costs.totals.overhead, null);

    await db.exec(`
      CREATE FUNCTION hocalist.live_billing_marketplace_enabled(uuid) RETURNS boolean LANGUAGE sql AS $$ SELECT true $$;
      CREATE FUNCTION hocalist.live_billing_wallet_available(uuid) RETURNS boolean LANGUAGE sql AS $$ SELECT true $$;
      CREATE FUNCTION hocalist.stripe_live_pilot_access(uuid) RETURNS jsonb LANGUAGE sql AS $$ SELECT '{}'::jsonb $$;
      CREATE FUNCTION hocalist.stripe_live_begin_checkout(p_user uuid, uuid, text, text, bigint, uuid)
      RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER AS $$
      DECLARE access jsonb;
      BEGIN
        PERFORM 1 FROM hocalist.stripe_live_billing_pilot WHERE user_id = p_user FOR UPDATE;
        access := hocalist.stripe_live_pilot_access(p_user);
        RETURN access;
      END $$;
      CREATE FUNCTION hocalist.stripe_live_seller_status()
      RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER AS $$
      DECLARE actor uuid := auth.uid();
      BEGIN
        RETURN jsonb_build_object(
          'checkout_available', hocalist.live_billing_marketplace_enabled(actor) AND hocalist.live_billing_wallet_available(actor),
          'credit_options', CASE WHEN hocalist.live_billing_marketplace_enabled(actor) AND hocalist.live_billing_wallet_available(actor)
            THEN '[1]'::jsonb ELSE '[]'::jsonb END);
      END $$;
    `);
    await db.exec(await readFile(new URL('./admin_finance_single_checkout_slot.sql', import.meta.url), 'utf8'));
    await db.exec(`
      UPDATE hocalist.stripe_live_billing_pilot SET checkout_paused=true WHERE user_id='${SYNTHETIC.outsider}';
      INSERT INTO hocalist.admin_finance_first_invoice_approvals(user_id,approved_at)
      VALUES ('${SYNTHETIC.ma}', now() - interval '1 minute');
    `);
    const begin = user => db.query(
      'SELECT hocalist.stripe_live_begin_checkout($1, NULL, NULL, NULL, NULL, NULL)', [user],
    );
    await assert.rejects(begin(SYNTHETIC.outsider), /billing_access_denied/);
    await begin(SYNTHETIC.ma);
    const oneInvoice = { seller: SYNTHETIC.ma, checkout: unclassifiedCheckout, customer: 'cus_unclassified' };
    const trial = fixture('firsttrial', 0, oneInvoice);
    const firstPaid = fixture('firstpaid', 1500, oneInvoice);
    const renewal = fixture('renewal', 1500, oneInvoice);
    rows.in_firstpaid.data[0].payment.payment_intent.latest_charge = 'ch_firstpaid';
    chargeFixture('firstpaid', 1500, 74, []);
    await db.exec('SET ROLE service_role');
    assert.deepEqual(await send(trial), { status: 200, state: 'excluded' });
    assert.deepEqual(await send(firstPaid), { status: 200, state: 'reconciled' });
    assert.deepEqual(await send(firstPaid), { status: 200, state: 'reconciled' });
    assert.deepEqual(await send(renewal), { status: 200, state: 'excluded' });
    await db.exec('RESET ROLE');
    const approvedCosts = (await read()).months.at(-1);
    assert.equal(approvedCosts.totals.subscriptions, 7400);
    assert.equal(approvedCosts.totals.stripeFees, 353);
    assert.deepEqual(approvedCosts.activity, costs.activity);
  } finally {
    await db.close();
  }
});

test('reporting review updates counts, keeps provider-confirmed tests locked and audits decisions', async () => {
  const db = await createDisposableDb();
  try {
    await setupReporting(db);
    await db.exec(`
      CREATE TABLE hocalist.memberships (id uuid PRIMARY KEY, user_id uuid);
      INSERT INTO hocalist.memberships VALUES
        ('${SYNTHETIC.ma}', '${SYNTHETIC.ma}'), ('${SYNTHETIC.mb}', '${SYNTHETIC.outsider}');
      UPDATE auth.users SET raw_app_meta_data='{"provider":"email"}' WHERE id='${SYNTHETIC.ma}';
    `);
    await db.exec(await readFile(new URL('./admin_reporting_cohorts.sql', import.meta.url), 'utf8'));
    await db.exec("SET ROLE authenticated; SET test.aal='aal2'");
    const call = async (...args) => (await db.query(
      'SELECT hocalist.admin_reporting_cohort($1,$2,$3,$4) AS classification',
      [args[0], args[1] ?? null, args[2] ?? null, args[3] ?? null],
    )).rows[0].classification;
    await db.query("SELECT set_config('request.jwt.claim.sub', $1, false)", [SYNTHETIC.b]);
    await assert.rejects(call(SYNTHETIC.ma), /admin_required/);
    await db.query("SELECT set_config('request.jwt.claim.sub', $1, false)", [SYNTHETIC.a]);
    await db.exec("SET test.aal='aal1'");
    await assert.rejects(call(SYNTHETIC.ma), /admin_mfa_required/);
    await db.exec("SET test.aal='aal2'");
    assert.deepEqual(await call(SYNTHETIC.ma), { cohort: 'unclassified', revision: 0, locked: false });
    assert.deepEqual(await call(SYNTHETIC.mb), { cohort: 'test', revision: 0, locked: true });
    await assert.rejects(call(SYNTHETIC.mb, 'real', 0, 'Cannot override pilot evidence'), /reporting_test_account_locked/);
    await assert.rejects(call(SYNTHETIC.ma, 'real', 0, ' '), /invalid_reporting_cohort/);
    assert.deepEqual(await call(SYNTHETIC.ma, 'real', 0, 'Verified through account review'),
      { cohort: 'real', revision: 1, locked: false });
    const report = (await db.query('SELECT hocalist.admin_finance_overview() AS report')).rows[0].report.months.at(-1);
    assert.equal(report.activity.real.requests, 2);
    assert.equal(report.activity.real.offers, 2);
    assert.equal(report.activity.test.confirmations, 1);
    await assert.rejects(call(SYNTHETIC.ma, 'test', 0, 'Old revision'), /reporting_cohort_changed/);
    assert.deepEqual(await call(SYNTHETIC.ma, 'unclassified', 1, 'Review reopened'),
      { cohort: 'unclassified', revision: 2, locked: false });
    await assert.rejects(db.query('SELECT * FROM hocalist.admin_reporting_cohort_history'), /permission denied/);
    await db.exec('RESET ROLE');
    const metadata = (await db.query('SELECT raw_app_meta_data FROM auth.users WHERE id=$1', [SYNTHETIC.ma])).rows[0].raw_app_meta_data;
    assert.deepEqual(metadata, { provider: 'email' });
    const history = (await db.query('SELECT previous_cohort,cohort,actor_id FROM hocalist.admin_reporting_cohort_history ORDER BY revision')).rows;
    assert.deepEqual(history, [
      { previous_cohort: 'unclassified', cohort: 'real', actor_id: SYNTHETIC.a },
      { previous_cohort: 'real', cohort: 'unclassified', actor_id: SYNTHETIC.a },
    ]);
  } finally {
    await db.close();
  }
});
