import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hocalist/features/account/legal_privacy.dart';
import 'package:hocalist/features/approved/approved_replica_metrics.dart';
import 'package:hocalist/features/seller/approved_seller_more_page.dart';
import 'package:hocalist/main.dart' show SupportPage;

void main() {
  for (final seller in [false, true]) {
    testWidgets('More exposes legal policies (seller=$seller)', (tester) async {
      var opened = false;
      void open() => opened = true;
      void noop() {}
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: seller
                ? ApprovedSellerMorePage(
                    sellerName: 'Seller',
                    onProfile: noop,
                    onEditProfile: noop,
                    onSettings: noop,
                    onAccessibility: noop,
                    onSafety: noop,
                    onHelp: noop,
                    onLogout: noop,
                    onLegalPrivacy: open,
                  )
                : SingleChildScrollView(
                    child: ApprovedReplicaScope(
                      metrics: ApprovedReplicaMetrics.resolve(
                        availableWidth: 390,
                        textScaler: TextScaler.noScaling,
                      ),
                      child: SupportPage(
                        accent: Colors.blue,
                        name: 'Buyer',
                        email: 'buyer@example.com',
                        onSaved: noop,
                        onSafety: noop,
                        onReport: noop,
                        onHelp: noop,
                        onEditProfile: noop,
                        onSettings: noop,
                        onLogout: noop,
                        onLegalPrivacy: open,
                      ),
                    ),
                  ),
          ),
        ),
      );
      final legal = find.text('Legal & Privacy').last;
      await tester.scrollUntilVisible(legal, 100);
      await tester.tap(legal);
      expect(opened, isTrue);
    });
  }

  testWidgets(
    'Legal & Privacy opens the shared policies and the account action',
    (tester) async {
      var openedAccountData = false;
      final content = await tester.runAsync(
        () => rootBundle.loadString('public-web/app/legal/policies.json'),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DefaultAssetBundle(
              bundle: _PolicyBundle(content!),
              child: Builder(
                builder: (context) {
                  return TextButton(
                    onPressed: () => showLegalPrivacy(
                      context,
                      onAccountData: () => openedAccountData = true,
                    ),
                    child: const Text('Legal & Privacy'),
                  );
                },
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Legal & Privacy'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('legal-privacy')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Version '), findsOneWidget);
      expect(find.text('Accounts and profiles'), findsOneWidget);

      final firstParagraph = find.textContaining('Hocalist LLC operates');
      final scrollPosition = Scrollable.of(
        tester.element(firstParagraph),
      ).position;
      await tester.drag(firstParagraph.hitTestable(), const Offset(0, -160));
      await tester.pumpAndSettle();
      expect(scrollPosition.pixels, greaterThan(0));

      final secondParagraph = find.textContaining('We collect the information');
      final scrolledPixels = scrollPosition.pixels;
      await tester.drag(secondParagraph.hitTestable(), const Offset(0, 100));
      await tester.pumpAndSettle();
      expect(scrollPosition.pixels, lessThan(scrolledPixels));

      await tester.longPress(firstParagraph.hitTestable());
      await tester.pumpAndSettle();
      expect(find.text('Copy'), findsOneWidget);
      await tester.tap(find.text('Copy'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('All policies'));
      await tester.tap(find.text('All policies'));
      await tester.pumpAndSettle();

      final document = find.byKey(const ValueKey('legal-account-data'));
      await tester.ensureVisible(document);
      await tester.tap(document);
      await tester.pumpAndSettle();
      final action = find.text('Open account data & deletion');
      await tester.ensureVisible(action);
      await tester.tap(action);
      await tester.pumpAndSettle();
      expect(openedAccountData, isTrue);
    },
  );
}

class _PolicyBundle extends CachingAssetBundle {
  _PolicyBundle(this.content);

  final String content;

  @override
  Future<ByteData> load(String key) => rootBundle.load(key);

  @override
  Future<String> loadString(String key, {bool cache = true}) =>
      SynchronousFuture(content);
}
