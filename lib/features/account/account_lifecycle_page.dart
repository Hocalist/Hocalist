/// Account data & deletion screen: consent records, own-data export and a
/// deletion REQUEST.
///
/// The screen never performs a deletion and never claims one happened. It
/// shows the recorded status and financial/safety holds the server reports.
/// Scope is Hocalist account records; provider sign-in identity removal is
/// handled separately by the account lifecycle service.
library;

import '../../components/pull_refresh.dart';

import 'package:hocalist/theme/adaptive_palette.dart';

import 'dart:convert';

import 'package:flutter/material.dart';
import '../../components/account_role_components.dart';
import '../../components/hocalist_section_intro.dart';

import '../../data/phase2/accounts/account_lifecycle_backend.dart';
import '../../theme/buyer_ui_foundation.dart';
import '../approved/approved_replica_metrics.dart';
import '../../data/phase2/accounts/verified_account_deletion.dart';
import '../../data/phase2/providers/provider_runtime.dart'
    show providerRequestId;
import '../support/support_email.dart';
import 'deletion_review_sheet.dart';

class AccountLifecyclePage extends StatefulWidget {
  const AccountLifecyclePage({
    required this.onBack,
    this.seller = false,
    this.backend,
    this.deletionActions,
    this.isSessionCurrent,
    this.newOperationKey,
    super.key,
  });

  final VoidCallback onBack;
  final bool seller;

  /// Null keeps the honest unavailable state.
  final AccountLifecycleBackend? backend;
  final AccountDeletionActions? deletionActions;

  final bool Function()? isSessionCurrent;

  /// Test seam for stable operation keys.
  final String Function()? newOperationKey;

  @override
  State<AccountLifecyclePage> createState() => _AccountLifecyclePageState();
}

class _AccountLifecyclePageState extends State<AccountLifecyclePage> {
  AccountLifecycleStatusView? _status;
  AccountExportDocument? _document;
  bool _busy = false;
  String? _error;
  String? _message;
  String? _deleteError;
  int _generation = 0;
  String? _exportKey;
  String? _consentKey;
  String? _consentDocument;
  String? _deletionKey;

