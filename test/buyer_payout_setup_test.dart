import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hocalist/features/commercial/buyer_payout_setup.dart';

void main() {
  testWidgets('return refreshes payout status and retry requests a fresh link', (
    tester,
  ) async {
    addTearDown(() {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    });
    final actions = <String>[];
    final opened = <Uri>[];
    var ready = false;
    var links = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BuyerPayoutSetup(
            request: (action) async {
              actions.add(action);
              return action == 'status'
                  ? {'saved': ready, 'ready': ready}
                  : {'url': 'https://accounts.stripe.com/test-${++links}'};
            },
            open: (uri) async {
              opened.add(uri);
              return true;
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Manage payout'));
    await tester.pumpAndSettle();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('Manage payout'), findsOneWidget);
    await tester.tap(find.text('Manage payout'));
    await tester.pumpAndSettle();
    expect(opened.map((uri) => uri.path), ['/test-1', '/test-2']);

    ready = true;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('Edit payout details'), findsOneWidget);
    expect(actions, ['status', 'manage', 'status', 'manage', 'status']);
  });

  for (final saved in [false, true]) {
    testWidgets('one tap opens hosted form for saved=$saved', (tester) async {
      final actions = <String>[];
      final opened = <Uri>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BuyerPayoutSetup(
              request: (action) async {
                actions.add(action);
                return action == 'status'
                    ? {'saved': saved, 'ready': false}
                    : {'url': 'https://connect.stripe.com/test-only'};
              },
              open: (url) async {
                opened.add(url);
                return true;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(opened, isEmpty);
      await tester.tap(
        find.text(saved ? 'Edit payout details' : 'Manage payout'),
      );
      await tester.pumpAndSettle();
      expect(actions, ['status', 'manage']);
      expect(opened.single.host, 'connect.stripe.com');
    });
  }
}
