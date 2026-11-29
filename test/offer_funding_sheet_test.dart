import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hocalist/features/commercial/offer_funding_sheet.dart';
import 'package:hocalist/theme/seller_ui_foundation.dart';

void main() {
  testWidgets(
    'new card opens native Stripe test setup and verifies before returning',
    (tester) async {
      final events = <String>[];
      OfferFundingResult? result;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                child: const Text('Open payment setup'),
                onPressed: () async {
                  result = await showModalBottomSheet<OfferFundingResult>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => OfferFundingSheet(
                      planLabel: 'Pro',
                      request: (body) async {
                        events.add(body['operation'] as String);
                        if (body['operation'] == 'inspect')
                          return {'card': null};
                        if (body['operation'] == 'begin_native') {
                          expect(body['consent_version'], 'paygo-v1');
                          return {
                            'test_mode': true,
                            'kind': 'setup',
                            'intent_id': 'seti_Test',
                          };
                        }
                        expect(body['setup_intent_id'], 'seti_Test');
                        return {'test_mode': true, 'state': 'authorised'};
                      },
                      presentTestCardForm: (_) async =>
                          events.add('stripe_sheet'),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open payment setup'));
      await tester.pumpAndSettle();
      expect(find.text('Continue to Stripe'), findsNothing);
      final consent = find.byType(Checkbox);
      await tester.ensureVisible(consent);
      await tester.tap(consent);
      await tester.pumpAndSettle();
      final addCard = find.text('Add test card');
      await tester.ensureVisible(addCard);
      await tester.tap(addCard);
      await tester.pumpAndSettle();
      expect(events, [
        'inspect',
        'begin_native',
        'stripe_sheet',
        'confirm_native',
      ]);
      expect(result, OfferFundingResult.ready);
    },
  );

  for (final cancel in [true, false]) {
    testWidgets(
      'saved card returns to same draft after ${cancel ? "cancel" : "consent"}',
      (tester) async {
        final events = <Map<String, dynamic>>[];
        OfferFundingResult? outcome;
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Column(
                  children: [
                    const TextField(key: Key('message')),
                    TextButton(
                      onPressed: () async {
                        outcome =
                            await showModalBottomSheet<OfferFundingResult>(
                              context: context,
                              isScrollControlled: true,
                              builder: (_) => OfferFundingSheet(
                                planLabel: 'Free',
                                request: (input) async {
                                  events.add(input);
                                  if (input['operation'] == 'inspect')
                                    return {
                                      'card': {
                                        'brand': 'visa',
                                        'last4': '4242',
                                        'id': 'pm_Test',
                                      },
                                      'authorised': false,
                                    };
                                  return {'state': 'authorised'};
                                },
                              ),
                            );
                      },
                      child: const Text('Send offer'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.enterText(
          find.byKey(const Key('message')),
          'Keep my offer',
        );
        await tester.tap(find.text('Send offer'));
        await tester.pumpAndSettle();
        expect(find.text('VISA •••• 4242'), findsOneWidget);
        expect(find.text('Continue to Stripe'), findsNothing);
        expect(
          tester
              .widget<SellerPrimaryButton>(find.byType(SellerPrimaryButton))
              .onPressed,
          isNull,
        );
        if (!cancel) {
          await tester.tap(find.byType(Checkbox));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Authorize fees'));
        } else {
          await tester.tap(find.text('Return to my offer'));
        }
        await tester.pumpAndSettle();
        expect(
          outcome,
          cancel ? OfferFundingResult.canceled : OfferFundingResult.ready,
        );
        expect(find.text('Keep my offer'), findsOneWidget);
        expect(
          events.map((e) => e['operation']),
          cancel ? ['inspect'] : ['inspect', 'authorize'],
        );
        if (!cancel) expect(events.last['method'], 'pm_Test');
      },
    );
  }
}
