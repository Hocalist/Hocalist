import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hocalist/features/updates/android_update_notice.dart';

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

  testWidgets('the inbox opens release notes and the download action', (tester) async {
    final release = AndroidUpdateRelease.parse({
      ...manifest,
      'notes': ['Move the account switch to More.', '', null, 'Update seller store.'],
    }, 4041)!;
    var read = false;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: AndroidUpdateInboxScope(
      release: release,
      unread: true,
      markRead: () async { read = true; },
      child: const AndroidUpdateInboxNotice(),
    ))));
    expect(find.text('Hocalist update available'), findsOneWidget);
    await tester.tap(find.byKey(const Key('androidUpdateInboxNotice')));
    await tester.pumpAndSettle();
    expect(read, true);
    expect(find.text('• Move the account switch to More.'), findsOneWidget);
    expect(find.text('• Update seller store.'), findsOneWidget);
    expect(find.text('Download update'), findsOneWidget);
  });
}
