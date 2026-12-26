import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hocalist/features/updates/android_update_notice.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final hash = List.filled(64, 'a').join();
  final manifest = {'build': 4042, 'bytes': 118980837, 'sha256': hash};

  test('offers a newer release and preserves the upload metadata', () {
    final release = AndroidUpdateRelease.parse(manifest, 4041);
    expect(release?.build, 4042);
    expect(release?.bytes, 118980837);
    expect(release?.sha256, hash);
    expect(AndroidUpdateRelease.parse(manifest, 4042), isNull);
    expect(AndroidUpdateRelease.parse(manifest, 4043), isNull);
  });

  test('ignores invalid release metadata', () {
    expect(AndroidUpdateRelease.parse(null, 4041), isNull);
    expect(
      AndroidUpdateRelease.parse({...manifest, 'build': '4042'}, 4041),
      isNull,
    );
    expect(AndroidUpdateRelease.parse({...manifest, 'bytes': 0}, 4041), isNull);
    expect(
      AndroidUpdateRelease.parse({...manifest, 'bytes': 250000001}, 4041),
      isNull,
    );
    expect(
      AndroidUpdateRelease.parse({...manifest, 'sha256': 'wrong'}, 4041),
      isNull,
    );
  });

  testWidgets('all sections scroll while the title and actions stay fixed', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final sections = {
      for (var group = 1; group <= 13; group++)
        'Section $group': [
          for (var item = 1; item <= 14; item++) 'Change $group.$item',
        ],
    };
    final release = AndroidUpdateRelease.parse({
      ...manifest,
      'sections': sections,
      'notes': ['Legacy summary'],
    }, 4041)!;
    expect(release.sections, sections);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AndroidUpdateInboxScope(
            release: release,
            unread: true,
            markRead: () async {},
            child: const AndroidUpdateInboxNotice(),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('androidUpdateInboxNotice')));
    await tester.pumpAndSettle();

    final title = find.text('Update available');
    final download = find.text('Download update');
    final header = tester.getCenter(title);
    final action = tester.getCenter(download);
    expect(find.text('Scroll for more'), findsOneWidget);
    expect(find.text('• Legacy summary'), findsNothing);
    expect(find.text('• Change 1.1'), findsOneWidget);
    final scroll = tester
        .state<ScrollableState>(find.byType(Scrollable))
        .position;
    scroll.jumpTo(scroll.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(find.text('• Change 13.14').hitTestable(), findsOneWidget);
    expect(find.text('Scroll for more'), findsNothing);
    expect(tester.getCenter(title), header);
    expect(tester.getCenter(download), action);
    expect(download.hitTestable(), findsOneWidget);
    await tester.tap(find.text('Later'));
    await tester.pumpAndSettle();
    expect(title, findsNothing);
  });

  test('older manifests retain all valid notes', () {
    final notes = List.generate(18, (i) => 'Change $i');
    final release = AndroidUpdateRelease.parse({
      ...manifest,
      'notes': notes,
    }, 4041);
    expect(release?.notes, notes);
  });

  testWidgets('the inbox opens release notes and the download action', (
    tester,
  ) async {
    final release = AndroidUpdateRelease.parse({
      ...manifest,
      'notes': [
        'Move the account switch to More.',
        '',
        null,
        'Update seller store.',
      ],
    }, 4041)!;
    var read = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AndroidUpdateInboxScope(
            release: release,
            unread: true,
            markRead: () async {
              read = true;
            },
            child: const AndroidUpdateInboxNotice(),
          ),
        ),
      ),
    );
    expect(find.text('Hocalist update available'), findsOneWidget);
    await tester.tap(find.byKey(const Key('androidUpdateInboxNotice')));
    await tester.pumpAndSettle();
    expect(read, true);
    expect(find.text('• Move the account switch to More.'), findsOneWidget);
    expect(find.text('• Update seller store.'), findsOneWidget);
    expect(find.text('Download update'), findsOneWidget);
  });

  testWidgets(
    'startup update waits for the active shell and requires a choice',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      const channel = MethodChannel('hocalist/website_updates');
      final calls = <String>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        return call.method == 'download';
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      final release = AndroidUpdateRelease.parse(manifest, 4041)!;

      Future<void> shell(String name, {required bool ready}) async {
        final navigator = GlobalKey<NavigatorState>();
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey(name),
            navigatorKey: navigator,
            builder: (context, child) => AndroidUpdateNotice(
              navigatorKey: navigator,
              showStartupPrompt: ready,
              loadRelease: () async => release,
              child: child!,
            ),
            home: Scaffold(body: Text(name)),
          ),
        );
        await tester.pumpAndSettle();
      }

      await shell('Restoring account', ready: false);
      expect(find.text('Update available'), findsNothing);
      await shell('Seller Home', ready: true);
      expect(find.text('Update available'), findsOneWidget);

      await tester.tapAt(const Offset(5, 5));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Update available'), findsOneWidget);

      await tester.tap(find.text('Download update'));
      await tester.pumpAndSettle();
      expect(calls, ['download', 'install']);
      expect(find.text('Install update'), findsOneWidget);

      await tester.tap(find.text('Later'));
      await tester.pumpAndSettle();
      expect(find.text('Update available'), findsNothing);
      await shell('Replacement Home', ready: true);
      expect(find.text('Update available'), findsNothing);
    },
  );
}
