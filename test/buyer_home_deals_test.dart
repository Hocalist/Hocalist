import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hocalist/domain/phase2/common.dart';
import 'package:hocalist/domain/phase2/money.dart';
import 'package:hocalist/domain/phase2/offers.dart';
import 'package:hocalist/domain/phase2/schedule.dart';
import 'package:hocalist/domain/phase2/requests.dart';
import 'package:hocalist/data/phase2/meetings/meeting_codecs.dart';
import 'package:hocalist/features/approved/buyer_deal_card.dart';
import 'package:hocalist/features/approved/home_upcoming_meeting_card.dart';
import 'package:hocalist/features/approved/confirm_offered_meeting_sheet.dart';
import 'package:hocalist/features/approved/offers_chat_pages.dart';
import 'package:hocalist/features/approved/onboarding_home_pages.dart';
import 'test_fonts.dart';
import 'visual_proof_capture.dart';

final _now = DateTime.utc(2030, 11, 20);
Offer _offer(
  String id, {
  OfferRevisionStatus? newerRevisionStatus,
  OfferStatus status = OfferStatus.selected,
  bool buyerHasReplied = true,
}) {
  final newPriceAccepted = newerRevisionStatus == OfferRevisionStatus.accepted;
  final terms = OfferTerms(
    price: Money(minorUnits: 65000, currencyCode: 'USD'),
    message: 'Includes charger.',
    schedule: LocalSchedule(
      date: LocalDate(year: 2030, month: 11, day: 23),
      startTime: LocalTime(hour: 15, minute: 0),
      timezoneId: 'America/Chicago',
    ),
    place: MeetingPlace(
      choice: MeetupPlaceChoice.sellerBusiness,
      label: 'Business address',
    ),
  );
  return Offer(
    id: id,
    requestId: 'request-$id',
    buyerUserId: 'buyer',
    sellerUserId: 'seller',
    sellerProfileId: 'seller-profile',
    sellerDisplayName: 'Jonathan Sanchez',
    requestTitle: 'iPad Air 5th Gen (64GB)',
    status: status,
    buyerHasReplied: buyerHasReplied,
    conversationId: status == OfferStatus.submitted ? null : 'chat-$id',
    acceptedRevisionId: status == OfferStatus.submitted
        ? null
        : (newPriceAccepted ? 'new-$id' : 'accepted-$id'),
    stamp: RecordStamp(revision: 2, createdAt: _now, updatedAt: _now),
    revisions: [
      OfferRevision(
        id: 'accepted-$id',
        offerId: id,
        sequence: 1,
        terms: terms,
        status: newPriceAccepted
            ? OfferRevisionStatus.superseded
            : OfferRevisionStatus.accepted,
        proposedByUserId: 'seller',
        createdAt: _now,
      ),
      if (newerRevisionStatus != null)
        OfferRevision(
          id: 'new-$id',
          offerId: id,
          sequence: 2,
          terms: terms.copyWith(
            price: Money(minorUnits: 90000, currencyCode: 'USD'),
          ),
          status: newerRevisionStatus,
          proposedByUserId: 'seller',
          createdAt: _now,
        ),
    ],
  );
}

MeetingView _meeting({MeetingScheduleView? accepted, MeetingScheduleView? pending, String status = 'accepted', DateTime? expiresAt}) {
  final schedule = MeetingScheduleView(sequence: 1, date: LocalDate(year: 2030, month: 11, day: 23), startTime: LocalTime(hour: 15, minute: 0),
    timezoneId: 'America/Chicago', offsetMinutes: -360, instant: DateTime.utc(2030, 11, 23, 21),
    placeChoice: 'seller_business', placeLabel: 'Business address',
    placeAddress: '112 N Green St, Chicago, IL 60607, USA',
    proposedByUserId: 'seller', status: 'accepted', createdAt: _now);
  return MeetingView(meetingId: 'meeting', conversationId: 'chat-agreed', requestId: 'request-agreed', offerId: 'agreed',
    buyerUserId: 'buyer', sellerUserId: 'seller', status: status, revision: 2,
    purchaseSelected: true, acceptedSchedule: accepted ?? schedule, pendingSchedule: pending,
    revisions: [accepted ?? schedule, if (pending != null) pending],
    meetingExpiresAt: expiresAt ?? DateTime.utc(2030, 11, 24, 6));
}