  String _newKey() => widget.newOperationKey?.call() ?? UniqueKey().toString();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _generation++;
    super.dispose();
  }

  Future<void> _load() async {
    final backend = widget.backend;
    if (backend == null) return;
    final run = ++_generation;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final status = await backend.loadStatus();
      if (!mounted || run != _generation) return;
      setState(() => _status = status);
    } catch (_) {
      if (!mounted || run != _generation) return;
      setState(() => _error = 'Account lifecycle status could not be loaded.');
    } finally {
      if (mounted && run == _generation) setState(() => _busy = false);
    }
  }

  Future<void> _accept(ConsentDocumentView document) async {
    final backend = widget.backend;
    if (backend == null || _busy) return;
    if (_consentDocument != document.id) {
      _consentDocument = document.id;
      _consentKey = _newKey();
    }
    setState(() {
      _busy = true;
      _message = null;
      _error = null;
    });
    try {
      await backend.recordConsent(
        documentId: document.id,
        version: document.version,
        operationKey: _consentKey!,
      );
      if (!mounted) return;
      setState(() {
        _consentDocument = null;
        _consentKey = null;
        _message = 'Consent recorded for ${document.label}.';
      });
      await _load();
    } on AccountLifecycleConflictException {
      if (!mounted) return;
      await _load();
      if (!mounted) return;
      setState(() {
        _consentDocument = null;
        _consentKey = null;
        _error =
            'The consent version changed. Please review the current version.';
      });
    } on AccountLifecycleUnavailableException catch (failure) {
      if (!mounted) return;
      setState(() {
        _error = failure.message;
        if (!failure.outcomeUncertain) {
          _consentDocument = null;
          _consentKey = null;
        }
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _requestExport() async {
    final backend = widget.backend;
    if (backend == null || _busy) return;
    _exportKey ??= _newKey();
    setState(() {
      _busy = true;
      _message = null;
      _error = null;
    });
    try {
      await backend.requestExport(operationKey: _exportKey!);
      if (!mounted) return;
      setState(() {
        _exportKey = null;
        _message = 'Export ready. Open it below any time.';
      });
      await _load();
    } on AccountLifecycleUnavailableException catch (failure) {
      if (!mounted) return;
      setState(() {
        _error = failure.message;
        if (!failure.outcomeUncertain) _exportKey = null;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openExport(AccountExportView export) async {
    final backend = widget.backend;
    if (backend == null || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final document = await backend.readExport(requestId: export.requestId);
      if (!mounted) return;
      setState(() => _document = document);
    } on AccountLifecycleUnavailableException catch (failure) {
      if (!mounted) return;
      setState(() => _error = failure.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _requestDeletion() async {
    final actions = widget.deletionActions;
    final isCurrent = widget.isSessionCurrent;
    if (actions == null || isCurrent == null || !isCurrent() || _busy) return;
    _deletionKey ??= widget.newOperationKey?.call() ?? providerRequestId();
    final stopped = await showDeletionReview(
      context,
      actions: actions,
      operationKey: _deletionKey!,
      sessionCurrent: isCurrent,
    );
    if (!mounted || stopped == null) return;
    setState(() {
      if (stopped) _deletionKey = null;
      _message = stopped
          ? 'Deletion request recorded. Future renewals are stopped.'
          : 'Deletion is on hold while we verify that renewals have stopped.';
    });
    await _load();
  }

  Future<void> _cancelDeletion(AccountDeletionView deletion) async {
    final backend = widget.backend;
    if (backend == null || _busy) return;
    setState(() {
      _busy = true;
      _deleteError = null;
      _message = null;
    });
    try {
      await backend.cancelDeletion(
        requestId: deletion.requestId,
        expectedRevision: deletion.revision,
        operationKey: _newKey(),
      );
      if (!mounted) return;
      setState(
        () => _message =
            'Deletion request canceled. If your subscription renewal was stopped, check Plans & credits to manage it.',
      );
      await _load();
    } on AccountLifecycleConflictException {
      if (!mounted) return;
      await _load();
      if (!mounted) return;
      setState(() => _deleteError = 'The request changed. Please try again.');
    } on AccountLifecycleUnavailableException catch (failure) {
      if (!mounted) return;
      setState(() => _deleteError = failure.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PullRefreshAction(
    onRefresh: _busy ? null : _load,
    child: _buildContent(context),
  );

  Widget _buildContent(BuildContext context) {
    final backend = widget.backend;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: double.infinity),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: [
                BuyerNestedHeader(
                  title: 'Account data & deletion',
                  subtitle: 'Consent records, your export and deletion.',
                  backKey: const ValueKey('lifecycle-back'),
                  onBack: widget.onBack,
                ),
                const SizedBox(height: 16),
                if (_busy) const BuyerProgressStrip(label: 'Updating…'),
                if (_error != null) ...[
                  _LifecycleNote(
                    seller: widget.seller,
                    key: const ValueKey('lifecycle-error'),
                    text: _error!,
                    tone: BuyerNoticeTone.error,
                    actionLabel: 'Retry',
                    onAction: _load,
                  ),
                ],
                if (_message != null)
                  _LifecycleNote(
                    seller: widget.seller,
                    key: const ValueKey('lifecycle-message'),
                    text: _message!,
                    tone: BuyerNoticeTone.success,
                  ),
                if (backend == null)
                  _LifecycleNote(
                    seller: widget.seller,
                    key: ValueKey('lifecycle-unavailable'),
                    text:
                        'Consent records, data export and deletion requests '
                        'are not available in this build yet.',
                  )
                else
                  ..._sections(context),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _sections(BuildContext context) {
    final status = _status;
    if (status == null) return const <Widget>[];
    final deletion = status.openDeletion;
    final automaticAfter = deletion?.automaticAfter?.toLocal();
    final localizations = MaterialLocalizations.of(context);
    final renewalPending =
        status.openDeletion?.holds.any(
          (hold) => hold.kind == 'renewals_pending',
        ) ??
        false;
    return [
      _LifecycleSection(
        title: 'Consent records',
        icon: Icons.fact_check_outlined,
        children: [
          if (status.documents.isEmpty)
            const Text(
              'No consent documents are configured yet.',
              key: ValueKey('lifecycle-consent-empty'),
            )
          else
            for (final document in status.documents) ...[
              Text(
                '${document.label} · ${document.version}',
                key: ValueKey('lifecycle-consent-${document.id}'),
              ),
              const SizedBox(height: 6),
              if (document.isAcceptedBy(status.acceptedConsents))
                const Align(
                  alignment: Alignment.centerLeft,
                  child: BuyerStatusChip(
                    label: 'Accepted',
                    key: ValueKey('lifecycle-consent-accepted'),
                    icon: Icons.check_circle_rounded,
                    tone: BuyerNoticeTone.success,
                  ),
                )
              else
                SizedBox(
                  width: 138,
                  child: BuyerSecondaryButton(
                    key: ValueKey('lifecycle-accept-${document.id}'),
                    compact: true,
                    label: 'Accept',
                    onPressed: _busy ? null : () => _accept(document),
                  ),
                ),
              const SizedBox(height: 10),
            ],
        ],
      ),
      _LifecycleSection(
        title: 'Your data export',
        icon: Icons.download_outlined,
        children: [
          Text(
            status.latestExport == null
                ? 'No export has been generated yet.'
                : 'Latest export: ${status.latestExport!.status} '
                      '· requested ${status.latestExport!.requestedAt.toLocal()}',
            key: const ValueKey('lifecycle-export-status'),
            style: TextStyle(
              fontSize: 12.5,
              color: HocalistPalette.text(context, BuyerUiTokens.muted),
            ),
          ),
          const SizedBox(height: 10),
          AccountActionButton(
            seller: widget.seller,
            key: const ValueKey('lifecycle-export-request'),
            label: _busy ? 'Preparing...' : 'Request my data export',
            onPressed: _busy ? null : _requestExport,
          ),
          if (status.latestExport?.isReady ?? false) ...[
            const SizedBox(height: 8),
            BuyerSecondaryButton(
              key: const ValueKey('lifecycle-export-open'),
              compact: true,
              label: 'Open latest export',
              onPressed: _busy ? null : () => _openExport(status.latestExport!),
            ),
          ],
          if (_document != null) ...[
            const SizedBox(height: 8),
            Container(
              key: const ValueKey('lifecycle-export-document'),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: HocalistPalette.surface(
                  context,
                  BuyerUiTokens.softSurface,
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: SelectableText(
                const JsonEncoder().convert(_document!.payload),
                style: const TextStyle(fontSize: 11, fontFamily: 'monospace'),
              ),
            ),
          ],
        ],
      ),
      _LifecycleSection(
        title: 'Delete account',
        icon: Icons.person_remove_outlined,
        children: [
          const Text(
            'Request deletion of your Hocalist account records. Sign-in identity '
            'removal is handled separately. Financial or safety holds pause '
            'the request until they clear.',
            key: ValueKey('lifecycle-deletion-scope'),
            style: TextStyle(fontSize: 12.5, height: 1.4),
          ),
          const SizedBox(height: 10),
          if (status.openDeletion == null || renewalPending)
            BuyerPrimaryButton(
              key: const ValueKey('lifecycle-delete-request'),
              label: renewalPending
                  ? 'Retry renewal check'
                  : 'Review account deletion',
              onPressed:
                  _busy ||
                      widget.deletionActions == null ||
                      widget.isSessionCurrent == null
                  ? null
                  : _requestDeletion,
            ),
          if (widget.deletionActions == null)
            TextButton(
              onPressed: () => showSupportEmail(context),
              child: const Text('Contact Data Support'),
            ),
          if (deletion != null) ...[
            Text(
              automaticAfter == null
                  ? 'Deletion request: ${deletion.status}'
                        ' · recorded ${deletion.requestedAt.toLocal()}'
                  : deletion.cancelable
                  ? 'Deletion scheduled'
                  : 'Cancellation window closed',
              key: const ValueKey('lifecycle-deletion-status'),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            if (automaticAfter != null)
              Text(
                deletion.cancelable
                    ? 'You can cancel until ${localizations.formatMediumDate(automaticAfter)}'
                          ' at ${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(automaticAfter))}.'
                    : 'Deletion proceeds automatically once any account holds are resolved.',
              ),
            for (final hold in deletion.holds)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  switch (hold.kind) {
                    'renewals_pending' =>
                      'We’re verifying that future renewals have stopped.',
                    'withdrawal_processing' =>
                      'A payout is still processing. Your payout remains open.',
                    'earned_rewards' =>
                      'Earned rewards are held for settlement or review.',
                    'remaining_credits' =>
                      'Remaining HocaCredits are held for review.',
                    'active_meetups' => 'You still have an active meetup.',
                    _ =>
                      'An account restriction or credit hold is under review.',
                  },
                  key: ValueKey('lifecycle-hold-${hold.kind}'),
                  style: TextStyle(
                    fontSize: 12.5,
                    color: HocalistPalette.text(context, BuyerUiTokens.muted),
                  ),
                ),
              ),
            if (!deletion.cancelable &&
                deletion.holds.any((hold) =>
                    hold.kind == 'earned_rewards' ||
                    hold.kind == 'remaining_credits'))
              TextButton(
                onPressed: () => showSupportEmail(context),
                child: const Text('Contact Data Support about your balance'),
              ),
            if (_deleteError != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _deleteError!,
                  key: const ValueKey('lifecycle-delete-error'),
                  style: TextStyle(
                    color: HocalistPalette.text(
                      context,
                      Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 10),
            if (deletion.cancelable && (automaticAfter != null || !renewalPending))
              BuyerSecondaryButton(
                key: const ValueKey('lifecycle-delete-cancel'),
                label: 'Cancel deletion request',
                onPressed: _busy
                    ? null
                    : () => _cancelDeletion(deletion),
              ),
          ],
        ],
      ),
    ];
  }
}

class _LifecycleSection extends StatelessWidget {
  const _LifecycleSection({
    required this.title,
    required this.icon,
    required this.children,
  });

  final String title;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final metrics =
        ApprovedReplicaScope.maybeOf(context) ??
        ApprovedReplicaMetrics.resolve(
          brightness: Theme.of(context).brightness,
          availableWidth: media.size.width,
          textScaler: media.textScaler,
        );
    return Container(
      margin: EdgeInsets.only(bottom: metrics.spacing(16)),
      padding: metrics.geometryInsets(const EdgeInsets.all(16)),
      decoration: BoxDecoration(
        color: HocalistPalette.surface(context, BuyerUiTokens.surface),
        borderRadius: BorderRadius.circular(metrics.geometry(16)),
        border: Border.all(
          color: HocalistPalette.border(context, BuyerUiTokens.border),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HocalistSectionIntro(title: title, icon: icon),
          ...children,
        ],
      ),
    );
  }
}

class _LifecycleNote extends StatelessWidget {
  const _LifecycleNote({
    required this.text,
    required this.seller,
    this.tone = BuyerNoticeTone.neutral,
    this.actionLabel,
    this.onAction,
    super.key,
  });

  final String text;
  final bool seller;
  final BuyerNoticeTone tone;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final metrics =
        ApprovedReplicaScope.maybeOf(context) ??
        ApprovedReplicaMetrics.resolve(
          brightness: Theme.of(context).brightness,
          availableWidth: media.size.width,
          textScaler: media.textScaler,
        );
    return Padding(
      padding: EdgeInsets.only(bottom: metrics.spacing(12)),
      child: AccountStateNotice(
        seller: seller,
        icon: switch (tone) {
          BuyerNoticeTone.error => Icons.error_outline_rounded,
          BuyerNoticeTone.success => Icons.check_circle_rounded,
          BuyerNoticeTone.warning => Icons.warning_amber_rounded,
          _ => Icons.info_outline_rounded,
        },
        tone: tone,
        title: text,
        actionLabel: actionLabel,
        onAction: onAction,
      ),
    );
  }
}
