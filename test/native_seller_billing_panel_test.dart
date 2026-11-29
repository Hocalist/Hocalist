import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hocalist/features/commercial/native_seller_billing_panel.dart';
import 'package:hocalist/features/commercial/seller_payment_panel.dart';

void main() {
  testWidgets(
    'Android pilot uses native card management and keeps credit checkout distinct',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                SellerPaymentPanel(),
                SellerPaymentPanel(creditPurchase: true, compact: true),
              ],
            ),
          ),
        ),
      );
      final nativePilot = const bool.fromEnvironment(
        'HOCALIST_NATIVE_BILLING_TEST_UI',
      );
      expect(
        find.text('Manage test payment methods'),
        nativePilot ? findsOneWidget : findsNothing,
      );
      expect(
        find.text('Manage payment methods securely'),
        nativePilot ? findsNothing : findsOneWidget,
      );
      expect(find.text('Open credit checkout'), findsOneWidget);
    },
    variant: const TargetPlatformVariant({TargetPlatform.android}),
  );

  Future<void> show(
    WidgetTester tester,
    NativeBillingCall call,
    Future<void> Function(Map<String, dynamic>) collect, {
    bool paymentMethodOnly = false,
    bool customCreditAmount = false,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: NativeSellerBillingPanel(
              call: call,
              collect: collect,
              paymentMethodOnly: paymentMethodOnly,
              creditsOnly: customCreditAmount,
              customCreditAmount: customCreditAmount,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('custom test top-up sends cents and shows one verified receipt', (
    tester,
  ) async {
    var paid = false;
    final amounts = <Object?>[];
    await show(
      tester,
      (body) async {
        if (body['action'] == 'credit_begin') {
          amounts.add(body['amount_minor']);
          return {'test_mode': true, 'kind': 'payment', 'intent_id': 'pi_test'};
        }
        return {
          'test_mode': true,
          'balance_minor': paid ? 1275 : 0,
          'credited': paid,
          'credited_minor': paid ? 1275 : null,
        };
      },
      (_) async {
        paid = true;
      },
      customCreditAmount: true,
    );
    final amount = find.byKey(const Key('offerTopUpAmount'));
    final button = find.widgetWithText(FilledButton, 'Add test funds');
    await tester.enterText(amount, '0.49');
    await tester.pump();
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    await tester.enterText(amount, '12.75');
    await tester.pump();
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(amounts, [1275]);
    expect(find.text('Test wallet: 12.75 HC'), findsOneWidget);
    expect(find.text('12.75 test HocaCredits added.'), findsOneWidget);
  });

  testWidgets('payment method opens the native test card sheet on one tap', (
    tester,
  ) async {
    final actions = <Object?>[];
    var active = false;
    var last4 = '4242';
    var collected = 0;
    await show(
      tester,
      (body) async {
        actions.add(body['action']);
        if (body['action'] == 'setup_card') {
          expect(body['purpose'], 'update_card');
          return {'test_mode': true, 'kind': 'setup', 'intent_id': 'seti_card'};
        }
        if (body['action'] == 'finish_setup') last4 = '4444';
        return {
          'test_mode': true,
          if (active)
            'subscription': {
              'plan': 'pro',
              'status': 'active',
              'card_last4': last4,
            },
        };
      },
      (_) async {
        collected++;
      },
      paymentMethodOnly: true,
    );

    final button = find.text('Manage payment method');
    expect(actions, isEmpty);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(actions, ['status']);
    expect(collected, 0);
    expect(find.textContaining('Start a Stripe test plan'), findsOneWidget);

    active = true;
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(actions, [
      'status',
      'status',
      'setup_card',
      'finish_setup',
      'status',
    ]);
    expect(collected, 1);
    expect(find.text('Test card ending in 4444'), findsOneWidget);
  });

  for (final mode in ['trial', 'pay_now']) {
    testWidgets('chooses $mode and collects the appropriate Stripe sheet', (
      tester,
    ) async {
      final requests = <Map<String, dynamic>>[];
      final sheets = <Object?>[];
      var started = false;
      await show(
        tester,
        (body) async {
          requests.add(body);
          return {
            'test_mode': true,
            ...switch (body['action']) {
              'setup_card' => {'kind': 'setup', 'intent_id': 'seti_test'},
              'finish_setup' when mode == 'pay_now' => {'kind': 'payment'},
              _ => {
                'trial_available': true,
                if (started)
                  'subscription': {
                    'plan': 'pro',
                    'status': mode == 'trial' ? 'trialing' : 'active',
                  },
              },
            },
          };
        },
        (data) async {
          sheets.add(data['kind']);
          started = true;
        },
      );
      await tester.tap(find.text('Pro · \$15.00/month'));
      await tester.pumpAndSettle();
      expect(find.textContaining('\$0.00 due today'), findsOneWidget);
      expect(find.textContaining('\$15.00 due today'), findsOneWidget);
      expect(requests.map((body) => body['action']), ['status']);
      await tester.tap(
        find.text(mode == 'trial' ? 'Start 14-day free trial' : 'Pay now'),
      );
      await tester.pumpAndSettle();
      expect(requests[1]['purpose'], mode);
      expect(sheets, mode == 'trial' ? ['setup'] : ['setup', 'payment']);
      expect(
        find.text('Pro · ${mode == 'trial' ? 'Trial active' : 'Active'}'),
        findsOneWidget,
      );
    });
  }

  testWidgets(
    'updates the card, schedules a plan, and requires cancellation confirmation',
    (tester) async {
      final actions = <String>[];
      var card = '4242';
      var cancellation = false;
      var scheduled = false;
      await show(tester, (body) async {
        final action = body['action'] as String;
        actions.add(action);
        if (action == 'setup_card')
          return {'test_mode': true, 'kind': 'setup', 'intent_id': 'seti_card'};
        if (action == 'finish_setup') card = '4444';
        if (action == 'change_plan') scheduled = true;
        if (action == 'cancel') cancellation = true;
        return {
          'test_mode': true,
          'subscription': {
            'plan': 'pro',
            'status': 'trialing',
            'period_end': 1920000000,
            'card_last4': card,
            'cancel_at_period_end': cancellation,
            if (scheduled && !cancellation) 'scheduled_plan': 'elite',
          },
        };
      }, (_) async {});
      await tester.tap(find.text('Update card'));
      await tester.pumpAndSettle();
      expect(find.text('Card ending in 4444'), findsOneWidget);
      await tester.tap(find.text('Switch to Elite'));
      await tester.pumpAndSettle();
      expect(actions, isNot(contains('change_plan')));
      await tester.tap(find.text('Schedule plan change'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Elite is scheduled'), findsOneWidget);
      await tester.tap(find.text('Cancel subscription'));
      await tester.pumpAndSettle();
      expect(actions, isNot(contains('cancel')));
      await tester.tap(find.text('Confirm cancellation'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Won’t renew'), findsOneWidget);
      expect(find.text('Pro · Trial active'), findsOneWidget);
    },
  );
}
