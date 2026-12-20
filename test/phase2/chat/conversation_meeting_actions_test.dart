import 'dart:async';
import 'package:hocalist/main.dart' show findDealMeeting;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hocalist/data/local_marketplace_repository.dart';
import 'package:hocalist/data/phase2/meetings/meeting_codecs.dart';
import 'package:hocalist/domain/phase2/schedule.dart';
import 'package:hocalist/features/approved/offers_chat_pages.dart';
import 'package:hocalist/features/chat/conversation_meeting_actions.dart';

MeetingView meeting({
  bool accepted = false,
  bool declined = false,
  String? proposer = 'seller',
  bool chosen = true,
  String id = 'meeting',
}) {
  MeetingScheduleView schedule(String status) => MeetingScheduleView(
    sequence: status == 'proposed' && accepted ? 2 : 1,
    date: LocalDate(year: 2026, month: 10, day: 18),
    startTime: LocalTime(hour: 14, minute: 30),
    timezoneId: 'America/Chicago',
    offsetMinutes: -300,
    instant: DateTime.utc(2026, 10, 18, 19, 30),
    placeChoice: 'specific_place',
    placeLabel: status == 'proposed' && accepted ? 'Community center' : 'Test library',
    proposedByUserId: proposer ?? 'seller',
    status: status,
    createdAt: DateTime.utc(2026, 10, 17),
  );
  return MeetingView(
    meetingId: id,
    conversationId: 'chat',
    requestId: 'request-$id',
    offerId: 'offer-$id',
    buyerUserId: 'buyer',
    sellerUserId: 'seller',
    status: accepted ? 'accepted' : 'proposed',
    revision: 1,
    acceptedSchedule: accepted ? schedule('accepted') : null,
    pendingSchedule: proposer == null ? null : schedule('proposed'),
    purchaseSelected: chosen,
    revisions: declined ? [schedule('rejected')] : [],
  );
}

