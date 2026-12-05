import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../components/hocalist_motion.dart';
import '../../theme/buyer_ui_foundation.dart';
import '../support/support_email.dart';

Future<void> showLegalPrivacy(
  BuildContext context, {
  VoidCallback? onAccountData,
}) async {
  final policies = DefaultAssetBundle.of(
    context,
  ).loadString('public-web/app/legal/policies.json');
  final openAccountData = await showModalBottomSheet<bool>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    sheetAnimationStyle: HocalistMotion.sheetStyle(context),
    builder: (_) => _LegalPrivacySheet(
      policies: policies,
      hasAccountData: onAccountData != null,
    ),
  );
  if (openAccountData == true && context.mounted) onAccountData?.call();
}

class _LegalPrivacySheet extends StatefulWidget {
  const _LegalPrivacySheet({
    required this.policies,
    required this.hasAccountData,
  });

  final Future<String> policies;
  final bool hasAccountData;

  @override
  State<_LegalPrivacySheet> createState() => _LegalPrivacySheetState();
}

class _LegalPrivacySheetState extends State<_LegalPrivacySheet> {
  late final _policies = widget.policies.then(
    (content) => (jsonDecode(content) as List).cast<Map<String, dynamic>>(),
  );
  Map<String, dynamic>? _selected;

  @override
  Widget build(BuildContext context) {
    final selected = _selected;
    final type = Theme.of(context).textTheme;
    return BuyerModalSheet(
      key: ValueKey(selected?['slug']),
      title: selected?['title'] as String? ?? 'Legal & Privacy',
      subtitle: selected == null ? null : 'Version ${selected['version']}',
      icon: Icons.policy_outlined,
      onClose: () => Navigator.of(context).pop(),
      child: SelectionArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (selected == null)
              FutureBuilder<List<Map<String, dynamic>>>(
                future: _policies,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return const Text(
                      'Policies couldn’t be loaded. Visit hocalist.com/legal for the current policies.',
                    );
                  }
                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  return Column(
                    children: [
                      for (final policy in snapshot.requireData)
                        ListTile(
                          key: ValueKey('legal-${policy['slug']}'),
                          title: Text(policy['title'] as String),
                          subtitle: Text(policy['lead'] as String),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => setState(() => _selected = policy),
                        ),
                    ],
                  );
                },
              )
            else ...[
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => setState(() => _selected = null),
                  icon: const Icon(Icons.arrow_back),
                  label: const Text('All policies'),
                ),
              ),
              Text(selected['lead'] as String, style: type.bodyLarge),
              for (final section
                  in (selected['sections'] as List)
                      .cast<Map<String, dynamic>>()) ...[
                const SizedBox(height: 16),
                Semantics(
                  header: true,
                  child: Text(
                    section['title'] as String,
                    style: type.titleMedium,
                  ),
                ),
                for (final paragraph in (section['body'] as List).cast<String>())
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(paragraph, style: type.bodyMedium),
                  ),
              ],
              if (selected['slug'] == 'account-data' &&
                  widget.hasAccountData) ...[
                const SizedBox(height: 16),
                BuyerPrimaryButton(
                  label: 'Open account data & deletion',
                  onPressed: () => Navigator.of(context).pop(true),
                ),
              ],
              if (selected['support'] case final List topics) ...[
                const SizedBox(height: 16),
                Text('Email us', style: type.titleMedium),
                SupportEmailLinks(
                  topicIds: topics.cast<String>(),
                  includeDeletion: selected['slug'] == 'account-data',
                  includeImageRemoval: selected['slug'] == 'community-safety',
                ),
              ],
            ],
            if (selected == null)
              TextButton.icon(
                onPressed: () => showSupportEmail(context),
                icon: const Icon(Icons.mail_outline),
                label: const Text('Email us'),
              ),
          ],
        ),
      ),
    );
  }
}
