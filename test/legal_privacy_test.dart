import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hocalist/features/account/legal_privacy.dart';
import 'package:hocalist/features/seller/approved_seller_account_pages.dart';
import 'package:hocalist/main.dart' show AppTextSize, BuyerSettingsPage;

void main() {
  for (final seller in [false, true]) {
    testWidgets(
      'Account Settings exposes legal policies in Privacy (seller=$seller)',
      (tester) async {
        var opened = false;
        void open() => opened = true;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: seller
                    ? ApprovedSellerSettingsPage(
                        darkMode: false,
                        textSizeLabel: 'Default',
                        onBack: () {},
                        onEditProfile: () {},
                        onThemeChanged: (_) {},
                        onAccessibility: () {},
                        onLegalPrivacy: open,
                      )
                    : BuyerSettingsPage(
                        darkMode: false,
                        textSize: AppTextSize.values.first,
                        onEditProfile: () {},
                        onThemeChanged: (_) {},
                        onAccessibility: () {},
                        onLegalPrivacy: open,
                      ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Privacy'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Legal & Privacy'));
        expect(opened, isTrue);
      },
    );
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