Future<void> pump(
  WidgetTester tester, {
  required MeetingView deal,
  String user = 'buyer',
  bool completed = false,
  Future<void> Function(MeetingView)? accept,
  double width = 390,
  double scale = 1,
  List<MeetingView>? deals,
  String? selectedDealId,
  bool compact = false,
}) async {
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: ConversationMeetingActions(
            compact: compact,
            meetings: deals ?? [deal],
            selectedDealId: selectedDealId,
            viewerUserId: user,
            completedIds: completed ? {deal.meetingId} : {},
            onAccept: accept ?? (_) async {},
            onDecline: (_) async {},
            onReschedule: (_) async {},
            onDirections: (_) async {},
            onChoosePurchase: (_) async {},
            onReview: (_) async {},
            confirmationBuilder: (_) => Text(
              user == 'buyer' ? 'Buyer PIN controls' : 'Seller PIN entry',
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  for (final seller in [false, true]) {
    testWidgets('chat meetup actions explain unavailable states and work once confirmed (seller=$seller)', (tester) async {
      String? rescheduled;
      var confirmed = false;
      var changePending = false;
      late StateSetter refresh;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: StatefulBuilder(builder: (context, setState) {
          refresh = setState;
          return ApprovedConversationBody(
            onBack: () {},
            onPrimary: () {},
            onCall: () {},
            onMore: () {},
            onRequestChange: () {},
            onChangeLocation: () {},
            onAttach: () {},
            onSend: (_) => fail('Sharing must only update the draft.'),
            onLearnMore: () {},
            viewerIsSeller: seller,
            realEntries: const [],
            selectedDealId: 'meeting',
            realDeals: [ApprovedDealView(
              meetingId: 'meeting', offerId: 'offer', title: 'Desk lamp',
              priceLabel: r'$25', statusLabel: confirmed ? 'Meeting set' : 'Waiting for buyer',
              scheduleLabel: '2026-12-22 16:45', zoneLabel: 'America/New_York',
              placeLabel: 'Test library', purchaseSelected: confirmed,
              pendingLabel: changePending ? 'Meetup change proposed' : null,
              canShareMeetup: confirmed, canSuggestMeetup: confirmed && !changePending,
            )],
            onRespondToMeetup: (meeting, _) async => MeetingActionResult.success(meeting),
            onSuggestMeetup: (id) => rescheduled = id,
          );
        })),
      ));
      await tester.pumpAndSettle();

      Future<void> openActions() async {
        await tester.tap(find.byKey(const Key('approved-chat-attach')));
        await tester.pumpAndSettle();
      }
      final share = find.text('Share meetup details');
      final reschedule = find.text('Reschedule meetup');
      InkWell action(Finder title) => tester.widget<InkWell>(
        find.ancestor(of: title, matching: find.byType(InkWell)).first,
      );
      Future<void> closeActions() async {
        tester.state<NavigatorState>(find.byType(Navigator).first).pop();
        await tester.pumpAndSettle();
      }

      await openActions();
      expect(find.text('Available when the meetup is confirmed and active.'), findsOneWidget);
      expect(find.text('Available after the buyer accepts the offer.'), findsOneWidget);
      expect(action(share).onTap, isNull);
      expect(action(reschedule).onTap, isNull);
      await closeActions();

      refresh(() { confirmed = true; changePending = true; });
      await tester.pumpAndSettle();
      await openActions();
      expect(action(share).onTap, isNotNull);
      expect(action(reschedule).onTap, isNull);
      expect(find.text('Wait for a response to the current meetup proposal.'), findsOneWidget);
      await closeActions();

      refresh(() => changePending = false);
      await tester.pumpAndSettle();
      await openActions();
      expect(action(share).onTap, isNotNull);
      expect(action(reschedule).onTap, isNotNull);
      await tester.tap(share);
      await tester.pumpAndSettle();
      expect(tester.widget<EditableText>(find.byType(EditableText)).controller.text,
          '2026-12-22 16:45 · America/New_York · Test library');
      await openActions();
      await tester.tap(reschedule);
      await tester.pumpAndSettle();
      expect(rescheduled, 'meeting');
    });

    testWidgets('deal picker and incoming meetup proposal for ${seller ? 'seller' : 'buyer'}', (tester) async {
      tester.view.physicalSize = const Size(320, 760);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final change = meeting(id: 'other', accepted: true,
          proposer: seller ? 'buyer' : 'seller');
      final decisions = <(String, bool)>[];
      String selected = 'first';
      String? opened;
      bool pending = true;
      bool multiple = false;
      String? priceOffer;
      bool pricePending = false;
      bool? priceResponse;
      late VoidCallback addDeals;
      late VoidCallback addPriceProposal;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(builder: (context, update) {
            addDeals = () => update(() => multiple = true);
            addPriceProposal = () => update(() => pricePending = true);
            return ApprovedConversationBody(
            onBack: () {},
            onPrimary: () {},
            onCall: () {},
            onMore: () {},
            onRequestChange: () {},
            onChangeLocation: () {},
            onAttach: () {},
            onSend: (_) {},
            onLearnMore: () {},
            viewerIsSeller: seller,
            realEntries: const [],
            realDeals: [
              const ApprovedDealView(meetingId: 'first', offerId: 'offer-first', title: 'Camera tripod',
                  priceLabel: r'$35', statusLabel: 'Meeting set'),
              if (multiple) ...[
                const ApprovedDealView(meetingId: 'other', offerId: 'offer-other', title: 'LED light',
                  priceLabel: r'$20', statusLabel: 'Your response needed', canSuggestMeetup: true),
                const ApprovedDealView(meetingId: 'third', title: 'Camera bag',
                  priceLabel: r'$15', statusLabel: 'Meeting set'),
              ],
            ],
            previousDeals: const [
              ApprovedDealView(meetingId: 'past', title: 'Old deal',
                  priceLabel: r'$10', statusLabel: 'Completed', completed: true),
            ],
            selectedDealId: selected,
            onSelectRealDeal: (id) => update(() => selected = id),
            onOpenRealDeal: (id) => opened = id,
            meetupProposals: pending && multiple
                ? [(meeting: change, title: 'LED light')] : const [],
            onRespondToMeetup: (proposal, accept) async {
              decisions.add((proposal.meetingId, accept));
              update(() => pending = false);
              return MeetingActionResult.success(proposal);
            },
            onSuggestMeetup: (_) {},
            onProposePrice: (id) => priceOffer = id,
            priceProposals: [
              if (pricePending)
                (offerId: 'offer-other', revisionId: 'price-other', title: 'LED light',
                  currentPrice: r'$20', proposedPrice: r'$18', incoming: true),
            ],
            onRespondToPrice: (proposal, accept) async {
              expect(proposal.offerId, 'offer-other');
              priceResponse = accept;
              update(() => pricePending = false);
              return null;
            },
          );
          }),
        ),
      ));
      await tester.pumpAndSettle();
      final count = find.byKey(const Key('chat-deal-count'));
      expect(find.descendant(of: count, matching: find.text('1')), findsOneWidget);
      await tester.tap(count);
      await tester.pumpAndSettle();
      expect(find.text('1 active deal'), findsOneWidget);
      expect(find.textContaining(seller
          ? 'When the buyer accepts another of your offers'
          : 'When you accept another offer from this seller'), findsOneWidget);
      await tester.tap(find.text('Got it'));
      await tester.pumpAndSettle();
      addDeals();
      await tester.pumpAndSettle();
      expect(find.text('Meetup change proposed'), findsOneWidget);
      expect(find.textContaining(seller ? 'The buyer proposed' : 'The seller proposed'), findsOneWidget);
      expect(find.textContaining('Test library'), findsOneWidget);
      expect(find.textContaining('Community center'), findsOneWidget);
      await tester.tap(find.text('Later'));
      await tester.pumpAndSettle();
      expect(find.text('Meetup change proposed'), findsNothing);
      final explore = find.byKey(const ValueKey('deal-details-first'));
      expect(find.descendant(of: count, matching: find.text('3')), findsOneWidget);
      final exploreRect = tester.getRect(explore);
      final exploreLabel = find.descendant(
        of: explore, matching: find.text('Explore deal'),
      );
      final chevron = find.descendant(
        of: explore, matching: find.byIcon(Icons.chevron_right_rounded),
      );
      final countRect = tester.getRect(count);
      expect(tester.getRect(exploreLabel).right, tester.getRect(chevron).left);
      expect(exploreRect.right - tester.getRect(chevron).right, lessThanOrEqualTo(10));
      expect(countRect.height, exploreRect.height);
      expect(countRect.left, greaterThan(exploreRect.right));
      await tester.tap(count);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('approved-real-deal-row-other')));
      await tester.pumpAndSettle();
      expect(opened, isNull);
      await tester.tap(find.byKey(const ValueKey('deal-details-other')));
      expect(opened, 'other');
      await tester.tap(find.text('Review meetup proposal · LED light'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(seller ? 'Decline' : 'Accept'));
      await tester.pumpAndSettle();
      expect(decisions, [('other', !seller)]);
      expect(find.text('Meetup change proposed'), findsNothing);
      await tester.tap(find.byKey(const Key('approved-chat-more')));
      await tester.pumpAndSettle();
      expect(find.text('Ask for a change'), findsNothing);
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('approved-chat-attach')));
      await tester.pumpAndSettle();
      expect(find.text('Reschedule meetup'), findsOneWidget);
      final priceAction = find.text(seller ? 'Update price' : 'Request a price change');
      await tester.ensureVisible(priceAction);
      await tester.tap(priceAction);
      await tester.pumpAndSettle();
      expect(priceOffer, 'offer-other');
      addPriceProposal();
      await tester.pumpAndSettle();
      expect(find.text('Price change proposed'), findsOneWidget);
      expect(find.text(r'Proposed price: $18'), findsOneWidget);
      await tester.tap(find.text(seller ? 'Accept' : 'Decline'));
      await tester.pumpAndSettle();
      expect(priceResponse, seller);
      expect(tester.takeException(), isNull);
    });
  }

  test('seller opens the selected offer meeting in a shared buyer conversation', () {
    final meetings = [meeting(id: 'first'), meeting(id: 'second')];
    expect(findDealMeeting(meetings, 'chat', 'offer-second')?.meetingId, 'second');
    expect(findDealMeeting(meetings, 'chat', 'offer-without-meeting'), isNull);
    expect(findDealMeeting(meetings, 'another-chat', 'offer-second'), isNull);
  });
  for (final compact in [false, true]) {
    testWidgets('declined change retains original schedule (compact=$compact)', (tester) async {
      await pump(tester, deal: meeting(accepted: true, declined: true, proposer: null), compact: compact);
      expect(find.text('Proposed change declined. Your original meeting is still confirmed.'), findsOneWidget);
      expect(find.text('Accept meeting'), findsNothing);
      expect(find.textContaining('Oct 18'), findsWidgets);
    });
  }
  testWidgets(
    'compact meeting controls stay usable across phone widths and text scales',
    (tester) async {
      for (final width in [320.0, 360.0, 390.0, 430.0]) {
        for (final scale in [1.0, 1.15, 1.3, 1.6]) {
          var accepted = false;
          await pump(
            tester,
            deal: meeting(),
            compact: true,
            width: width,
            scale: scale,
            accept: (_) async {
              accepted = true;
            },
          );
          await tester.tap(find.text('Accept meeting'));
          await tester.pumpAndSettle();
          expect(accepted, isTrue);
          expect(tester.takeException(), isNull);
        }
      }
    },
  );
  testWidgets(
    'compact accepted purchase controls expand explicitly and completion removes them',
    (tester) async {
      final deal = meeting(accepted: true, proposer: null);
      await pump(tester, deal: deal, compact: true);
      expect(find.text('Your purchase PIN'), findsOneWidget);
      await tester.tap(find.text('Your purchase PIN'));
      await tester.pumpAndSettle();
      expect(find.text('Buyer PIN controls'), findsOneWidget);
      await pump(tester, deal: deal, compact: true, completed: true);
      expect(find.text('Your purchase PIN'), findsNothing);
      expect(find.text('Review your purchase'), findsOneWidget);
      expect(find.text('Directions'), findsNothing);
    },
  );
  testWidgets(
    'pending change blocks PIN and overlapping changes for both roles',
    (tester) async {
      for (final user in ['buyer', 'seller']) {
        await pump(tester, deal: meeting(accepted: true), user: user);
        expect(find.text('Buyer PIN controls'), findsNothing);
        expect(find.text('Seller PIN entry'), findsNothing);
        expect(find.text('Propose a new date or time'), findsNothing);
        expect(
          find.text('Accept meeting'),
          user == 'buyer' ? findsOneWidget : findsNothing,
        );
      }
    },
  );

  testWidgets(
    'a selected deal without a meeting never inherits another deal actions',
    (tester) async {
      await pump(
        tester,
        deal: meeting(),
        selectedDealId: 'offer-without-meeting',
      );
      expect(find.text('Accept meeting'), findsNothing);
      expect(find.text('Your meeting is set'), findsNothing);
    },
  );
  testWidgets('card-selected deal controls acceptance without a dropdown', (
    tester,
  ) async {
    final first = meeting(id: 'first', proposer: 'seller');
    final second = meeting(id: 'second', proposer: 'buyer');
    await pump(
      tester,
      deal: second,
      deals: [first, second],
      selectedDealId: 'offer-second',
    );
    expect(find.text('Waiting for acceptance'), findsOneWidget);
    expect(find.text('Accept meeting'), findsNothing);
    expect(find.byType(DropdownButtonFormField<String>), findsNothing);
  });
  testWidgets('confirmed seller: recipient accepts and proposer waits', (
    tester,
  ) async {
    await pump(tester, deal: meeting());
    expect(find.text('Accept meeting'), findsOneWidget);
    expect(find.text('Decline proposed time'), findsOneWidget);
    expect(find.text('Confirm this seller'), findsNothing);
    expect(find.text('Buyer PIN controls'), findsNothing);
    await pump(tester, deal: meeting(), user: 'seller');
    expect(find.text('Waiting for acceptance'), findsOneWidget);
    expect(find.text('Accept meeting'), findsNothing);
    expect(find.text('Decline proposed time'), findsNothing);
    expect(find.text('Confirm this seller'), findsNothing);
  });
  testWidgets('seller confirmation precedes all meeting controls', (
    tester,
  ) async {
    await pump(tester, deal: meeting(chosen: false));
    expect(find.text('Confirm this seller'), findsOneWidget);
    expect(find.text('Accept meeting'), findsNothing);
    expect(find.text('Decline proposed time'), findsNothing);
    expect(find.text('Buyer PIN controls'), findsNothing);
    await pump(tester, deal: meeting(chosen: false), user: 'seller');
    expect(find.text('Waiting for buyer confirmation'), findsOneWidget);
    expect(find.text('Confirm this seller'), findsNothing);
    expect(find.text('Accept meeting'), findsNothing);
  });
  testWidgets(
    'accepted meeting exposes role-specific PIN and reschedule in chat',
    (tester) async {
      for (final user in ['buyer', 'seller']) {
        await pump(
          tester,
          deal: meeting(accepted: true, proposer: null, chosen: true),
          user: user,
        );
        expect(find.text('Your meeting is set'), findsOneWidget);
        expect(find.text('Propose a new date or time'), findsOneWidget);
        expect(
          find.text(
            user == 'buyer' ? 'Buyer PIN controls' : 'Seller PIN entry',
          ),
          findsOneWidget,
        );
        expect(find.text('Accept meeting'), findsNothing);
      }
    },
  );
  testWidgets(
    'completion removes directions and PIN; review belongs to buyer',
    (tester) async {
      for (final user in ['buyer', 'seller']) {
        await pump(
          tester,
          deal: meeting(accepted: true, proposer: null),
          user: user,
          completed: true,
        );
        expect(find.text('Purchase completed'), findsOneWidget);
        expect(find.text('View directions'), findsNothing);
        expect(find.text('Propose a new date or time'), findsNothing);
        expect(find.text('Buyer PIN controls'), findsNothing);
        expect(find.text('Seller PIN entry'), findsNothing);
        expect(
          find.text('Review your purchase'),
          user == 'buyer' ? findsOneWidget : findsNothing,
        );
      }
    },
  );
  testWidgets(
    'double tap cannot send two decisions and the exact meeting is passed',
    (tester) async {
      final gate = Completer<void>();
      final ids = <String>[];
      await pump(
        tester,
        deal: meeting(id: 'specific'),
        accept: (m) async {
          ids.add(m.meetingId);
          await gate.future;
        },
      );
      await tester.tap(find.text('Accept meeting'));
      await tester.pump();
      await tester.tap(find.text('Accept meeting'));
      await tester.pump();
      expect(ids, ['specific']);
      gate.complete();
      await tester.pumpAndSettle();
    },
  );
  for (final width in [320.0, 390.0]) {
    for (final scale in [1.0, 1.3, 1.6]) {
      testWidgets('meeting actions fit $width at $scale', (tester) async {
        await pump(
          tester,
          deal: meeting(accepted: true),
          width: width,
          scale: scale,
        );
        expect(tester.takeException(), isNull);
      });
    }
  }
}
