import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hocalist/features/support/support_email.dart';

void main() {
  testWidgets('Support drafts use the exact Gmail routing subjects', (
    tester,
  ) async {
    const channel = MethodChannel('plugins.flutter.io/url_launcher');
    final sentToComposer = <Uri>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'launch');
      sentToComposer.add(Uri.parse(call.arguments['url'] as String));
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final contacts = await tester.runAsync(
      () => rootBundle.loadString('public-web/app/support/contacts.json'),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DefaultAssetBundle(
            bundle: _ContactBundle(contacts!),
            child: const SingleChildScrollView(
              child: SupportEmailLinks(
                includeDeletion: true,
                includeImageRemoval: true,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    const expected = {
      'Billing Support': 'Hocalist Billing Support',
      'Data Support': 'Hocalist Data Support',
      'Privacy Support': 'Hocalist Privacy Support',
      'General Support': 'Hocalist General Support',
      'Safety Support': 'Hocalist Safety Support',
      'Copyright & Legal Notices': 'Hocalist Copyright and Legal Notices',
      'Request account deletion': 'Hocalist Data Support',
      'Request removal of an intimate image': 'Hocalist Safety Support',
    };
    for (final route in expected.entries) {
      final button = find.text(route.key);
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(sentToComposer.last.scheme, 'mailto');
      expect(sentToComposer.last.path, 'support@hocalist.com');
      expect(sentToComposer.last.queryParameters['subject'], route.value);
    }
    expect(sentToComposer, hasLength(expected.length));
    expect(
      sentToComposer[6].queryParameters['body'],
      contains('Hocalist account email'),
    );
    expect(
      sentToComposer[7].queryParameters['body'],
      contains('Where Hocalist can find it'),
    );
  });
}

class _ContactBundle extends CachingAssetBundle {
  _ContactBundle(this.contacts);

  final String contacts;

  @override
  Future<ByteData> load(String key) => rootBundle.load(key);

  @override
  Future<String> loadString(String key, {bool cache = true}) =>
      SynchronousFuture(contacts);
}
