import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hocalist/features/commercial/live_billing_pilot_panel.dart';

void main() {
  Future<void> show(
    WidgetTester tester,
    bool showCredits,
    Map<String, dynamic>? data,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LiveBillingPilotPanel(
            showCredits: showCredits,
            load: () async => data,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('shows the verified trial and its nonrenewal status', (
    tester,
  ) async {
    await show(tester, false, {
      'subscription': {
        'plan': 'pro',
        'status': 'trialing',
        'paid_until': '2030-01-14T18:00:00Z',
        'cancel_at_period_end': true,
      },
    });
    expect(find.text('Live pilot subscription'), findsOneWidget);
    expect(find.textContaining('Pro · Trial active'), findsOneWidget);
    expect(find.textContaining('Won’t renew.'), findsOneWidget);
  });

  testWidgets('a verified purchase does not appear as spendable HocaCredits', (
    tester,
  ) async {
    await show(tester, true, {
      'verified_credit_purchases': [
        {'amount_minor': 1250},
      ],
    });
    expect(
      find.text('12.50 HC purchase verified by Stripe. Pending wallet credit.'),
      findsOneWidget,
    );
  });

  testWidgets('renders no pilot activity for an account without pilot access', (
    tester,
  ) async {
    await show(tester, true, null);
    expect(find.text('Live pilot credit purchases'), findsNothing);
  });

  testWidgets('reports a credit purchase after the live wallet receives it', (
    tester,
  ) async {
    await show(tester, true, {
      'verified_credit_purchases': [
        {'amount_minor': 2000, 'wallet_funded': true},
      ],
    });
    expect(find.text('20.00 HC added to your live wallet.'), findsOneWidget);
  });

  testWidgets('checkout is available only when the service enables it', (
    tester,
  ) async {
    await show(tester, false, {'checkout_available': false});
    expect(find.text('Pro · \$15/month'), findsNothing);
    Map<String, dynamic>? sent;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LiveBillingPilotPanel(
            key: const ValueKey('enabled-pilot'),
            showCredits: false,
            load: () async => {
              'checkout_available': true,
              'subscription_trial_available': true,
            },
            openCheckout: (body) async {
              sent = body;
              return true;
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pro · \$15/month'));
    await tester.pumpAndSettle();
    expect(sent, isNull);
    expect(find.text('Start 14-day free trial'), findsOneWidget);
    expect(find.textContaining('\$0.00 due today'), findsOneWidget);
    expect(find.textContaining('\$15.00 due today'), findsOneWidget);
    await tester.tap(find.text('Pay now'));
    await tester.pumpAndSettle();
    expect(sent?['plan'], 'pro');
    expect(sent?['subscription_start'], 'pay_now');
    expect(sent?['idempotency_key'], matches(RegExp(r'^[0-9a-f-]{36}$')));
  });

  testWidgets('refreshes after returning from checkout until Pro is verified', (
    tester,
  ) async {
    var verified = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LiveBillingPilotPanel(
            showCredits: false,
            openCheckout: (_) async => true,
            load: () async => {
              'checkout_available': true,
              'subscription_trial_available': true,
              if (verified)
                'subscription': {
                  'plan': 'pro',
                  'status': 'trialing',
                  'cancel_at_period_end': false,
                },
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pro · \$15/month'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start 14-day free trial'));
    await tester.pumpAndSettle();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.textContaining('Pro · Trial active'), findsNothing);
    verified = true;
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.textContaining('Pro · Trial active'), findsOneWidget);
    expect(find.textContaining('Won’t renew.'), findsNothing);
  });

  testWidgets('waits for a new funded credit receipt after checkout', (
    tester,
  ) async {
    var funded = false;
    var checkouts = 0;
    final fundedObservations = <String?>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LiveBillingPilotPanel(
            showCredits: true,
            openCheckout: (_) async {
              checkouts++;
              return true;
            },
            onStatusChanged: (status) =>
                fundedObservations.add(latestFundedLiveCreditPurchase(status)),
            load: () async => {
              'checkout_available': true,
              'credit_options': [
                {'id': 'pack', 'amount_minor': 2000},
              ],
              'verified_credit_purchases': [
                {
                  'amount_minor': 2000,
                  'verified_at': 'new',
                  'wallet_funded': funded,
                },
                {
                  'amount_minor': 2000,
                  'verified_at': 'old',
                  'wallet_funded': true,
                },
              ],
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Buy live HocaCredits'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\$20.00 USD'));
    await tester.pumpAndSettle();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(fundedObservations.last, 'old');
    funded = true;
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(fundedObservations.last, 'new');
    expect(find.text('20.00 HC added to your live wallet.'), findsOneWidget);
    expect(checkouts, 1);
  });
}
