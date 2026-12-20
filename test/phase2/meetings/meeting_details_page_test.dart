// Buyer meeting details wiring: authoritative offer summary rendering, gated
// actions and prototype fallback.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hocalist/data/phase2/meetings/meeting_codecs.dart';
import 'package:hocalist/domain/phase2/schedule.dart';
import 'package:hocalist/features/approved/onboarding_home_pages.dart';
import 'package:hocalist/features/seller/approved_seller_meets_page.dart';
import 'package:hocalist/features/seller/approved_seller_reschedule_dialog.dart';
import 'package:hocalist/data/local_marketplace_repository.dart';

import '../../test_fonts.dart';
import '../../visual_proof_capture.dart';

MeetingScheduleView _schedule({
  String? placeLabel = 'Cross County Mall',
  String? placeAddress = '123 Synthetic Ave',
  String placeChoice = 'specific_place',
  String status = 'proposed',
}) => MeetingScheduleView(
  sequence: 1,
  date: LocalDate(year: 2026, month: 10, day: 1),
  startTime: LocalTime(hour: 18, minute: 30),
  timezoneId: 'America/New_York',
  offsetMinutes: -240,
  instant: DateTime.utc(2026, 10, 1, 22, 30),
  placeChoice: placeChoice,
  placeLabel: placeLabel,
  placeAddress: placeAddress,
  proposedByUserId: 'user-a',
  status: status,
  createdAt: DateTime.utc(2026, 9, 20),
);

MeetingView _meeting({
  String meetingId = '80000000-0000-4000-8000-000000000001',
  String conversationId = '60000000-0000-4000-8000-000000000001',
  String status = 'proposed',
  bool withSummary = true,
  bool withPending = true,
  bool declined = false,
  bool purchaseSelected = true,
  MeetingScheduleView? acceptedSchedule,
  DateTime? meetingExpiresAt,
  String? cancellationOutcome,
}) => MeetingView(
  meetingId: meetingId,
  conversationId: conversationId,
  requestId: '30000000-0000-4000-8000-000000000001',
  offerId: '40000000-0000-4000-8000-000000000001',
  buyerUserId: 'user-a',
  sellerUserId: 'user-b',
  status: status,
  revision: 1,
  purchaseSelected: purchaseSelected,
  meetingExpiresAt: meetingExpiresAt,
  cancellationOutcome: cancellationOutcome,
  offerSummary: withSummary
      ? const MeetingOfferSummary(
          title: 'Loop Resale iPad Air',
          priceMinor: 39000,
          currencyCode: 'USD',
          revisionId: '41000000-0000-4000-8000-000000000001',
        )
      : null,
  acceptedSchedule: acceptedSchedule ?? (status == 'accepted'
      ? _schedule(status: 'accepted') : null),
  pendingSchedule: withPending ? _schedule() : null,
  revisions: [_schedule(status: declined ? 'rejected' : 'proposed')],
);

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  bool settle = true,
  bool scroll = true,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 900);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'Nunito',
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff1917ff)),
      ),
      home: Scaffold(
        body: scroll ? SingleChildScrollView(child: child) : child,
      ),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
}

