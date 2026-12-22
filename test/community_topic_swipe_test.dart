import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hocalist/features/community/community_feed_page.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;

import 'phase2/accounts/support/supabase_http_backend.dart';

void main() {
  testWidgets(
    'Feed swipes by topic and photo swipes stay in the gallery',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 744);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      final pixel = base64Encode(img.encodePng(img.Image(width: 8, height: 8)));
      final posts = [
        _post('a', 'Avery', 'Meet in daylight', 'meetup_tip', photos: 2),
        _post('b', 'Jordan', 'Check the chair', 'buying_advice'),
        _post('c', 'Avery', 'Another Avery tip', 'meetup_tip'),
        _post('d', 'Sam', 'Pick a public spot', 'meetup_tip'),
      ];
      final client = (await tester.runAsync(() async {
        // The Supabase client starts its JSON worker on the real event loop.
        return buildSyntheticSupabaseClient(
          MockClient((request) async {
            final result = switch (request.url.pathSegments.last) {
              'community_feed_at' => posts,
              'community_photo_index_at' => pixel,
              _ => throw StateError('Unexpected request: ${request.url.path}'),
            };
            return http.Response(
              jsonEncode(result),
              200,
              headers: {'content-type': 'application/json'},
              request: request,
            );
          }),
        );
      }))!;
      addTearDown(() => tester.runAsync(client.dispose));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CommunityFeedPage(client: client, sellerMode: false),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final photoGallery = find.byType(PageView).first;
      expect(find.text('Meet in daylight'), findsOneWidget);
      if (const bool.fromEnvironment('HOCALIST_COMMUNITY_REDESIGN')) {
        expect(find.widgetWithText(FilledButton, 'New post'), findsOneWidget);
        for (final id in ['a', 'b']) {
          final card = tester.widget<Container>(
            find.byWidgetPredicate(
              (widget) => widget is Container && widget.key == ValueKey(id),
            ),
          );
          expect((card.decoration! as BoxDecoration).color, Colors.white);
        }
      }
      expect(find.text('1 of 2'), findsOneWidget);
      await tester.drag(photoGallery, const Offset(-260, 0));
      await tester.pumpAndSettle();
      expect(find.text('2 of 2'), findsOneWidget);
      expect(find.text('Meet in daylight'), findsOneWidget);

      double topicHeight(String headline) => tester
          .getSize(
            find
                .ancestor(
                  of: find.text(headline).first,
                  matching: find.byType(AnimatedSize),
                )
                .first,
          )
          .height;
      double topicOpacity(String headline) => tester
          .widget<FadeTransition>(
            find
                .ancestor(
                  of: find.text(headline).first,
                  matching: find.byType(FadeTransition),
                )
                .first,
          )
          .opacity
          .value;
      void expectCrossfade(String outgoing, String incoming) {
        expect(topicOpacity(outgoing), inExclusiveRange(0, 1));
        expect(topicOpacity(incoming), inExclusiveRange(0, 1));
        final outgoingControls = find.ancestor(
          of: find.text(outgoing).first,
          matching: find.byWidgetPredicate(
            (widget) => widget is IgnorePointer && widget.ignoring,
          ),
        );
        expect(outgoingControls, findsWidgets);
      }

      final photoHeight = topicHeight('Meet in daylight');
      await tester.drag(find.text('Meet in daylight'), const Offset(-150, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 160));
      expectCrossfade('Meet in daylight', 'Pick a public spot');
      final midwayToText = topicHeight('Pick a public spot');
      await tester.pumpAndSettle();
      final textHeight = topicHeight('Pick a public spot');
      expect(midwayToText, inExclusiveRange(textHeight, photoHeight));
      expect(find.text('Meet in daylight'), findsNothing);
      expect(find.text('Pick a public spot').first, findsOneWidget);
      expect(find.text('Check the chair'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Pick a public spot').first).dy,
        lessThan(tester.getTopLeft(find.text('Check the chair')).dy),
      );

      await tester.drag(
        find.text('Pick a public spot').first,
        const Offset(150, 0),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 160));
      expectCrossfade('Pick a public spot', 'Meet in daylight');
      expect(
        topicHeight('Meet in daylight'),
        inExclusiveRange(textHeight, photoHeight),
      );
      await tester.pumpAndSettle();
      expect(find.text('Meet in daylight'), findsOneWidget);
      await tester.tap(find.byTooltip('Next post about meetup tip').first);
      await tester.pumpAndSettle();
      expect(find.text('Meet in daylight'), findsNothing);
      expect(tester.takeException(), isNull);
      tester.view.physicalSize = const Size(320, 680);
      await tester.pumpAndSettle();
      expect(find.text('New post'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
    skip: !const bool.fromEnvironment('HOCALIST_COMMUNITY_TOPIC_SWIPE'),
  );
  testWidgets(
    'A topic swipe skips seen posts and removes the revealed vertical copy',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 500);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final posts = [
        _post('own', 'Avery', 'Already seen in Feed', 'meetup_tip')
          ..['is_author'] = true,
        _post('anchor', 'Blake', 'Second meetup tip', 'meetup_tip'),
        _post('gap', 'Cameron', 'Different topic', 'buying_advice', photos: 2),
        _post('unseen', 'Drew', 'Seen through a swipe', 'meetup_tip'),
        _post('end', 'Ellis', 'End of mixed Feed', 'selling_tip'),
      ];
      final pixel = base64Encode(img.encodePng(img.Image(width: 8, height: 8)));
      final client = (await tester.runAsync(
        () async => buildSyntheticSupabaseClient(
          MockClient(
            (request) async => http.Response(
              jsonEncode(
                request.url.pathSegments.last == 'community_feed_at'
                    ? posts
                    : pixel,
              ),
              200,
              headers: {'content-type': 'application/json'},
              request: request,
            ),
          ),
        ),
      ))!;
      addTearDown(() => tester.runAsync(client.dispose));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CommunityFeedPage(client: client, sellerMode: false),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Already seen in Feed').hitTestable(), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Second meetup tip').hitTestable(),
        130,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.drag(find.text('Second meetup tip'), const Offset(-160, 0));
      await tester.pumpAndSettle();
      expect(find.text('Seen through a swipe').hitTestable(), findsOneWidget);
      expect(find.text('Second meetup tip'), findsNothing);
      await tester.drag(
        find.text('Seen through a swipe'),
        const Offset(160, 0),
      );
      await tester.pumpAndSettle();
      expect(find.text('Second meetup tip').hitTestable(), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('End of mixed Feed').hitTestable(),
        170,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Seen through a swipe'), findsNothing);
      await tester.scrollUntilVisible(
        find.text('Second meetup tip').hitTestable(),
        -170,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Second meetup tip').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
    skip: !const bool.fromEnvironment('HOCALIST_COMMUNITY_UNIQUE_FEED'),
  );
}

Map<String, Object> _post(
  String id,
  String author,
  String headline,
  String topic, {
  int photos = 0,
}) => {
  'id': id,
  'author_name': author,
  'headline': headline,
  'body': 'Community advice for a smoother purchase.',
  'topic': topic,
  'created_at': '2026-12-20T12:30:00Z',
  'likes': 0,
  'replies': 0,
  'photo_count': photos,
};
