import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hocalist/features/discovery/marketplace_search_sheet.dart';
import 'package:hocalist/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_fonts.dart';

void main() {
  setUpAll(loadHocalistTestFonts);
  const searchIcon = ValueKey('marketplace-header-search');
  const searchInput = ValueKey('marketplace-search-input');

  for (final seller in [false, true]) {
    testWidgets('header search opens role-specific results (seller=$seller)', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 800);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      SharedPreferences.setMockInitialValues({
        'hocalist.hasSession': true,
        'hocalist.authenticated': true,
        'hocalist.role': seller ? 'seller' : 'buyer',
        'hocalist.page': seller ? 'sellerDashboard' : 'buyerDashboard',
      });
      await tester.pumpWidget(const HocalistPrototype());
      await tester.pumpAndSettle();

      final search = find.byKey(searchIcon);
      final bell = find.byKey(
        seller
            ? const Key('sellerNotifications')
            : const ValueKey('buyer-top-level-header-notifications'),
      );
      expect(search, findsOneWidget);
      expect(tester.getCenter(search).dx, lessThan(tester.getCenter(bell).dx));
      await tester.tap(search);
      await tester.pumpAndSettle();
      expect(
        find.text(seller ? 'Search buyer requests' : 'Search Hocatrends'),
        findsOneWidget,
      );
      final input = find.descendant(
        of: find.byKey(searchInput),
        matching: find.byType(TextField),
      );
      expect(input, findsOneWidget);
      await tester.enterText(input, 'iPad');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();

      expect(find.byKey(searchInput), findsNothing);
      if (seller) {
        final resultSearch = find.byKey(const Key('sellerLeadsSearch'));
        expect(tester.widget<TextField>(resultSearch).controller?.text, 'iPad');
        expect(find.text('Looking for iPad Air (5th gen)'), findsOneWidget);
      } else {
        expect(find.text('iPad Air'), findsOneWidget);
        expect(find.text('See Sellers'), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'suggestions prefer prefix matches and submit the selected title',
    (tester) async {
      String? result;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  result = await showMarketplaceSearch(
                    context,
                    seller: true,
                    suggestions: Future.value([
                      'Need spring lawn care',
                      'Lawn care service',
                      ' lawn CARE service ',
                      'Furniture assembly',
                    ]),
                  );
                },
                child: const Text('Open search'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open search'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'LAWN CA');
      await tester.pumpAndSettle();
      expect(find.text('Lawn care service'), findsOneWidget);
      expect(find.text(' lawn CARE service '), findsNothing);
      expect(find.text('Furniture assembly'), findsNothing);
      expect(
        tester.getTopLeft(find.text('Lawn care service')).dy,
        lessThan(tester.getTopLeft(find.text('Need spring lawn care')).dy),
      );
      await tester.tap(find.text('Lawn care service'));
      await tester.pumpAndSettle();
      expect(result, 'Lawn care service');
    },
  );
}