void main() {
  testWidgets(
    'buyer meetup uses the maps icon and preserves the original time during a change',
    (tester) async {
      var maps = 0;
      await _pump(
        tester,
        ApprovedMeetingDetailsPage(
          buyerMeetupLayout: true,
          sellerDisplayName: 'Maya QA',
          viewerUserId: 'user-a',
          meeting: _meeting(
            status: 'reschedule_proposed',
            acceptedSchedule: _schedule(status: 'accepted'),
          ),
          onBack: () {},
          onConfirm: () {},
          onDirections: () => maps++,
        ),
      );
      final badge = find.byKey(
        const ValueKey('buyer-meetup-status-below-photo'),
      );
      final mapsButton = find.byKey(
        const ValueKey('approved-meeting-directions'),
      );
      final address = find.text('123 Synthetic Ave');
      expect(find.text('Maya QA · Seller'), findsOneWidget);
      expect(
        tester.getTopLeft(badge).dy,
        greaterThan(tester.getBottomLeft(find.byType(CircleAvatar)).dy),
      );
      expect(
        tester.getTopLeft(mapsButton).dx,
        greaterThan(tester.getTopLeft(address).dx),
      );
      expect(find.textContaining('6:30 PM ET'), findsWidgets);
      expect(
        find.textContaining('Your original meetup is still scheduled'),
        findsOneWidget,
      );
      await tester.tap(mapsButton);
      expect(maps, 1);
      expect(find.text('Meet safely'), findsOneWidget);
    },
  );

  testWidgets(
    'buyer confirmed purchase replaces the PIN controls with the completed state',
    (tester) async {
      await _pump(
        tester,
        ApprovedMeetingDetailsPage(
          buyerMeetupLayout: true,
          purchaseConfirmed: true,
          focusPurchasePin: true,
          meeting: _meeting(status: 'accepted', withPending: false),
          saleConfirmation: const Text('Unconfirmed purchase PIN controls'),
          onBack: () {},
          onConfirm: () {},
        ),
      );
      expect(
        find.byKey(const ValueKey('buyer-meetup-purchase-complete')),
        findsOneWidget,
      );
      expect(find.text('Purchase confirmed'), findsOneWidget);
      expect(find.text('Unconfirmed purchase PIN controls'), findsNothing);
      expect(find.text('Manage meeting'), findsNothing);
    },
  );

  for (final pinShortcut in [false, true]) {
    testWidgets('cancelled accepted meeting hides purchase controls, shortcut=$pinShortcut', (tester) async {
      await _pump(tester, ApprovedMeetingDetailsPage(
        meeting: _meeting(status: 'cancelled', withPending: false,
          acceptedSchedule: _schedule(status: 'accepted')),
        focusPurchasePin: pinShortcut, onBack: () {}, onConfirm: () {},
        saleConfirmation: const Text('Purchase controls'),
      ));
      expect(find.text('Meeting cancelled'), findsOneWidget);
      expect(find.text('Purchase controls'), findsNothing);
      expect(find.text('•••••'), findsNothing);
    });
  }
  testWidgets('PIN shortcut shows a masked card before schedule acceptance', (tester) async {
    await _pump(tester, ApprovedMeetingDetailsPage(
      meeting: _meeting(status: 'proposed', purchaseSelected: false),
      focusPurchasePin: true,
      onBack: () {},
      onConfirm: () {},
      saleConfirmation: const Text('Eligible purchase controls'),
    ));
    expect(find.text('•••••'), findsOneWidget);
    expect(find.text('Eligible purchase controls'), findsNothing);
  });
  testWidgets('reschedule preserves confirmed details and labels proposed changes', (tester) async {
    var accepted = 0;
    await _pump(tester, ApprovedMeetingDetailsPage(
      meeting: _meeting(status: 'accepted',
        acceptedSchedule: _schedule(status: 'accepted', placeLabel: 'Original meeting place', placeAddress: '456 Agreed Street')),
      viewerUserId: 'user-b', onBack: () {}, onConfirm: () => accepted++,
      onDecline: () {},
    ));
    expect(find.text('456 Agreed Street'), findsOneWidget);
    expect(find.text('Original meeting place'), findsNothing);
    expect(find.textContaining('Proposed change:'), findsOneWidget);
    expect(find.textContaining('Your confirmed meeting stays unchanged'), findsOneWidget);
    expect(find.text('Your response needed'), findsWidgets);
    await tester.ensureVisible(find.text('Accept change'));
    if (const bool.fromEnvironment('HOCALIST_MEETING_DESIGN_CAPTURE')) {
      await tester.ensureVisible(find.text('Decline change'));
      await tester.pumpAndSettle();
      await writeProofImage(tester, find.byType(Scaffold).first, 'meeting-change-actions.png');
    }
    await tester.tap(find.text('Accept change'));
    expect(accepted, 1);
  });
  testWidgets('meeting list shows declined change with retained schedule', (tester) async {
    await _pump(tester, ApprovedSellerMeetsPage(
      onOpenChat: () {},
      meetings: [_meeting(status: 'accepted', withPending: false, declined: true,
        meetingExpiresAt: DateTime.utc(2099))],
    ), scroll: false);
    expect(find.text('Change declined'), findsOneWidget);
    expect(find.text('123 Synthetic Ave'), findsOneWidget);
    expect(find.text('Proposed change declined. Your original meeting is still confirmed.'), findsOneWidget);
    expect(find.textContaining('18:30'), findsWidgets);
  });
  for (final buyerLayout in [false, true]) {
    testWidgets('declined reschedule uses a short badge and keeps the original meetup, buyer layout $buyerLayout', (tester) async {
      await _pump(tester, ApprovedMeetingDetailsPage(
        meeting: _meeting(status: 'accepted', withPending: false, declined: true),
        viewerUserId: buyerLayout ? 'user-a' : 'user-b',
        buyerMeetupLayout: buyerLayout,
        onBack: () {},
        onConfirm: () {},
      ));
      final badge = find.text('Change declined');
      expect(badge, findsOneWidget);
      if (!buyerLayout) {
        final price = find.text(r'$390');
        expect(tester.getCenter(badge).dy, closeTo(tester.getCenter(price).dy, 1));
        expect(tester.getTopLeft(badge).dx, greaterThan(tester.getTopRight(price).dx));
      }
      expect(find.text('123 Synthetic Ave'), findsWidgets);
      expect(find.textContaining('6:30 PM'), findsWidgets);
      expect(find.text('Proposed change declined. Your original meeting is still confirmed.'), findsNothing);
    });
  }
  setUpAll(loadHocalistTestFonts);
  for (final viewer in ['user-a', 'user-b']) {
    testWidgets('closed meeting stays closed after buyer decline for $viewer', (tester) async {
      await _pump(tester, ApprovedMeetingDetailsPage(
        onBack: () {}, onConfirm: () {},
        onChoosePurchaseSeller: () {},
        viewerUserId: viewer,
        meeting: _meeting(status: 'cancelled', purchaseSelected: false, withPending: false),
      ));
      expect(find.text('Meeting cancelled'), findsOneWidget);
      expect(find.text('Awaiting buyer confirmation'), findsNothing);
      expect(find.text('Confirm your seller first'), findsNothing);
      expect(find.text('Confirm this seller'), findsNothing);
      expect(find.text('Deal history'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('completed elsewhere names the other seller outcome', (tester) async {
    await _pump(tester, ApprovedMeetingDetailsPage(
      onBack: () {}, onConfirm: () {}, purchaseConfirmed: true,
      meeting: _meeting(status: 'cancelled', purchaseSelected: false),
    ));
    expect(find.text('Purchased from another seller'), findsOneWidget);
    expect(find.text('Purchase completed'), findsNothing);
  });
  testWidgets(
    'declined first proposal offers a new time without confirmation or directions',
    (tester) async {
      var opened = false;
      await _pump(
        tester,
        ApprovedMeetingDetailsPage(
          onBack: () {},
          onConfirm: () {},
          meeting: _meeting(withPending: false, declined: true),
          viewerUserId: 'user-b',
          onReschedule: () => opened = true,
        ),
      );
      expect(find.text('Meeting time declined'), findsOneWidget);
      expect(find.text('Confirm meeting'), findsNothing);
      expect(find.text('View directions in Hocalist'), findsNothing);
      final action = find.text('Propose another time');
      await tester.ensureVisible(action);
      await tester.tap(action);
      expect(opened, isTrue);
      expect(tester.takeException(), isNull);
    },
  );
  for (final width in [320.0, 360.0, 390.0, 430.0]) {
    for (final scale in [1.0, 1.15, 1.3, 1.6]) {
      testWidgets('manage meeting actions fit $width/$scale', (tester) async {
        await _pump(
          tester,
          ApprovedMeetingDetailsPage(
            onBack: () {},
            onConfirm: () {},
            onCancel: () {},
            onDirections: () {},
            onReschedule: () {},
            viewerUserId: 'user-a',
            meeting: _meeting(status: 'accepted', withPending: false),
          ),
        );
        tester.view.physicalSize = Size(width, 900);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Manage meeting'));
        await tester.ensureVisible(find.text('Reschedule meeting'));
        expect(find.text('Cancel meeting'), findsOneWidget);
        expect(
          tester
              .getTopLeft(find.byKey(const ValueKey('meeting-safety-caution')))
              .dy,
          greaterThan(tester.getBottomLeft(find.text('Cancel meeting')).dy),
        );
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('saved proposal history stays on meeting details', (
    tester,
  ) async {
    await _pump(
      tester,
      ApprovedMeetingDetailsPage(
        meeting: _meeting(),
        onBack: () {},
        onConfirm: () {},
        viewerUserId: 'user-b',
      ),
    );
    final history = find.byKey(const ValueKey('meeting-deal-history'));
    await tester.ensureVisible(history);
    await tester.tap(find.text('Deal history'));
    await tester.pumpAndSettle();
    expect(
      find.text('Meeting proposal · Waiting for acceptance'),
      findsOneWidget,
    );
    await tester.drag(
      find.byType(SingleChildScrollView).first,
      const Offset(0, -250),
    );
    await tester.pumpAndSettle();
    await tester.drag(
      find.byType(SingleChildScrollView).first,
      const Offset(0, 250),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('seller can review buyer only after purchase confirmation', (tester) async {
    var opened = 0;
    for (final confirmed in [false, true]) {
      await _pump(tester, ApprovedMeetingDetailsPage(
        onBack: () {}, onConfirm: () {},
        onReviewBuyer: () => opened++,
        meeting: _meeting(status: 'accepted', withPending: false),
        purchaseConfirmed: confirmed,
      ));
      expect(find.text('Review buyer'), confirmed ? findsOneWidget : findsNothing);
    }
    await tester.ensureVisible(find.text('Review buyer'));
    await tester.tap(find.text('Review buyer'));
    expect(opened, 1);
  });

  testWidgets(
    'confirmed purchase keeps meeting facts without cancel or reschedule',
    (tester) async {
      await _pump(
        tester,
        ApprovedMeetingDetailsPage(
          onBack: () {},
          onConfirm: () {},
          onCancel: () {},
          onReschedule: () {},
          onDirections: () =>
              fail('Completed purchases must not open directions'),
          onReviewPurchase: () {},
          meeting: _meeting(status: 'accepted', withPending: false),
          purchaseConfirmed: true,
        ),
      );
      expect(find.text('Loop Resale iPad Air'), findsOneWidget);
      expect(find.text('Purchase completed'), findsOneWidget);
      expect(find.text('Review your purchase'), findsOneWidget);
      final caution = find.byKey(const ValueKey('meeting-safety-caution'));
      expect(
        tester.getTopLeft(caution).dy,
        greaterThan(tester.getBottomLeft(find.text('Review your purchase')).dy),
      );
      expect(
        tester.getTopLeft(caution).dy,
        greaterThan(
          tester
              .getBottomLeft(find.byKey(const ValueKey('meeting-deal-history')))
              .dy,
        ),
      );
      expect(find.text('Meeting note'), findsNothing);
      expect(
        find.byKey(const ValueKey('approved-meeting-directions')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('approved-cancel-meeting-button')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('approved-reschedule-meeting-button')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'buyer location without address keeps its choice and disables maps',
    (tester) async {
      var opened = false;
      await _pump(
        tester,
        ApprovedMeetingDetailsPage(
          onBack: () {},
          onConfirm: () {},
          onDirections: () => opened = true,
          meeting: _meeting(
            status: 'accepted',
            withPending: false,
            acceptedSchedule: _schedule(
              status: 'accepted',
              placeLabel: null,
              placeAddress: null,
              placeChoice: 'buyer_location',
            ),
          ),
        ),
      );
      final field = tester.widget<TextFormField>(
        find.descendant(
          of: find.byKey(const ValueKey('approved-meeting-location-field')),
          matching: find.byType(TextFormField),
        ),
      );
      expect(
        field.initialValue,
        'Buyer location — confirm the address in chat',
      );
      final directions = tester.widget<InkWell>(
        find.byKey(const ValueKey('approved-meeting-directions')),
      );
      expect(directions.onTap, isNull);
      expect(opened, false);
    },
  );

  testWidgets('proposer cannot confirm their own schedule', (tester) async {
    await _pump(
      tester,
      ApprovedMeetingDetailsPage(
        onBack: () {},
        onConfirm: () {},
        meeting: _meeting(),
        viewerUserId: 'user-a',
      ),
    );
    expect(
      find.byKey(const ValueKey('approved-confirm-meeting-button')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('approved-decline-meeting-button')),
      findsNothing,
    );
  });

  testWidgets('real seller list uses server rows and never exposes demo PIN', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ApprovedSellerMeetsPage(
            onOpenChat: () {},
            meetings: [_meeting(meetingExpiresAt: DateTime.utc(2099))],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Loop Resale iPad Air'), findsOneWidget);
    expect(find.text('America/New_York'), findsOneWidget);
    expect(find.text('Enter PIN'), findsNothing);
    expect(find.text('View meeting'), findsOneWidget);
  });

  testWidgets(
    'expired unresolved meetings remain actionable without becoming completed',
    (tester) async {
      final meeting = _meeting(
        status: 'accepted',
        meetingExpiresAt: DateTime.utc(2000),
      );
      MeetingView? opened;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ApprovedSellerMeetsPage(
              onOpenChat: () {},
              meetings: [meeting],
              onOpenMeeting: (value) => opened = value,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('No upcoming appointments'), findsOneWidget);
      expect(find.text('Loop Resale iPad Air'), findsNothing);
      await tester.tap(find.byKey(const Key('sellerMeetFilterClosed')));
      await tester.pumpAndSettle();
      expect(find.text('PIN expired'), findsOneWidget);
      expect(find.text('No purchase recorded.'), findsOneWidget);
      expect(find.text('No upcoming appointments'), findsNothing);
      expect(find.text('Loop Resale iPad Air'), findsOneWidget);
      await tester.ensureVisible(find.text('View meeting'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('View meeting'));
      expect(opened, same(meeting));
      await tester.drag(
        find.byKey(const Key('sellerRealMeets')),
        const Offset(0, 1000),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('sellerMeetFilterCompleted')));
      await tester.pumpAndSettle();
      expect(find.text('Loop Resale iPad Air'), findsNothing);
    },
  );

  for (final (outcome, badge) in [
    ('buyer', 'Canceled by buyer'),
    ('seller', 'Canceled by seller'),
    ('no_show', 'No-show reported'),
    ('declined', 'Meetup declined'),
    (null, 'Canceled'),
  ]) {
    testWidgets('Closed shows the recorded outcome for $badge', (tester) async {
      final meeting = _meeting(status: 'cancelled', withPending: false,
        cancellationOutcome: outcome);
      await tester.pumpWidget(MaterialApp(home: Scaffold(
        body: ApprovedSellerMeetsPage(onOpenChat: () {}, meetings: [meeting]),
      )));
      await tester.pumpAndSettle();
      expect(find.text(badge), findsNothing);
      await tester.tap(find.byKey(const Key('sellerMeetFilterClosed')));
      await tester.pumpAndSettle();
      expect(find.text(badge), findsOneWidget);
      expect(find.text('PIN expired'), findsNothing);
    });
  }

  testWidgets('confirmed purchases are not repeated as unresolved meetings', (
    tester,
  ) async {
    final meeting = _meeting(
      status: 'accepted',
      meetingExpiresAt: DateTime.utc(2000),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ApprovedSellerMeetsPage(
            onOpenChat: () {},
            meetings: [meeting],
            completedMeetingIds: {meeting.meetingId},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final closedTab = find.byKey(const Key('sellerMeetFilterClosed'));
    expect(find.bySemanticsLabel(RegExp(r'^Closed appointments\b')), findsOneWidget);
    expect(find.descendant(of: closedTab, matching: find.byType(CircleAvatar)), findsNothing);
    expect(find.text('Loop Resale iPad Air'), findsNothing);
    await tester.tap(find.byKey(const Key('sellerMeetFilterCompleted')));
    await tester.pumpAndSettle();
    expect(find.text('Loop Resale iPad Air'), findsOneWidget);
    expect(
      find.byKey(ValueKey('sellerRealMeetDirections-${meeting.meetingId}')),
      findsNothing,
    );
    expect(
      find.text(
        'Directions need a confirmed meeting destination. Video calling is not enabled.',
      ),
      findsNothing,
    );
  });

  testWidgets('real empty seller list keeps the approved tabs and empty card', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ApprovedSellerMeetsPage(onOpenChat: () {}, meetings: const []),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No upcoming appointments'), findsOneWidget);
    expect(
      find.text('Appointments you agree to will appear here.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('sellerMeetFilterUpcoming')), findsOneWidget);
    expect(find.byKey(const Key('sellerMeetFilterToday')), findsOneWidget);
    expect(find.byKey(const Key('sellerMeetFilterCompleted')), findsOneWidget);
    expect(find.byKey(const Key('sellerMeetFilterClosed')), findsOneWidget);
    expect(find.text('View meeting'), findsNothing);

    await tester.tap(find.byKey(const Key('sellerMeetFilterCompleted')));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'A meeting is completed after a verified purchase PIN outcome.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('seller card actions use their own meeting and conversation', (
    tester,
  ) async {
    final first = _meeting(status: 'accepted', withPending: false,
      meetingExpiresAt: DateTime.utc(2099));
    final second = _meeting(
      status: 'accepted',
      withPending: false,
      meetingId: '80000000-0000-4000-8000-000000000002',
      conversationId: '60000000-0000-4000-8000-000000000002',
      meetingExpiresAt: DateTime.utc(2099),
    );
    String? messaged, directed;
    var genericMessages = 0;
    await _pump(
      tester,
      ApprovedSellerMeetsPage(
        onOpenChat: () => genericMessages++,
        meetings: [first, second],
        onMessageMeeting: (meeting) => messaged = meeting.conversationId,
        onDirectionsMeeting: (meeting) => directed = meeting.meetingId,
      ),
      scroll: false,
    );
    final message = find.byKey(
      ValueKey('sellerRealMeetMessage-${second.meetingId}'),
    );
    await tester.ensureVisible(message);
    await tester.pumpAndSettle();
    await tester.tap(message);
    expect(messaged, second.conversationId);
    expect(genericMessages, 0);
    final directions = find.byKey(
      ValueKey('sellerRealMeetDirections-${second.meetingId}'),
    );
    await tester.ensureVisible(directions);
    await tester.pumpAndSettle();
    await tester.tap(directions);
    expect(directed, second.meetingId);
  });

  testWidgets(
    'generic destination keeps directions disabled and never uses another meeting',
    (tester) async {
      final meeting = _meeting(
        status: 'accepted',
        withPending: false,
        meetingExpiresAt: DateTime.utc(2099),
        acceptedSchedule: _schedule(
          placeAddress: null,
          placeLabel: 'Seller business',
          placeChoice: 'seller_business',
          status: 'accepted',
        ),
      );
      await _pump(
        tester,
        ApprovedSellerMeetsPage(
          onOpenChat: () {},
          meetings: [meeting],
          onDirectionsMeeting: (_) =>
              fail('Generic location cannot launch directions'),
        ),
        scroll: false,
      );
      final action = find.descendant(
        of: find.byKey(
          ValueKey('sellerRealMeetDirections-${meeting.meetingId}'),
        ),
        matching: find.byType(OutlinedButton),
      );
      expect(tester.widget<OutlinedButton>(action).onPressed, isNull);
      expect(
        find.textContaining('confirmed meeting destination'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'reschedule waits for acknowledgement and reuses uncertain intent',
    (tester) async {
      final keys = <String>[];
      final futureDate = DateUtils.dateOnly(
        DateTime.now(),
      ).add(const Duration(days: 2));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ApprovedSellerRescheduleDialog(
              customerName: 'buyer',
              currentDate: '2026-10-01',
              currentTime: '18:30',
              initialDate: futureDate,
              initialTime: const TimeOfDay(hour: 18, minute: 30),
              timezoneId: 'America/New_York',
              onSubmit: (date, time, occurrence, key) async {
                keys.add(key);
                expect(date, futureDate);
                expect(time.hour, 18);
                return const MeetingActionResult.failure(
                  'Unconfirmed',
                  outcomeUncertain: true,
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Repeated time'), findsNothing);
      expect(find.text('Use ordinary time'), findsNothing);
      await tester.ensureVisible(find.byKey(const Key('sellerSendReschedule')));
      await tester.tap(find.byKey(const Key('sellerSendReschedule')));
      await tester.pumpAndSettle();
      expect(find.text('Unconfirmed'), findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('sellerSendReschedule')));
      await tester.tap(find.byKey(const Key('sellerSendReschedule')));
      await tester.pumpAndSettle();
      expect(keys.length, 2);
      expect(keys.first, keys.last);
    },
  );

  testWidgets('real meeting renders the authoritative offer summary', (
    tester,
  ) async {
    await _pump(
      tester,
      ApprovedMeetingDetailsPage(
        onBack: () {},
        onConfirm: () {},
        meeting: _meeting(),
        onDecline: () {},
      ),
    );
    expect(find.text('Loop Resale iPad Air'), findsOneWidget);
    expect(find.text(r'$390'), findsOneWidget);
    expect(find.text('Your response needed'), findsWidgets);
    expect(find.text('123 Synthetic Ave'), findsOneWidget);
    expect(find.text('Cross County Mall'), findsNothing);
    expect(find.text('Oct 1 • 6:30 PM · America/New_York'), findsOneWidget);
    expect(find.text('iPad Air 5th Gen 64GB'), findsNothing);
    expect(find.text(r'$650'), findsNothing);
    expect(find.text('Yonkers, NY'), findsNothing);
  });

  testWidgets(
    'a missing summary states unavailability without inventing data',
    (tester) async {
      await _pump(
        tester,
        ApprovedMeetingDetailsPage(
          onBack: () {},
          onConfirm: () {},
          meeting: _meeting(withSummary: false),
        ),
      );
      expect(find.text('Offer details unavailable'), findsOneWidget);
      expect(find.text('iPad Air 5th Gen 64GB'), findsNothing);
      expect(find.text(r'$650'), findsNothing);
    },
  );

  testWidgets('pending meetings can be declined and accepted', (tester) async {
    var declined = 0;
    await _pump(
      tester,
      ApprovedMeetingDetailsPage(
        onBack: () {},
        onConfirm: () {},
        meeting: _meeting(),
        onDecline: () => declined++,
      ),
    );
    expect(
      find.byKey(const ValueKey('approved-decline-meeting-button')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('approved-cancel-meeting-button')),
      findsNothing,
    );
    await tester.tap(
      find.byKey(const ValueKey('approved-decline-meeting-button')),
    );
    await tester.pumpAndSettle();
    expect(declined, 1);
  });

  testWidgets('accepted meetings can be cancelled', (tester) async {
    var cancelled = 0;
    await _pump(
      tester,
      ApprovedMeetingDetailsPage(
        onBack: () {},
        onConfirm: () {},
        meeting: _meeting(status: 'accepted', withPending: false),
        onCancel: () => cancelled++,
      ),
    );
    expect(
      find.byKey(const ValueKey('approved-cancel-meeting-button')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('approved-decline-meeting-button')),
      findsNothing,
    );
    await tester.tap(
      find.byKey(const ValueKey('approved-cancel-meeting-button')),
    );
    await tester.pumpAndSettle();
    expect(cancelled, 1);
  });

  testWidgets('busy and error states replace the confirm action', (
    tester,
  ) async {
    await _pump(
      tester,
      ApprovedMeetingDetailsPage(
        onBack: () {},
        onConfirm: () {},
        meeting: _meeting(),
        busy: true,
        error: 'This meeting changed. Refresh and try again.',
      ),
      settle: false,
    );
    expect(find.byKey(const ValueKey('approved-meeting-busy')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('approved-confirm-meeting-button')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('approved-meeting-error')),
      findsOneWidget,
    );
  });

  testWidgets('prototype mode keeps the approved fixture rows', (tester) async {
    await _pump(
      tester,
      ApprovedMeetingDetailsPage(onBack: () {}, onConfirm: () {}),
    );
    expect(find.text('iPad Air 5th Gen 64GB'), findsOneWidget);
    expect(find.text(r'$650'), findsOneWidget);
    expect(find.text('Offer accepted'), findsOneWidget);
    expect(find.text('Yonkers, NY'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('approved-decline-meeting-button')),
      findsNothing,
    );
  });
}
