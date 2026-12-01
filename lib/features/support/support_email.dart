import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../components/hocalist_motion.dart';
import '../../theme/buyer_ui_foundation.dart';

const _contactsPath = 'public-web/app/support/contacts.json';

Future<void> showSupportEmail(
  BuildContext context, {
  String? listingReference,
}) {
  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    sheetAnimationStyle: HocalistMotion.sheetStyle(context),
    builder: (context) => BuyerModalSheet(
      title: listingReference == null ? 'Email us' : 'Report listing',
      subtitle: listingReference == null
          ? 'Choose a topic to open an email draft.'
          : 'Tell Hocalist what concerned you about this listing.',
      icon: Icons.mail_outline,
      onClose: () => Navigator.of(context).pop(),
      child: SupportEmailLinks(
        topicIds: listingReference == null ? null : const ['safety'],
        includeImageRemoval: listingReference == null,
        listingReference: listingReference,
      ),
    ),
  );
}

class SupportEmailLinks extends StatefulWidget {
  const SupportEmailLinks({
    super.key,
    this.topicIds,
    this.includeDeletion = false,
    this.includeImageRemoval = false,
    this.listingReference,
  });

  final List<String>? topicIds;
  final bool includeDeletion;
  final bool includeImageRemoval;
  final String? listingReference;

  @override
  State<SupportEmailLinks> createState() => _SupportEmailLinksState();
}

class _SupportEmailLinksState extends State<SupportEmailLinks> {
  AssetBundle? _bundle;
  Future<Map<String, dynamic>>? _contacts;
  bool _showEmailError = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bundle = DefaultAssetBundle.of(context);
    if (bundle == _bundle) return;
    _bundle = bundle;
    _contacts = bundle
        .loadString(_contactsPath)
        .then((source) => jsonDecode(source) as Map<String, dynamic>);
  }

  Future<void> _openEmail(String email, String subject, {String? body}) async {
    final query = [
      'subject=${Uri.encodeComponent(subject)}',
      if (body != null) 'body=${Uri.encodeComponent(body)}',
    ].join('&');
    final uri = Uri(scheme: 'mailto', path: email, query: query);
    var opened = false;
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on PlatformException {
      // Some devices do not have an email app registered.
    }
    if (mounted) setState(() => _showEmailError = !opened);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _contacts,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Text('Visit hocalist.com/support for contact options.');
        }
        if (!snapshot.hasData) {
          return const LinearProgressIndicator();
        }
        final contacts = snapshot.requireData;
        final email = contacts['email'] as String;
        final topics = (contacts['topics'] as List)
            .cast<Map<String, dynamic>>();
        final actions = contacts['actions'] as Map<String, dynamic>;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final topic in topics)
              if (widget.topicIds?.contains(topic['id']) ?? true)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(topic['title'] as String),
                  subtitle: Text(topic['description'] as String),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _openEmail(
                    email,
                    topic['subject'] as String,
                    body: widget.listingReference == null
                        ? null
                        : 'Listing reference: ${widget.listingReference}\n\nWhat happened?\n',
                  ),
                ),
            for (final actionId in [
              if (widget.includeDeletion) 'deletion',
              if (widget.includeImageRemoval) 'intimateImage',
            ])
              _actionTile(
                email,
                topics,
                actions[actionId] as Map<String, dynamic>,
              ),
            if (_showEmailError)
              const Text(
                'Couldn’t open an email app. Set up an email app and try again.',
              ),
          ],
        );
      },
    );
  }

  Widget _actionTile(
    String email,
    List<Map<String, dynamic>> topics,
    Map<String, dynamic> action,
  ) {
    final topic = topics.firstWhere((topic) => topic['id'] == action['topic']);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(action['title'] as String),
      subtitle: action['topic'] == 'safety'
          ? const Text(
              'Share where it appears. Leave the image out of your email.',
            )
          : null,
      trailing: const Icon(Icons.chevron_right),
      onTap: () => _openEmail(
        email,
        topic['subject'] as String,
        body: action['body'] as String,
      ),
    );
  }
}