void main() {
  for (final reduced in [false, true]) {
    testWidgets('Resolved home review can reopen details with reduced motion $reduced', (t) async {
      final motion = HomeMeetupMotion();
      final meeting = _meeting();
      motion.recordDecision('buyer', meeting, accepted: true);
      var opened = 0;
      await t.pumpWidget(MaterialApp(home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduced),
        child: Scaffold(body: HomeUpcomingMeetingCard(
          meeting: meeting,
          viewerUserId: 'buyer',
          motion: motion,
          onOpen: () => opened++,
        )),
      )));
      expect(find.byIcon(Icons.check_circle_outline),
        reduced ? findsNothing : findsOneWidget);
      await t.pumpAndSettle();
      expect(find.byIcon(Icons.check_circle_outline), findsNothing);
      final photo = find.byKey(const ValueKey('upcoming-meeting-photo-meeting'));
      await t.tapAt(t.getCenter(photo));
      expect(opened, 1);
      expect(t.takeException(), isNull);
    });
  }

  for (final proposer in ['buyer', 'seller']) {
    testWidgets('Only the recipient sees Review change for a $proposer proposal', (t) async {
      final original = _meeting().acceptedSchedule!;
      final pending = MeetingScheduleView(
        sequence: 2, date: original.date,
        startTime: LocalTime(hour: 16, minute: 15),
        timezoneId: original.timezoneId, offsetMinutes: original.offsetMinutes,
        instant: original.instant.add(const Duration(hours: 1, minutes: 15)),
        placeChoice: 'specific_place', placeLabel: 'New library entrance',
        proposedByUserId: proposer, status: 'proposed', createdAt: _now,
      );
      final recipient = proposer == 'buyer' ? 'seller' : 'buyer';
      String? opened;
      final review = find.byKey(const ValueKey('upcoming-meeting-review-meeting'));
      final photo = find.byKey(const ValueKey('upcoming-meeting-photo-meeting'));
      Future<void> show(String viewer, MeetingView meeting) async {
        await t.pumpWidget(MaterialApp(home: Scaffold(
          body: SizedBox(width: 318, child: HomeUpcomingMeetingCard(
            meeting: meeting, viewerUserId: viewer,
            onOpen: () => opened = meeting.meetingId,
          )),
        )));
        await t.pumpAndSettle();
      }
      final changed = _meeting(pending: pending, status: 'reschedule_proposed');
      await show(proposer, changed);
      final normalSize = t.getSize(find.byType(HomeUpcomingMeetingCard));
      expect(review, findsNothing);
      expect(photo, findsOneWidget);
      await show('unrelated', changed);
      expect(review, findsNothing);
      await show(recipient, changed);
      expect(review, findsOneWidget);
      expect(photo, findsNothing);
      expect(t.getSize(find.byType(HomeUpcomingMeetingCard)), normalSize);
      expect(find.text('3:00 PM'), findsOneWidget);
      expect(find.text('4:15 PM'), findsNothing);
      await t.tap(review);
      expect(opened, 'meeting');
      await show(recipient, _meeting(accepted: pending));
      expect(review, findsNothing);
      expect(find.text('4:15 PM'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('Upcoming cards match in size and open details from their photo', (t) async {
    final base = _meeting();
    String? opened;
    final longSchedule = MeetingScheduleView(
      sequence: 2,
      date: base.acceptedSchedule!.date,
      startTime: base.acceptedSchedule!.startTime,
      timezoneId: 'America/Chicago',
      offsetMinutes: -360,
      instant: DateTime.utc(2030, 11, 23, 21),
      placeChoice: 'specific_place',
      placeLabel: 'Library entrance',
      placeAddress: '112 North Green Street, Second Floor, West Entrance, Chicago, IL 60607',
      proposedByUserId: 'seller',
      status: 'accepted',
      createdAt: _now,
    );
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 370,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              HomeUpcomingMeetingCard(
                key: const ValueKey('short-meetup'),
                meeting: base,
                offer: _offer('agreed'),
                onOpen: () => opened = 'first',
              ),
              HomeUpcomingMeetingCard(
                key: const ValueKey('long-meetup'),
                meeting: _meeting(accepted: longSchedule, pending: base.acceptedSchedule,
                  status: 'reschedule_proposed'),
                onOpen: () => opened = 'second',
              ),
            ],
          ),
        ),
      ),
    ));
    await t.pumpAndSettle();
    final short = find.byKey(const ValueKey('short-meetup'));
    final long = find.byKey(const ValueKey('long-meetup'));
    expect(t.getSize(short), t.getSize(long));
    expect(find.text('Awaiting agreement'), findsNothing);
    expect(find.text('Manage'), findsNothing);
    final title = t.widget<Text>(
      find.descendant(of: short, matching: find.text('iPad Air 5th Gen (64GB)')),
    );
    expect(title.maxLines, 1);
    expect(title.softWrap, isFalse);
    expect(title.overflow, TextOverflow.fade);
    final photo = find.descendant(
      of: short,
      matching: find.byKey(const ValueKey('upcoming-meeting-photo-meeting')),
    );
    expect(t.getSize(photo).width, t.getSize(photo).height);
    await t.tapAt(t.getCenter(photo));
    await t.pumpAndSettle();
    expect(opened, 'first');
    await t.tapAt(t.getCenter(long));
    await t.pumpAndSettle();
    expect(opened, 'second');
    expect(find.text('Cancel meetup'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('Buyer Home badges seller proposals and keeps the deal card compact', (t) async {
    t.view.physicalSize = const Size(390, 1600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    MeetingScheduleView changed(String proposer) => MeetingScheduleView(
      sequence: 2, date: LocalDate(year: 2030, month: 11, day: 24),
      startTime: LocalTime(hour: 16, minute: 30), timezoneId: 'America/Chicago',
      offsetMinutes: -360, instant: DateTime.utc(2030, 11, 24, 22, 30),
      placeChoice: 'specific_place', placeLabel: 'New pickup spot', placeAddress: '50 Market Street',
      proposedByUserId: proposer, status: 'proposed', createdAt: _now,
    );
    Future<void> show(Offer offer, MeetingView meeting) async {
      await t.pumpWidget(MaterialApp(home: ApprovedBuyerHomePage(
        name: 'Buyer', requestTitle: '', requestPosted: false,
        onCreate: () {}, onRequestDetails: () {}, onOffers: () {}, onRecentActivity: () {}, onWallet: () {},
        realRequests: const [], realMeetings: [meeting], homeOffers: [offer],
      )));
      await t.pumpAndSettle();
    }
    final card = find.byKey(const ValueKey('home-negotiation-agreed'));
    Finder line(String text) => find.descendant(of: card, matching: find.text(text));
    await show(_offer('agreed', newerRevisionStatus: OfferRevisionStatus.proposed),
      _meeting(pending: changed('seller')));
    expect(line(r'$650'), findsOneWidget);
    expect(line('Pending Approval'), findsOneWidget);
    expect(line('View details'), findsOneWidget);
    expect(line(r'Proposed price: $900'), findsNothing);
    expect(line('Proposed place: 50 Market Street'), findsNothing);

    await show(_offer('agreed', newerRevisionStatus: OfferRevisionStatus.rejected),
      _meeting(pending: changed('buyer')));
    expect(line(r'$650'), findsOneWidget);
    expect(line('Pending Approval'), findsNothing);

    await show(_offer('agreed', newerRevisionStatus: OfferRevisionStatus.accepted),
      _meeting(accepted: changed('seller')));
    expect(line(r'$900'), findsOneWidget);
    expect(line('Meetup confirmed'), findsOneWidget);
    expect(line('Pending Approval'), findsNothing);
  });

  testWidgets('Deal Details opens independent Maps links for agreed and proposed places', (t) async {
    final opened = <Uri>[];
    final offer = _offer('agreed', newerRevisionStatus: OfferRevisionStatus.proposed);
    final pending = MeetingScheduleView(
      sequence: 2, date: LocalDate(year: 2030, month: 11, day: 24),
      startTime: LocalTime(hour: 16, minute: 30), timezoneId: 'America/Chicago',
      offsetMinutes: -360, instant: DateTime.utc(2030, 11, 24, 22, 30),
      placeChoice: 'specific_place', placeLabel: 'Library lobby', placeAddress: '50 Market Street',
      proposedByUserId: 'seller', status: 'proposed', createdAt: _now,
    );
    await t.pumpWidget(MaterialApp(home: Scaffold(body: ApprovedRealDealDetailsSheet(
      deal: ApprovedDealView.fromSelectedOffer(offer), viewerIsSeller: false,
      onClose: () {}, onOpenMeeting: null, hideUnavailableAction: true,
      buyerHomeTerms: BuyerHomeDealTerms(offer, _meeting(pending: pending)),
      meetupLocation: const DealMeetupLocation(label: 'Coffee shop', address: '10 Main Street'),
      onOpenMap: opened.add,
    ))));
    expect(find.text('Coffee shop\n10 Main Street'), findsOneWidget);
    expect(find.text('Library lobby\n50 Market Street'), findsOneWidget);
    expect(find.text(r'$900'), findsOneWidget);
    expect(find.text('Maps'), findsNWidgets(2));
    for (final button in find.text('Maps').evaluate().toList()) {
      final finder = find.byElementPredicate((element) => element == button);
      await t.ensureVisible(finder);
      await t.tap(finder);
    }
    expect(opened.map((url) => url.host), ['www.google.com', 'www.google.com']);
    expect(opened.map((url) => url.queryParameters['destination']), ['10 Main Street', '50 Market Street']);
    expect(const DealMeetupLocation(label: 'Seller business').maps, isNull);
  });

  testWidgets('Deal Details separates accepting from long-press offer options', (t) async {
    var confirmed = false;
    String? option;
    await t.pumpWidget(MaterialApp(home: Builder(builder: (context) => Scaffold(
      body: ApprovedRealDealDetailsSheet(
        deal: ApprovedDealView.fromSelectedOffer(_offer('open', status: OfferStatus.submitted), buyer: true),
        viewerIsSeller: false,
        onClose: () {},
        onOpenMeeting: null,
        hideUnavailableAction: true,
        onAcceptOffer: () async {
          confirmed = await confirmOfferedMeeting(context,
            title: 'Desk lamp', time: 'Sunday at 3 PM',
            timezone: 'America/Chicago', place: 'Business address');
        },
        onReschedule: () => option = 'reschedule',
        onDeclineOffer: () => option = 'decline',
      ),
    ))));
    final accept = find.text('Accept Offer');
    await t.ensureVisible(accept);
    await t.tap(accept);
    await t.pumpAndSettle();
    expect(find.text('Confirm meeting'), findsOneWidget);
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
    expect(confirmed, isFalse);
    expect(accept, findsOneWidget);

    await t.longPress(accept);
    await t.pumpAndSettle();
    expect(find.text('Confirm meeting'), findsNothing);
    expect(find.text('Decline offer'), findsOneWidget);
    await t.tap(find.text('Reschedule'));
    await t.pumpAndSettle();
    expect(option, 'reschedule');

    await t.longPress(accept);
    await t.pumpAndSettle();
    await t.tap(find.text('Decline offer'));
    await t.pumpAndSettle();
    expect(option, 'decline');
  });

  testWidgets('Meetup review compares both schedules in the shared sheet for a seller', (t) async {
    final opened = <Uri>[];
    final agreed = _meeting().acceptedSchedule!;
    final pending = MeetingScheduleView(
      sequence: 2, date: agreed.date, startTime: LocalTime(hour: 17, minute: 30),
      timezoneId: agreed.timezoneId, offsetMinutes: agreed.offsetMinutes,
      instant: agreed.instant.add(const Duration(hours: 2, minutes: 30)),
      placeChoice: 'specific_place', placeLabel: 'Library lobby',
      placeAddress: '50 Market Street', proposedByUserId: 'buyer',
      status: 'proposed', createdAt: _now,
    );
    await t.pumpWidget(MaterialApp(home: Scaffold(
      body: ApprovedRealDealDetailsSheet(
        deal: ApprovedDealView.fromSelectedOffer(_offer('agreed')),
        viewerIsSeller: true, onClose: () {}, onOpenMeeting: null,
        hideUnavailableAction: true,
        meetupLocation: DealMeetupLocation.fromSchedule(agreed),
        pendingMeetup: pending, onOpenMap: opened.add,
        meetupReviewActions: const Text('Accept change'),
      ),
    )));
    expect(t.getTopLeft(find.text('Agreed meetup')).dy,
      lessThan(t.getTopLeft(find.text('Proposed meetup')).dy));
    expect(find.text('Pending change'), findsNothing);
    expect(find.text('Accept change'), findsOneWidget);
    for (final button in find.text('Maps').evaluate().toList()) {
      final finder = find.byElementPredicate((element) => element == button);
      await t.ensureVisible(finder);
      await t.tap(finder);
    }
    expect(opened.map((url) => url.queryParameters['destination']),
      ['112 N Green St, Chicago, IL 60607, USA', '50 Market Street']);
  });

  testWidgets('Home deal cards fit across one row and swipe to reveal more', (t) async {
    final opened = <int>[];
    Future<void> pumpRow(double width) => t.pumpWidget(MaterialApp(
      home: Scaffold(body: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(width: width, child: HomeDealCards(cards: [
          for (var index = 0; index < 5; index++)
            HomeDealCard(
              key: ValueKey(index),
              title: 'Deal ${index + 1}',
              counterpart: 'Test account',
              price: '\$25.00',
              status: 'In conversation',
              onDetails: () => opened.add(index),
            ),
        ])),
      )),
    ));
    Finder card(int index) => find.byKey(ValueKey(index));
    final row = find.byType(HomeDealCards);

    await pumpRow(320);
    expect(t.getRect(card(1)).right, t.getRect(row).right);
    expect(t.getTopLeft(card(2)).dy, t.getTopLeft(card(0)).dy);
    expect(card(2).hitTestable(), findsNothing);

    await t.drag(row, const Offset(-240, 0));
    await t.pumpAndSettle();
    expect(opened, isEmpty);
    await t.tap(card(2));
    expect(opened, [2]);

    await t.drag(row, const Offset(650, 0));
    await t.pumpAndSettle();
    await pumpRow(650);
    expect(t.getRect(card(3)).right, t.getRect(row).right);
    expect(card(4).hitTestable(), findsNothing);
  });

  test('shared Buyer and Seller Home rule stops at the exact purchase PIN cutoff', () {
    final selected = _offer('agreed');
    final meeting = _meeting();
    final cutoff = meeting.meetingExpiresAt!;
    expect(isHomeDealInProgress(selected, meeting,
      now: cutoff.subtract(const Duration(milliseconds: 1))), isTrue);
    expect(isHomeDealInProgress(selected, meeting, now: cutoff), isFalse);
    expect(meeting.isPastAcceptedAt(cutoff), isTrue);
    expect(isHomeDealInProgress(selected, _meeting(status: 'reschedule_proposed'),
      now: cutoff), isFalse);
    expect(isHomeDealInProgress(selected, null, now: cutoff), isTrue);
    expect(isHomeDealInProgress(_offer('agreed', status: OfferStatus.completed),
      meeting, now: cutoff), isFalse);
  });

  testWidgets('expired agreed meetup disappears from Buyer Home and opens in Past', (t) async {
    final meeting = _meeting(expiresAt: DateTime.utc(2020));
    await t.pumpWidget(MaterialApp(home: ApprovedBuyerHomePage(
      name: 'Buyer', requestTitle: '', requestPosted: false,
      onCreate: () {}, onRequestDetails: () {}, onOffers: () {},
      onRecentActivity: () {}, onWallet: () {},
      realRequests: const [], realMeetings: [meeting],
      homeOffers: [_offer('agreed')],
    )));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('home-negotiation-agreed')), findsNothing);
    expect(find.text('No upcoming meetings yet'), findsOneWidget);
    await t.pumpWidget(MaterialApp(home: ApprovedBuyerMeetingsPage(
      meetings: [meeting], onBack: () {}, loading: false, error: null,
      onReportPurchase: (_) async => true,
    )));
    await t.pumpAndSettle();
    expect(find.text('Report unconfirmed purchase'), findsNothing);
    await t.tap(find.text('Past'));
    await t.pumpAndSettle();
    expect(find.text('Report unconfirmed purchase'), findsOneWidget);
  });

  testWidgets('cancelled meeting stays out of both active Home sections', (t) async {
    await t.pumpWidget(MaterialApp(home: ApprovedBuyerHomePage(
      name: 'Buyer', requestTitle: '', requestPosted: false,
      onCreate: () {}, onRequestDetails: () {}, onOffers: () {}, onRecentActivity: () {}, onWallet: () {},
      realRequests: const [], realMeetings: [_meeting(status: 'cancelled')],
      homeOffers: [_offer('agreed')],
    )));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('home-negotiation-agreed')), findsNothing);
    expect(find.text('Accept offer and meet'), findsNothing);
    expect(find.text('No upcoming meetings yet'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
  testWidgets('only the offer the buyer replied to appears in Deals in progress', (t) async {
    Offer? opened;
    t.view.physicalSize = const Size(390, 1800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(MaterialApp(theme: ThemeData(fontFamily: 'Nunito'), home: ApprovedBuyerHomePage(
      name: 'Buyer', requestTitle: '', requestPosted: false,
      onCreate: () {}, onRequestDetails: () {}, onOffers: () {}, onRecentActivity: () {}, onWallet: () {},
      realRequests: const [], realMeetings: const [],
      homeOffers: [
        _offer('new', status: OfferStatus.submitted, buyerHasReplied: false),
        _offer('replied', status: OfferStatus.submitted),
        _offer('accepted-without-reply', buyerHasReplied: false),
        _offer('closed', status: OfferStatus.declined),
      ],
      onOpenNegotiation: (offer) => opened = offer,
    )));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('home-negotiation-new')), findsNothing);
    expect(find.byKey(const ValueKey('home-negotiation-accepted-without-reply')), findsNothing);
    expect(find.byKey(const ValueKey('home-negotiation-replied')), findsOneWidget);
    expect(find.byKey(const ValueKey('home-negotiation-closed')), findsNothing);
    expect(find.text('Accept offer and meet'), findsNothing);
    final details = find.text('View details');
    await t.ensureVisible(details);
    await t.tap(details);
    expect(opened?.id, 'replied');
    expect(opened?.conversationId, isNull);
    expect(t.takeException(), isNull);
  });
  setUpAll(() async {
    await loadHocalistTestFonts();
    if (const bool.fromEnvironment('HOCALIST_BUYER_DEAL_CAPTURE')) {
      await (FontLoader('MaterialIcons')..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    }
  });
  test('participant address wins over generic label; missing address stays safe', () {
    final view = BuyerOfferView.fromOffer(_offer('agreed'), meeting: _meeting());
    expect(view.placeLabel, '112 N Green St, Chicago, IL 60607, USA');
    expect(view.comparisonPlaceLabel, view.placeLabel);
    expect(BuyerOfferView.formatPlaceLabel(address: ' ', label: 'Business address'), 'Business address');
    expect(BuyerOfferView.formatPlaceLabel(), 'View meeting location');
  });
  test('buyer sees the agreed price until accepting the proposed price', () {
    final pending = _offer(
      'agreed',
      newerRevisionStatus: OfferRevisionStatus.proposed,
    );
    final accepted = _offer(
      'agreed',
      newerRevisionStatus: OfferRevisionStatus.accepted,
    );
    for (final agreedTerms in [false, true]) {
      expect(
        BuyerOfferView.fromOffer(pending, agreedTerms: agreedTerms).priceLabel,
        r'$650',
      );
      expect(
        BuyerOfferView.fromOffer(accepted, agreedTerms: agreedTerms).priceLabel,
        r'$900',
      );
    }
  });
  test('cards follow agreed rescheduling and ignore an unaccepted proposal', () {
    MeetingScheduleView schedule(int day, int hour, String status) => MeetingScheduleView(
      sequence: day, date: LocalDate(year: 2030, month: 11, day: day),
      startTime: LocalTime(hour: hour, minute: 0), timezoneId: 'America/Chicago',
      offsetMinutes: -360, instant: DateTime.utc(2030, 11, day, hour + 6),
      placeChoice: 'specific_place', placeLabel: 'Agreed location', latitude: 0, longitude: 1,
      proposedByUserId: 'buyer', status: status, createdAt: _now);
    final offer = _offer('agreed');
    final accepted = schedule(24, 16, 'accepted');
    final proposed = schedule(25, 17, 'proposed');
    final waiting = BuyerOfferView.fromOffer(offer, agreedTerms: true,
      meeting: _meeting(pending: proposed));
    expect(waiting.meetingLabel, contains('3:00 PM'));
    expect(waiting.availabilityLabel, waiting.meetingLabel);
    expect(waiting.meetingLabel, isNot(contains('5:00 PM')));
    final revised = BuyerOfferView.fromOffer(offer, agreedTerms: true,
      meeting: _meeting(accepted: accepted, pending: proposed),
      origin: RequestCoordinates(latitude: 0, longitude: 0));
    expect(revised.meetingLabel, contains('Nov 24'));
    expect(revised.meetingLabel, contains('4:00 PM'));
    expect(revised.availabilityLabel, revised.meetingLabel);
    expect(revised.placeLabel, 'Agreed location');
    expect(revised.distanceLabel, '~69.1 mi away');
    expect(BuyerOfferView.fromOffer(offer, meeting: _meeting(accepted: accepted)).distanceLabel, isNull);
    final otherDeal = BuyerOfferView.fromOffer(_offer('other'), meeting: _meeting(accepted: accepted));
    expect(otherDeal.meetingLabel, contains('3:00 PM'));
    expect(otherDeal.placeLabel, isNot('Agreed location'));
  });
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    for (final width in [320.0, 360.0, 390.0, 430.0]) {
      for (final scale in [1.0, 1.15, 1.3, 1.6]) {
        testWidgets('home deals and meeting fit $platform $width/$scale and keep actions scoped', (t) async {
          t.view.devicePixelRatio = 1; t.view.physicalSize = Size(width, 2400);
          addTearDown(t.view.resetPhysicalSize); addTearDown(t.view.resetDevicePixelRatio);
          String? opened, mapped, called, messaged, meetingOpened;
          await t.pumpWidget(MaterialApp(theme: ThemeData(platform: platform, fontFamily: 'Nunito'),
            home: MediaQuery(data: MediaQueryData(size: Size(width, 2400), textScaler: TextScaler.linear(scale)),
              child: RepaintBoundary(key: const Key('home-deals-proof'), child: ApprovedBuyerHomePage(
                name: 'Alex', requestTitle: 'iPad', requestPosted: false,
                onCreate: () {}, onRequestDetails: () {}, onOffers: () {}, onRecentActivity: () {}, onWallet: () {},
                realRequests: const [], realMeetings: [_meeting()],
                homeOffers: [
                  _offer('negotiating', newerRevisionStatus: OfferRevisionStatus.proposed),
                  _offer('agreed', newerRevisionStatus: OfferRevisionStatus.proposed),
                ],
                loadDealSeller: (_) => SynchronousFuture(const BuyerDealSeller(verified: true, rating: 4.9, reviewCount: 128, sales: 42)),
                onOpenNegotiation: (o) => opened = o.id, onOpenMeeting: (m) => meetingOpened = m.meetingId,
                onMeetingDirections: (m) => mapped = m.meetingId,
                onMeetingCall: (m) => called = m.meetingId,
                onMeetingMessage: (m) => messaged = m.meetingId,
              )))));
          await t.pumpAndSettle();
          expect(t.takeException(), isNull);
          expect(find.text('Deals in progress'), findsOneWidget);
          expect(find.text('112 N Green St, Chicago, IL 60607, USA'), findsOneWidget);
          expect(find.byKey(const ValueKey('buyer-upcoming-meetup-message')), findsNothing);
          final sectionLinks = t.widgetList<Text>(find.text('View all')).toList();
          expect(sectionLinks.length, greaterThanOrEqualTo(3));
          for (final link in sectionLinks.skip(1)) {
            expect(link.style, sectionLinks.first.style,
              reason: 'All Home section links must use the same approved typography.');
          }
          expect(find.text('Accept offer and meet'), findsNothing);
          expect(find.byKey(const ValueKey('home-negotiation-agreed')), findsOneWidget);
          expect(find.text(r'$900'), findsNothing);
          final negotiation = find.byKey(const ValueKey('home-negotiation-negotiating'));
          final details = find.descendant(of: negotiation, matching: find.text('View details'));
          await t.ensureVisible(details);
          await t.tap(details);
          expect(opened, 'negotiating');
          final photo = find.byKey(const ValueKey('upcoming-meeting-photo-meeting'));
          await t.ensureVisible(photo);
          await t.tapAt(t.getCenter(photo));
          await t.pumpAndSettle();
          expect(meetingOpened, 'meeting');
          expect(messaged, isNull);
          expect(mapped, isNull); expect(called, isNull);
          expect(t.takeException(), isNull);
          if (const bool.fromEnvironment('HOCALIST_BUYER_DEAL_CAPTURE')) {
            if (platform == TargetPlatform.android && scale == 1) {
              await t.ensureVisible(find.text('Deals in progress'));
              await t.pumpAndSettle();
              await writeProofImage(t, find.byKey(const Key('home-deals-proof')), 'buyer-home-deals-${width.toInt()}.png');
            }
          }
        });
      }
    }
  }
}
