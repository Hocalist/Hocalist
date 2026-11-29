import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hocalist/features/approved/approved_replica_metrics.dart';
import 'package:hocalist/features/approved/offers_chat_pages.dart';
import 'package:hocalist/features/approved/buyer_deal_card.dart';
import 'package:hocalist/features/media/listing_image_placeholder.dart';
import 'package:hocalist/theme/buyer_ui_foundation.dart';

import 'test_fonts.dart';
import 'visual_proof_capture.dart';

final _captureKey = GlobalKey();
final _assetBundle = _WorkspaceAssetBundle();
const _writeOffersChatProof = bool.fromEnvironment(
  'HOCALIST_WRITE_OFFERS_CHAT_PROOF',
);

class _WorkspaceAssetBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) {
    if (!key.startsWith('assets/')) {
      return rootBundle.load(key);
    }
    final bytes = File(key).readAsBytesSync();
    return SynchronousFuture(ByteData.sublistView(Uint8List.fromList(bytes)));
  }
}

class _Calls {
  int back = 0;
  int notifications = 0;
  int viewOffer = 0;
  int chat = 0;
  int filter = 0;
  int select = 0;
  int profile = 0;
  int primary = 0;
  int call = 0;
  int more = 0;
  int requestChange = 0;
  int changeLocation = 0;
  int attach = 0;
  int learnMore = 0;
  int offerRevised = 0;
  int offerRevisionAccepted = 0;
  int continueRequest = 0;
  int withdrawRequest = 0;
  String? sent;

