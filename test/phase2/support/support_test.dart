import 'package:hocalist/components/pull_refresh.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hocalist/data/phase2/support/support_adapter.dart';
import 'package:hocalist/data/phase2/marketplace/marketplace_transport.dart';
import 'package:hocalist/features/support/support_cases_page.dart';
import 'package:hocalist/main.dart' show AppFrame;
import '../marketplace/support/marketplace_fakes.dart';

const caseId = '10000000-0000-4000-8000-000000000001';
void main() {
  for (final width in [320.0, 430.0]) {
    for (final scale in [1.0, 1.15, 1.3, 1.6]) {
      testWidgets('context report fits $width at $scale', (tester) async {
        final transport = FakeMarketplaceTransport();
        transport.handler = (_) =>
            const MarketplaceTransportData({'items': [], 'next_cursor': null});
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(
                size: Size(width, 900),
                textScaler: TextScaler.linear(scale),
              ),
              child: Scaffold(
                body: SupportCasesPage(
                  adapter: SupportAdapter(
                    transport: transport,
                    session: FakeMarketplaceSession('a'),
                  ),
                  onBack: () {},
                  conversationId: caseId,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Send report'));
        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('supportConversation')), findsOneWidget);
      });
    }
  }
  late FakeMarketplaceSession session;
  late FakeMarketplaceTransport transport;
  late SupportAdapter adapter;
  setUp(() {
    session = FakeMarketplaceSession('a');
    transport = FakeMarketplaceTransport();
    adapter = SupportAdapter(transport: transport, session: session);
  });
  testWidgets('a drag on a case scrolls to the full support reply', (tester) async {
    const body = 'The reporter can read the complete case.';
    const reply = 'Thanks for reaching out. Our support team is reviewing this case.';
    const navigation = Key('test-bottom-navigation');
    tester.view.physicalSize = const Size(360, 670);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    transport.handler = (call) => MarketplaceTransportData({
      'items': call.function == 'support_list'
          ? [
              {
                'id': caseId,
                'reason': 'General support',
                'body': body,
                'response': reply,
                'status': 'in_review',
                'revision': 2,
                'created_at': '2026-11-29T12:00:00Z',
              },
            ]
          : [
              {'code': 'general', 'label': 'General support'},
            ],
      'next_cursor': null,
    });
    await tester.pumpWidget(
      MaterialApp(
        scrollBehavior: const PullRefreshScrollBehavior(),
        home: Scaffold(
          body: PullRefreshHost(
            child: AppFrame(
              childOwnsScroll: true,
              child: SupportCasesPage(
                adapter: adapter,
                generalHelp: true,
                onBack: () {},
              ),
            ),
          ),
          bottomNavigationBar: const SizedBox(key: navigation, height: 56),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final caseBody = find.text(body);
    final response = find.text(reply);
    final scroll = tester.state<ScrollableState>(
      find.ancestor(of: caseBody, matching: find.byType(Scrollable)).first,
    );
    final bottom = tester.getTopLeft(find.byKey(navigation)).dy;
    scroll.position.jumpTo(tester.getCenter(caseBody).dy - (bottom - 22));
    await tester.pumpAndSettle();
    expect(caseBody.hitTestable(), findsOneWidget);
    expect(response.hitTestable(), findsNothing);
    final beforeDrag = scroll.position.pixels;
    await tester.dragFrom(tester.getCenter(caseBody), const Offset(0, -150));
    await tester.pumpAndSettle();
    expect(scroll.position.pixels, greaterThan(beforeDrag));
    expect(response.hitTestable(), findsOneWidget);
    expect(tester.getBottomRight(response).dy, lessThan(bottom));
  });
  test(
    'signed out never dispatches; replacement discards in-flight report',
    () async {
      session.currentUserId = null;
      expect((await adapter.cases()).isFailure, true);
      expect(transport.calls, isEmpty);
      session.currentUserId = 'a';
      final gate = Completer<void>();
      transport.gate = gate.future;
      transport.handler = (_) => const MarketplaceTransportData({
        'id': caseId,
        'status': 'open',
        'revision': 1,
      });
      final pending = adapter.submit(
        reason: 'safety',
        body: 'Synthetic concern',
        operationKey: 'same-key',
      );
      session.currentUserId = 'b';
      gate.complete();
      expect((await pending).errorOrNull?.kind.name, 'permissionDenied');
    },
  );
  test(
    'submission wire preserves intent and server controls identity',
    () async {
      transport.handler = (_) => const MarketplaceTransportData({
        'id': caseId,
        'status': 'open',
        'revision': 1,
      });
      expect(
        (await adapter.submit(
          reason: 'safety',
          body: 'Synthetic concern',
          operationKey: 'same-key',
        )).valueOrNull,
        caseId,
      );
      expect(transport.calls.single.params, {
        'p_operation': 'create',
        'p_key': 'same-key',
        'p_input': {'reason_code': 'safety', 'body': 'Synthetic concern'},
      });
    },
  );
  test('malformed case list is safely rejected', () async {
    transport.handler = (_) => const MarketplaceTransportData({
      'items': [
        {'id': caseId, 'body': 'secret'},
      ],
      'next_cursor': null,
    });
    expect((await adapter.cases()).errorOrNull?.kind.name, 'malformedResponse');
  });
  testWidgets('a buyer reports seller conduct with the selected offer reference', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    transport.handler = (call) => call.function == 'seller_conduct_report'
        ? const MarketplaceTransportData({'id': caseId, 'status': 'open', 'revision': 1})
        : const MarketplaceTransportData({'items': [], 'next_cursor': null});
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SupportCasesPage(
      adapter: adapter, onBack: () {}, conversationId: 'old-text-reference', sellerOfferId: caseId,
    ))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Select report reason'));
    await tester.pumpAndSettle();
    expect(find.text('We could not agree on a price'), findsOneWidget);
    final reason = find.text('Pressured me to bypass Hocalist’s purchase confirmation');
    await tester.ensureVisible(reason);
    await tester.tap(reason);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('supportBody')), 'Sample conduct concern.');
    await tester.ensureVisible(find.text('Send report'));
    await tester.tap(find.text('Send report'));
    await tester.pumpAndSettle();
    final call = transport.calls.singleWhere((call) => call.function == 'seller_conduct_report');
    expect(call.params['p_offer'], caseId);
    expect(call.params['p_category'], 'off_platform_evasion');
    expect(call.params['p_body'], 'Sample conduct concern.');
    expect(find.text('Report received'), findsOneWidget);
  });
  test('feedback screenshots keep their case and retry identity', () async {
    transport.handler = (_) => const MarketplaceTransportData({'case_id': caseId});
    const media = '10000000-0000-4000-8000-000000000002';
    for (var retry = 0; retry < 2; retry++) {
      expect((await adapter.attachScreenshots(caseId: caseId,
        mediaIds: [media], operationKey: 'feedback-screenshots')).valueOrNull, caseId);
    }
    expect(transport.calls[0].params, transport.calls[1].params);
    expect(transport.calls.first.function, 'report_evidence_attach');
    expect(transport.calls.first.params['p_input'], {'case_id': caseId, 'media_ids': [media]});
  });
  for (final seller in [false, true]) {
    testWidgets('chat quick reports work without notes (seller: $seller)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      transport.handler = (call) => switch (call.function) {
        'support_reasons' => const MarketplaceTransportData({
          'items': [
            {'code': 'safety', 'label': 'Unsafe interaction'},
            {'code': 'deal', 'label': 'Deal concern'},
          ],
        }),
        'support_command' || 'seller_conduct_report' => const MarketplaceTransportData({
          'id': caseId, 'status': 'open', 'revision': 1,
        }),
        _ => const MarketplaceTransportData({'items': [], 'next_cursor': null}),
      };
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: SupportCasesPage(
        adapter: adapter, onBack: () {}, conversationId: caseId,
        sellerOfferId: seller ? null : caseId, seller: seller, fromChat: true,
      ))));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Choose a reason'));
      await tester.pumpAndSettle();
      final label = seller
          ? 'Buyer missed a confirmed meetup'
          : 'Offered an illegal product or service';
      expect(find.text(seller
          ? 'Offered an illegal product or service'
          : 'Buyer missed a confirmed meetup'), findsNothing);
      await tester.ensureVisible(find.text(label));
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Send report'));
      await tester.tap(find.text('Send report'));
      await tester.pumpAndSettle();
      final call = transport.calls.singleWhere((call) =>
          call.function == (seller ? 'support_command' : 'seller_conduct_report'));
      final body = 'Reported reason: $label\n\nConversation reference: $caseId';
      if (seller) {
        expect(call.params['p_input'], {'reason_code':'deal', 'body':body});
      } else {
        expect(call.params['p_offer'], caseId);
        expect(call.params['p_category'], 'illegal_listing');
        expect(call.params['p_body'], body);
      }
      expect(find.text('Report received'), findsOneWidget);
    });
  }

  testWidgets('Something else preserves written chat reports', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    transport.handler = (call) => switch (call.function) {
      'support_reasons' => const MarketplaceTransportData({
        'items': [{'code': 'deal', 'label': 'Deal concern'}],
      }),
      'support_command' => const MarketplaceTransportData({'id':caseId, 'status':'open', 'revision':1}),
      _ => const MarketplaceTransportData({'items': [], 'next_cursor': null}),
    };
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SupportCasesPage(
      adapter: adapter, onBack: () {}, conversationId: caseId, fromChat: true,
    ))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose a reason'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Something else'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Send report'));
    await tester.tap(find.text('Send report'));
    await tester.pumpAndSettle();
    expect(find.text('Add at least 10 characters to explain what happened.'), findsOneWidget);
    expect(transport.calls.where((call) => call.function == 'support_command'), isEmpty);
    const notes = 'Please review what happened during this interaction.';
    await tester.enterText(find.byKey(const Key('supportBody')), notes);
    await tester.ensureVisible(find.text('Send report'));
    await tester.tap(find.text('Send report'));
    await tester.pumpAndSettle();
    final call = transport.calls.singleWhere((call) => call.function == 'support_command');
    expect(call.params['p_input'], {
      'reason_code': 'deal',
      'body': '$notes\n\nConversation reference: $caseId',
    });
  });
  testWidgets(
    'validation keeps case state visible and does not claim a loading failure',
    (tester) async {
      transport.handler = (_) =>
          const MarketplaceTransportData({'items': [], 'next_cursor': null});
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SupportCasesPage(adapter: adapter, onBack: () {}),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Send report'));
      await tester.tap(find.text('Send report'));
      await tester.pumpAndSettle();
      expect(find.text('Check your report'), findsOneWidget);
      expect(
        find.text('Choose a reason and add at least 10 characters.'),
        findsOneWidget,
      );
      expect(find.text('Support could not be loaded'), findsNothing);
      expect(find.byKey(const Key('supportError')), findsNothing);
      expect(find.text('No reports submitted yet.'), findsOneWidget);
      expect(
        transport.calls.where((call) => call.function == 'support_command'),
        isEmpty,
      );
    },
  );
  testWidgets(
    'report waits for acknowledgement and uncertain retry keeps same key',
    (tester) async {
      var attempts = 0;
      transport.handler = (call) {
        if (call.function == 'support_reasons') {
          return const MarketplaceTransportData({
            'items': [
              {'code': 'safety', 'label': 'Unsafe interaction'},
            ],
          });
        }
        if (call.function == 'support_list') {
          return const MarketplaceTransportData({
            'items': [],
            'next_cursor': null,
          });
        }
        if (++attempts == 1) {
          return const MarketplaceTransportError(
            kind: MarketplaceTransportErrorKind.connectivity,
          );
        }
        return const MarketplaceTransportData({
          'id': caseId,
          'status': 'open',
          'revision': 1,
        });
      };
      tester.view.physicalSize = const Size(390, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SupportCasesPage(
              adapter: adapter,
              onBack: () {},
              conversationId: caseId,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Select report reason'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Unsafe interaction').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('supportBody')),
        'Please review this synthetic safety concern.',
      );
      await tester.ensureVisible(find.text('Send report'));
      await tester.tap(find.text('Send report'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('supportAcknowledged')), findsNothing);
      expect(find.text('Retry report'), findsOneWidget);
      expect(find.text('Couldn’t verify your report'), findsOneWidget);
      expect(find.text('Support could not be loaded'), findsNothing);
      expect(find.text('No reports submitted yet.'), findsOneWidget);
      await tester.ensureVisible(find.text('Retry report'));
      await tester.tap(find.text('Retry report'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('supportAcknowledged')), findsOneWidget);
      final writes = transport.calls
          .where((c) => c.function == 'support_command')
          .toList();
      expect(writes, hasLength(2));
      expect(writes[0].params, writes[1].params);
      expect(
        (writes[0].params['p_input'] as Map)['body'],
        'Please review this synthetic safety concern.\n\nConversation reference: $caseId',
      );
      expect(find.byKey(const Key('supportConversation')), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('supportBody')))
            .maxLength,
        3700 - '\n\nConversation reference: $caseId'.length,
      );
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('failed next page preserves cases and retries same cursor', (
    tester,
  ) async {
    var moreCalls = 0;
    transport.handler = (call) {
      if (call.function == 'support_reasons') {
        return const MarketplaceTransportData({'items': []});
      }
      if (call.params['p_cursor'] != null) {
        moreCalls++;
        expect(call.params['p_cursor'], caseId);
        return const MarketplaceTransportError(
          kind: MarketplaceTransportErrorKind.connectivity,
        );
      }
      return const MarketplaceTransportData({
        'items': [
          {
            'id': caseId,
            'reason': 'Safety',
            'body': 'Existing case details',
            'status': 'open',
            'revision': 1,
            'created_at': '2026-09-23T10:00:00Z',
          },
        ],
        'next_cursor': caseId,
      });
    };
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SupportCasesPage(adapter: adapter, onBack: () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (var attempt = 0; attempt < 2; attempt++) {
      await tester.ensureVisible(find.text('Load more cases'));
      await tester.tap(find.text('Load more cases'));
      await tester.pumpAndSettle();
      expect(find.text('Existing case details'), findsOneWidget);
      expect(find.text('No reports submitted yet.'), findsNothing);
    }
    expect(moreCalls, 2);
  });
  testWidgets('failed refresh retains previously loaded cases', (tester) async {
    var reads = 0;
    transport.handler = (call) {
      if (call.function == 'support_reasons') {
        return const MarketplaceTransportData({'items': []});
      }
      if (++reads > 1) {
        return const MarketplaceTransportError(
          kind: MarketplaceTransportErrorKind.connectivity,
        );
      }
      return const MarketplaceTransportData({
        'items': [
          {
            'id': caseId,
            'reason': 'Safety',
            'body': 'Existing case details',
            'status': 'open',
            'revision': 1,
            'created_at': '2026-09-23T10:00:00Z',
          },
        ],
        'next_cursor': null,
      });
    };
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SupportCasesPage(adapter: adapter, onBack: () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();
    tester.widget<PullRefreshAction>(find.byType(PullRefreshAction).first).onRefresh!();
    await tester.pumpAndSettle();
    expect(find.text('Existing case details'), findsOneWidget);
    expect(find.text('Support could not be loaded'), findsOneWidget);
    expect(find.text('No reports submitted yet.'), findsNothing);
  });
}