  late final navigation = ApprovedBuyerNavigation(
    onHome: () {},
    onHocatrends: () {},
    onOffers: () {},
    onChats: () {},
    onMore: () {},
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await loadHocalistTestFonts();
    if (_writeOffersChatProof) {
      final icons = FontLoader('MaterialIcons')
        ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
      await icons.load();
    }
  });

  tearDown(() {
    final binding = TestWidgetsFlutterBinding.instance;
    binding.platformDispatcher.clearAllTestValues();
  });

  testWidgets('real offer reward is scoped to the request and explains PIN eligibility', (tester) async {
    final calls = _Calls();
    final reads = <String>[];
    await _pumpPage(
      tester,
      ApprovedOffersReceivedPage(
        comparisonRequestTitle: 'Sample buyer request',
        rewardRequestId: 'request-a',
        loadPotentialReward: (id) async {
          reads.add(id);
          return 45;
        },
        realOffers: const [],
        navigation: calls.navigation,
        onBack: () {},
        onNotifications: () {},
        onViewOffer: () {},
        onChat: () {},
        onFilter: () {},
      ),
      width: 320,
      height: 693,
    );
    expect(reads, ['request-a']);
    expect(find.text(r'Up to $0.45'), findsOneWidget);
    expect(find.textContaining('confirm the purchase with your PIN'), findsNothing);
    await tester.tap(find.text('Potential reward'));
    await tester.pumpAndSettle();
    expect(find.textContaining('confirm the purchase with your PIN'), findsOneWidget);
    expect(find.text('Refunded targeting fees are excluded from the total.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('approved offers and chat responsive proof', () {
    const defaultViewports = <(double, double)>[
      (320, 693),
      (360, 800),
      (390, 844),
      (430, 844),
      (600, 900),
      (768, 1024),
      (980, 1366),
    ];
    for (final viewport in defaultViewports) {
      testWidgets('${viewport.$1.toInt()}x${viewport.$2.toInt()} fits', (
        tester,
      ) async {
        final calls = _Calls();
        for (final page in _pages(calls)) {
          await _pumpPage(
            tester,
            page,
            width: viewport.$1,
            height: viewport.$2,
            textScale: 1,
          );
          expect(tester.takeException(), isNull, reason: '$page at $viewport');
          _expectReplicaWidth(tester, viewport.$1);
        }
      });
    }

    testWidgets('320 default preserves approved horizontal composition', (
      tester,
    ) async {
      final calls = _Calls();

      await _pumpPage(tester, _offers(calls), width: 320, height: 693);
      final card = _offerCard('Northside Tech');
      final title = find.descendant(of: card, matching: find.text('iPad Air 5, 256GB, keyboard case, public pickup, Saturday.'));
      final price = find.descendant(of: card, matching: find.text(r'$420'));
      final photo = find.descendant(of: card, matching: find.byType(ListingImagePlaceholder));
      expect(tester.getRect(photo).right, lessThan(tester.getRect(title).left));
      expect(tester.getRect(title).bottom, lessThan(tester.getRect(price).top));
      final titleWidget = tester.widget<Text>(title);
      expect(titleWidget.maxLines, 2);
      expect(titleWidget.overflow, TextOverflow.ellipsis);
      expect(find.text('Meet-up'), findsNWidgets(2));
      expect(find.text('Meet-up place'), findsNWidgets(2));
      expect(find.text('Available'), findsNWidgets(2));
      expect(find.text('Chat after selection'), findsNothing);
      await _assertReachable(tester, _offerChat('Northside Tech'));

      await _pumpPage(tester, _viewOffer(calls), width: 320, height: 693);
      _expectSameRow(tester, 'Identity verified', '1.2 mi away');
      _expectSameRow(tester, 'Sample reward estimate', 'Sample estimate');
      _expectSameRow(
        tester,
        'Seller PIN for your rewards',
        '15230',
        tolerance: 32,
      );
      await _assertReachable(tester, const Key('approved-view-profile'));
      _expectSameRow(tester, 'About the Seller', 'View profile', tolerance: 24);
      _expectNoTruncatedText(tester);

      await _pumpPage(tester, _chat(calls), width: 320, height: 693);
      _expectSameRow(tester, 'John D.', 'Sample chat');
      expect(find.text('Active deals (1)'), findsOneWidget);
      expect(find.byKey(const Key('active-deal-ipad')), findsOneWidget);
      expect(find.byKey(const Key('active-deal-new')), findsOneWidget);
      expect(find.text('Seller\'s Final Offer'), findsNothing);
      _expectNoTruncatedText(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('compact offers retain thumbnail bounds and reachable actions across phone widths', (tester) async {
      final calls = _Calls();
      for (final width in [320.0, 390.0, 430.0]) {
        await _pumpPage(tester, _offers(calls), width: width, height: 844);
        for (final seller in ['Northside Tech','Loop Resale']) {
          final card = _offerCard(seller);
          final photo = find.descendant(of: card, matching: find.byType(ListingImagePlaceholder));
          final thumbnail = tester.getSize(photo);
          expect(thumbnail.width, inInclusiveRange(64,84));
          expect(thumbnail.height, thumbnail.width);
          expect(tester.getRect(card).width, lessThanOrEqualTo(width));
          await _assertReachable(tester, _offerChat(seller));
        }
        await _assertReachable(tester, const Key('approved-secure-private-notice'));
        expect(tester.takeException(),isNull);
      }
    });

    testWidgets(
      'owned buyer navigation matches global height without overlap',
      (tester) async {
        final calls = _Calls();
        final cases = <(double, double, double)>[
          (320, 693, 58.5 * ApprovedReplicaMetrics.narrowScale),
          (390, 844, 58.5),
          (600, 900, 58.5),
        ];
        final pages = <(Widget Function(), Key)>[
          (() => _offers(calls), const Key('approved-secure-private-notice')),
          (() => _viewOffer(calls), const Key('approved-select-seller')),
          (() => _chat(calls), const Key('approved-chat-message')),
        ];

        for (final dimensions in cases) {
          for (final page in pages) {
            await _pumpPage(
              tester,
              page.$1(),
              width: dimensions.$1,
              height: dimensions.$2,
            );
            final navigation = tester.getRect(
              find.byKey(const Key('approved-bottom-navigation')),
            );
            await _assertReachable(tester, page.$2);
            final finalContent = tester.getRect(find.byKey(page.$2));

            expect(navigation.height, closeTo(dimensions.$3, 0.1));
            expect(
              navigation.top - finalContent.bottom,
              greaterThanOrEqualTo(0),
              reason: '${page.$2} must not overlap navigation at $dimensions',
            );
            expect(tester.takeException(), isNull);
          }
        }
      },
    );

    testWidgets('chat messages keep approved default vertical rhythm', (
      tester,
    ) async {
      final calls = _Calls();

      await _pumpPage(tester, _chat(calls), width: 390, height: 844);
      final firstIncoming = tester.getRect(
        find.byKey(const Key('approved-chat-message-incoming-1')),
      );
      final outgoing = tester.getRect(
        find.byKey(const Key('approved-chat-message-outgoing-1')),
      );
      final secondIncoming = tester.getRect(
        find.byKey(const Key('approved-chat-message-incoming-2')),
      );
      expect(outgoing.top - firstIncoming.bottom, closeTo(6, 0.5));
      expect(secondIncoming.top - outgoing.bottom, closeTo(6, 0.5));
      await _assertReachable(tester, const Key('approved-chat-message'));
      expect(tester.takeException(), isNull);

      await _pumpPage(tester, _chat(calls), width: 320, height: 693);
      final narrowFirst = tester.getRect(
        find.byKey(const Key('approved-chat-message-incoming-1')),
      );
      final narrowOutgoing = tester.getRect(
        find.byKey(const Key('approved-chat-message-outgoing-1')),
      );
      final narrowSecond = tester.getRect(
        find.byKey(const Key('approved-chat-message-incoming-2')),
      );
      final scaledGap = 6 * ApprovedReplicaMetrics.narrowScale;

      expect(narrowOutgoing.top - narrowFirst.bottom, closeTo(scaledGap, 1));
      expect(narrowSecond.top - narrowOutgoing.bottom, closeTo(scaledGap, 1));
      expect(tester.takeException(), isNull);

      await _pumpPage(
        tester,
        _chat(calls),
        width: 390,
        height: 844,
        textScale: 1.6,
      );
      await _assertReachable(tester, const Key('approved-chat-message'));
      expect(tester.takeException(), isNull);
    });

    for (final scale in [1.3, 1.6, 2.0]) {
      testWidgets('all pages preserve actions at 320 and $scale text scale', (
        tester,
      ) async {
        final calls = _Calls();

        await _pumpPage(
          tester,
          _offers(calls),
          width: 320,
          height: 693,
          textScale: scale,
        );
        await _assertReachable(tester, _offerChat('Northside Tech'));

        await _pumpPage(
          tester,
          _viewOffer(calls),
          width: 320,
          height: 693,
          textScale: scale,
        );
        await _assertReachable(tester, const Key('approved-view-profile'));
        await _assertReachable(tester, const Key('approved-select-seller'));

        await _pumpPage(
          tester,
          _chat(calls),
          width: 320,
          height: 693,
          textScale: scale,
        );
        await _assertReachable(tester, const Key('active-deal-ipad'));
        await _assertReachable(tester, const Key('active-deal-new'));
        await _assertReachable(tester, const Key('approved-chat-send'));
        final hocatrendsLabel = tester.widget<Text>(find.text('Hocatrends'));
        expect(hocatrendsLabel.maxLines, 1);
        expect(hocatrendsLabel.softWrap, isFalse);
        expect(hocatrendsLabel.overflow, TextOverflow.ellipsis);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('XL text remains operable on a fluid tablet surface', (
      tester,
    ) async {
      final calls = _Calls();
      for (final page in _pages(calls)) {
        await _pumpPage(tester, page, width: 768, height: 1024, textScale: 2);
        expect(tester.takeException(), isNull);
        expect(
          tester
              .getSize(find.byKey(const Key('approved-replica-viewport')))
              .width,
          768,
        );
      }
    });
  });

  testWidgets('buyer sees reward eligibility when no estimate is available yet', (tester) async {
    final calls = _Calls();
    await _pumpPage(tester, ApprovedOffersReceivedPage(
      onBack: () {}, onNotifications: () {}, onViewOffer: () {},
      onChat: () {}, onFilter: () {}, navigation: calls.navigation, realOffers: const [],
    ), width: 320);
    expect(find.text('Potential reward'), findsOneWidget);
    expect(find.text('No estimate yet'), findsOneWidget);
    expect(find.text(r'$0.15–$0.30'), findsNothing);
    final help = find.text('Potential reward');
    await tester.ensureVisible(help);
    await tester.tap(help);
    await tester.pumpAndSettle();
    expect(find.textContaining('combined reward from eligible sellers'), findsOneWidget);
  });

  testWidgets('approved offer callbacks preserve the current route behavior', (
    tester,
  ) async {
    final calls = _Calls();

    await _pumpPage(tester, _offers(calls), width: 390);
    await _tapReachable(tester, const ValueKey('buyer-top-level-header-notifications'));
    await _tapReachable(tester, const Key('approved-offers-filter'));
    await _tapReachable(tester, const Key('approved-offers-apply-filter'));
    await _tapReachable(tester, _offerChat('Northside Tech'));
    expect(calls.notifications, 1);
    expect(calls.filter, 1);
    expect(calls.viewOffer, 1);

    await _pumpPage(tester, _viewOffer(calls), width: 390);
    await _tapReachable(tester, const Key('approved-view-profile'));
    await _tapReachable(tester, const Key('approved-select-seller'));
    expect(calls.profile, 1);
    expect(calls.select, 1);

    await _pumpPage(tester, _chat(calls), width: 390);
    await _tapReachable(tester, const Key('approved-call-seller'));
    await _tapReachable(tester, const Key('approved-chat-more'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Report seller'));
    await tester.tap(find.text('Report seller'));
    await tester.pumpAndSettle();
    await _tapReachable(tester, const Key('active-deal-ipad'));
    await tester.pumpAndSettle();
    await _tapReachable(tester, const Key('buyer-accept-updated-offer'));
    await _tapReachable(tester, const Key('approved-chat-attach'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose from library'));
    await tester.pumpAndSettle();
    await tester.drag(
      find.byKey(const Key('approved-chat-scroll')),
      const Offset(0, -1000),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('approved-chat-message')),
      'Meet in the public lobby.',
    );
    await _tapReachable(tester, const Key('approved-chat-send'));
    expect(calls.call, 1);
    expect(calls.more, 1);
    expect(calls.primary, 1);
    expect(calls.attach, 1);
    expect(calls.sent, 'Meet in the public lobby.');
  });

  testWidgets('offers cards use shared action colors and page accents remain scoped', (
    tester,
  ) async {
    const offersAccent = BuyerUiTokens.offersAction;
    const detailAndChatAccent = BuyerUiTokens.offerChatAction;
    final calls = _Calls();

    await _pumpPage(tester, _offers(calls), width: 390, height: 844);
    expect(_textColor(tester, '\$0.40'), offersAccent);
    expect(_textColor(tester, '\$420'), BuyerUiTokens.action);
    expect(_textColor(tester, 'Offers'), offersAccent);
    expect(
      _filledButtonColor(tester, _offerChat('Northside Tech')),
      BuyerUiTokens.action,
    );

    await _pumpPage(tester, _viewOffer(calls), width: 390, height: 844);
    expect(_textColor(tester, 'Offers'), detailAndChatAccent);
    expect(_textColor(tester, '15230'), detailAndChatAccent);
    expect(
      _filledButtonColor(tester, const Key('approved-select-seller')),
      detailAndChatAccent,
    );

    await _pumpPage(tester, _chat(calls), width: 390, height: 844);
    expect(_textColor(tester, 'Chats'), detailAndChatAccent);
    await _tapReachable(tester, const Key('active-deal-ipad'));
    expect(
      _filledButtonColor(tester, const Key('buyer-accept-updated-offer')),
      detailAndChatAccent,
    );
  });

  testWidgets('active deals, seller revisions, and request choices are wired', (
    tester,
  ) async {
    final calls = _Calls();

    await _pumpPage(tester, _chat(calls), width: 390, height: 844);
    await _tapReachable(tester, const Key('active-deal-new'));
    expect(find.text('Active deals (2)'), findsOneWidget);
    expect(find.byKey(const Key('active-deal-second')), findsOneWidget);
    expect(find.byKey(const Key('active-deal-new')), findsOneWidget);
    await tester.tap(
      find.byKey(const Key('approved-manage-conversation-deals')),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('approved-conversation-deals-sheet')),
      findsOneWidget,
    );
    expect(find.text('Completed'), findsOneWidget);
    expect(find.text('Cancelled'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('approved-chat-sheet-close')));
    await tester.pumpAndSettle();

    await _pumpPage(tester, _sellerChat(calls), width: 390, height: 844);
    await tester.longPress(find.byKey(const Key('active-deal-ipad')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('approved-active-deal-sheet')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('seller-after-transaction-notice')),
      findsOneWidget,
    );
    expect(find.text('Modify Offer'), findsOneWidget);
    await tester.tap(find.byKey(const Key('seller-modify-offer')));
    await tester.pumpAndSettle();
    expect(find.text('Revise offer'), findsOneWidget);
    await tester.tap(find.byKey(const Key('seller-save-revised-offer')));
    await tester.pumpAndSettle();
    expect(calls.offerRevised, 1);

    await _pumpPage(
      tester,
      _buyerUpdatedOfferChat(calls),
      width: 390,
      height: 844,
    );
    await _tapReachable(tester, const Key('active-deal-ipad'));
    expect(find.byKey(const Key('buyer-offer-updated-notice')), findsOneWidget);
    expect(find.text(r'$620'), findsOneWidget);
    expect(find.text('Today • 4:30 PM'), findsOneWidget);
    expect(find.text('Accept updated terms'), findsOneWidget);
    await tester.ensureVisible(
      find.byKey(const Key('buyer-accept-updated-offer')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('buyer-accept-updated-offer')));
    await tester.pumpAndSettle();
    expect(calls.offerRevisionAccepted, 1);

    await _pumpPage(
      tester,
      _sellerChat(calls, requestChangePending: true),
      width: 390,
      height: 844,
    );
    expect(
      find.byKey(const Key('seller-request-updated-notice')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('seller-continue-updated-request')));
    expect(calls.continueRequest, 1);
  });

  testWidgets('chat deal and menu actions stay in upgraded sheets', (
    tester,
  ) async {
    final calls = _Calls();

    await _pumpPage(tester, _chat(calls), width: 390, height: 844);
    await _tapReachable(tester, const Key('approved-chat-more'));
    expect(
      find.byKey(const ValueKey('approved-conversation-menu')),
      findsOneWidget,
    );
    expect(find.byType(ListTile), findsNothing);
    await tester.ensureVisible(find.text('Search conversation'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Search conversation'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('approved-search-conversation-sheet')),
      findsOneWidget,
    );
    expect(find.byType(AlertDialog), findsNothing);
    await tester.tap(find.byKey(const ValueKey('approved-chat-sheet-close')));
    await tester.pumpAndSettle();

    await _tapReachable(tester, const Key('active-deal-ipad'));
    expect(
      find.byKey(const ValueKey('approved-active-deal-sheet')),
      findsOneWidget,
    );
    expect(find.text('EST. Earn'), findsOneWidget);
    expect(find.text('Your PIN'), findsOneWidget);
    expect(find.text('Accept To Meet'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);

    await _pumpPage(
      tester,
      Scaffold(
        body: ApprovedConversationBody(
          onBack: () {},
          onPrimary: () {},
          onCall: () {},
          onMore: () {},
          onRequestChange: () {},
          onChangeLocation: () {},
          onAttach: () {},
          onSend: (_) {},
          onLearnMore: () {},
          meetingConfirmed: true,
        ),
      ),
      width: 390,
      height: 844,
    );
    await _tapReachable(tester, const Key('active-deal-ipad'));
    await tester.ensureVisible(
      find.byKey(const ValueKey('approved-review-meeting-inline')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('approved-review-meeting-inline')),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('approved-inline-meeting-review')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('captures actual-font comparison renders', (tester) async {
    final calls = _Calls();
    final captures = <String, Widget>{
      'actual-offers-426.png': _offers(calls),
      'actual-view-offer-426.png': _viewOffer(calls),
      'actual-chat-426.png': _chat(calls),
    };

    for (final entry in captures.entries) {
      await _pumpPage(tester, entry.value, width: 426, height: 900);
      expect(
        find.byType(Image),
        findsWidgets,
        reason: '${entry.key} must render decoded approved rasters',
      );
      await writeProofImage(tester, find.byKey(_captureKey), entry.key);
      await expectLater(
        find.byKey(_captureKey),
        matchesGoldenFile('goldens/approved_offers_chat/${entry.key}'),
      );
    }
  }, skip: !_writeOffersChatProof);
}

List<Widget> _pages(_Calls calls) => [
  _offers(calls),
  _viewOffer(calls),
  _chat(calls),
];

Widget _offers(_Calls calls) {
  return ApprovedOffersReceivedPage(
    onBack: () => calls.back++,
    onNotifications: () => calls.notifications++,
    onViewOffer: () => calls.viewOffer++,
    onChat: () => calls.chat++,
    onFilter: () => calls.filter++,
    navigation: calls.navigation,
  );
}

Widget _viewOffer(_Calls calls) {
  return ApprovedViewOfferPage(
    onBack: () => calls.back++,
    onNotifications: () => calls.notifications++,
    onSelectSeller: () => calls.select++,
    onViewProfile: () => calls.profile++,
    navigation: calls.navigation,
  );
}

Widget _chat(_Calls calls) {
  return ApprovedBuyerChatPage(
    onBack: () => calls.back++,
    onPrimary: () => calls.primary++,
    onCall: () => calls.call++,
    onMore: () => calls.more++,
    onRequestChange: () => calls.requestChange++,
    onChangeLocation: () => calls.changeLocation++,
    onAttach: () => calls.attach++,
    onSend: (text) => calls.sent = text,
    onLearnMore: () => calls.learnMore++,
    navigation: calls.navigation,
  );
}

Widget _sellerChat(_Calls calls, {bool requestChangePending = false}) {
  return Scaffold(
    body: ApprovedConversationBody(
      onBack: () => calls.back++,
      onPrimary: () => calls.primary++,
      onCall: () => calls.call++,
      onMore: () => calls.more++,
      onRequestChange: () => calls.requestChange++,
      onChangeLocation: () => calls.changeLocation++,
      onAttach: () => calls.attach++,
      onSend: (text) => calls.sent = text,
      onLearnMore: () => calls.learnMore++,
      viewerIsSeller: true,
      requestChangePending: requestChangePending,
      onOfferRevised: () => calls.offerRevised++,
      onContinueWithRequest: () => calls.continueRequest++,
      onWithdrawFromRequest: () => calls.withdrawRequest++,
    ),
  );
}

Widget _buyerUpdatedOfferChat(_Calls calls) {
  return Scaffold(
    body: ApprovedConversationBody(
      onBack: () => calls.back++,
      onPrimary: () => calls.primary++,
      onCall: () => calls.call++,
      onMore: () => calls.more++,
      onRequestChange: () => calls.requestChange++,
      onChangeLocation: () => calls.changeLocation++,
      onAttach: () => calls.attach++,
      onSend: (text) => calls.sent = text,
      onLearnMore: () => calls.learnMore++,
      offerRevisionPending: true,
      onOfferRevisionAccepted: () => calls.offerRevisionAccepted++,
    ),
  );
}

Future<void> _pumpPage(
  WidgetTester tester,
  Widget page, {
  required double width,
  double height = 824,
  double textScale = 1,
}) async {
  final binding = TestWidgetsFlutterBinding.instance;
  binding.platformDispatcher.views.first.physicalSize = Size(width, height);
  binding.platformDispatcher.views.first.devicePixelRatio = 1;

  await tester.pumpWidget(
    MaterialApp(
      key: ObjectKey(page),
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff080b62)),
        fontFamily: 'Nunito',
        scaffoldBackgroundColor: Colors.white,
      ),
      builder: (context, child) {
        final media = MediaQuery.of(context);
        return DefaultAssetBundle(
          bundle: _assetBundle,
          child: MediaQuery(
            data: media.copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
        );
      },
      home: RepaintBoundary(key: _captureKey, child: page),
    ),
  );
  await tester.pumpAndSettle();
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 80)),
  );
  await tester.pumpAndSettle();
}

Future<void> _assertReachable(WidgetTester tester, Object key) async {
  final finder = key is Finder ? key : find.byKey(key as Key);
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      finder,
      280,
      scrollable: find.byType(Scrollable).first,
    );
  }
  expect(finder, findsOneWidget);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull, reason: '$key must remain reachable');
}

Future<void> _tapReachable(WidgetTester tester, Object key) async {
  final finder = key is Finder ? key : find.byKey(key as Key);
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      finder,
      280,
      scrollable: find.byType(Scrollable).first,
    );
  }
  expect(finder, findsOneWidget);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pump();
}

void _expectSameRow(
  WidgetTester tester,
  String left,
  String right, {
  double tolerance = 18,
}) {
  final leftMatches = find.text(left);
  final rightMatches = find.text(right);
  expect(leftMatches, findsWidgets);
  expect(rightMatches, findsWidgets);
  final leftFinder = leftMatches.first;
  final rightFinder = rightMatches.first;
  expect(
    (tester.getCenter(leftFinder).dy - tester.getCenter(rightFinder).dy).abs(),
    lessThanOrEqualTo(tolerance),
    reason: '"$left" and "$right" must keep the approved horizontal row',
  );
}

void _expectNoTruncatedText(WidgetTester tester) {
  for (final element in find.byType(RichText).evaluate()) {
    final renderObject = element.renderObject;
    if (renderObject is RenderParagraph) {
      expect(
        renderObject.didExceedMaxLines,
        isFalse,
        reason: '320 default must not truncate "${renderObject.text.toPlainText()}"',
      );
    }
  }
}

void _expectReplicaWidth(WidgetTester tester, double viewportWidth) {
  final rect = tester.getRect(
    find.byKey(const Key('approved-replica-viewport')),
  );
  final expectedWidth = viewportWidth.clamp(
    0,
    ApprovedReplicaMetrics.tabletContentMaxWidth,
  );
  expect(rect.width, closeTo(expectedWidth, 0.01));
  expect(rect.center.dx, closeTo(viewportWidth / 2, 0.01));
}

Color? _textColor(WidgetTester tester, String value) {
  return tester.widget<Text>(find.text(value)).style?.color;
}

Color? _filledButtonColor(WidgetTester tester, Object key) {
  final keyed = key is Finder ? key : find.byKey(key as Key);
  final own = tester.widget(keyed);
  if (own is BuyerPrimaryButton) return own.colors?.first ?? BuyerUiTokens.action;
  final shared = find.descendant(
    of: keyed,
    matching: find.byType(BuyerPrimaryButton),
  );
  if (shared.evaluate().isNotEmpty) {
    return tester.widget<BuyerPrimaryButton>(shared.first).colors?.first ?? BuyerUiTokens.action;
  }
  final direct = find.descendant(
    of: keyed,
    matching: find.byType(FilledButton),
  );
  final button = tester.widget<FilledButton>(
    direct.evaluate().isEmpty ? keyed : direct,
  );
  return button.style?.backgroundColor?.resolve(const <WidgetState>{});
}

Finder _offerCard(String seller) => find.byWidgetPredicate((widget) => widget is BuyerDealCard && widget.sellerName == seller);
Finder _offerChat(String seller) => find.descendant(of: _offerCard(seller), matching: find.byType(BuyerPrimaryButton));
