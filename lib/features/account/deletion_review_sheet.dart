import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';

import '../../data/phase2/accounts/account_lifecycle_backend.dart';
import '../../data/phase2/accounts/verified_account_deletion.dart';
import '../../theme/buyer_ui_foundation.dart';

bool _deletionReviewOpen = false;

String? deletionEmailToken(Uri? link) {
  if (link == null ||
      link.host != 'confirm-deletion' ||
      link.path != '/' ||
      !const {
        'com.hocalist.app',
        'com.hocalist.app.jonsdev',
      }.contains(link.scheme) ||
      !RegExp(r'^[0-9a-f]{64}$').hasMatch(link.fragment)) {
    return null;
  }
  return link.fragment;
}

class DeletionEmailLinkListener extends StatefulWidget {
  const DeletionEmailLinkListener({
    super.key,
    required this.onLink,
    required this.child,
  });
  final void Function(String token) onLink;
  final Widget child;

  @override
  State<DeletionEmailLinkListener> createState() =>
      _DeletionEmailLinkListenerState();
}

class _DeletionEmailLinkListenerState extends State<DeletionEmailLinkListener> {
  StreamSubscription<Uri>? _subscription;
  static String? _lastOpenedToken;

  @override
  void initState() {
    super.initState();
    final links = AppLinks();
    _subscription = links.uriLinkStream.listen(_open);
    unawaited(links.getLatestLink().then(_open));
  }

  void _open(Uri? uri) {
    final token = deletionEmailToken(uri);
    if (token == null || token == _lastOpenedToken || !mounted) return;
    if (_deletionReviewOpen) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_deletionReviewOpen && _lastOpenedToken != token) {
        _lastOpenedToken = token;
        widget.onLink(token);
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void dispose() {
    unawaited(_subscription?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

Future<bool?> showDeletionReview(
  BuildContext context, {
  required AccountDeletionActions actions,
  required String operationKey,
  required bool Function() sessionCurrent,
  String? emailToken,
}) async {
  if (_deletionReviewOpen) return null;
  _deletionReviewOpen = true;
  try {
    return await showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _DeletionReviewSheet(
        actions: actions,
        operationKey: operationKey,
        sessionCurrent: sessionCurrent,
        emailToken: emailToken,
      ),
    );
  } finally {
    _deletionReviewOpen = false;
  }
}

class _DeletionReviewSheet extends StatefulWidget {
  const _DeletionReviewSheet({
    required this.actions,
    required this.operationKey,
    required this.sessionCurrent,
    this.emailToken,
  });

  final AccountDeletionActions actions;
  final String operationKey;
  final bool Function() sessionCurrent;
  final String? emailToken;

  @override
  State<_DeletionReviewSheet> createState() => _DeletionReviewSheetState();
}

class _DeletionReviewSheetState extends State<_DeletionReviewSheet> {
  late Future<AccountDeletionReview> _review = widget.actions.review();
  final _secret = TextEditingController();
  DeletionVerification? _method;
  bool _verifying = false, _busy = false;
  String? _emailToken;
  StreamSubscription<Uri>? _links;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.actions is! EmailAccountDeletionActions) return;
    _emailToken = widget.emailToken;
    _links = AppLinks().uriLinkStream.listen((link) {
      final token = deletionEmailToken(link);
      if (token == null || !mounted || _busy) return;
      setState(() {
        _emailToken = token;
        _error = null;
      });
    });
  }

  @override
  void dispose() {
    unawaited(_links?.cancel());
    _secret.dispose();
    super.dispose();
  }

  Future<void> _perform(Future<void> Function() action) async {
    if (_busy) return;
    if (!widget.sessionCurrent()) {
      setState(() => _error = 'The signed-in account changed. Sign in again.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on AccountLifecycleUnavailableException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _money(int minor) => (minor / 100).toStringAsFixed(2);

  Future<void> _cancelMeetups(EmailAccountDeletionActions actions) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Cancel all active meetups?'),
        content: const Text(
          'This cancels your active meetups for both you and the other participants. You’ll return here to continue the deletion process.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Keep meetups'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Cancel all meetups'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    await _perform(() async {
      await actions.cancelActiveMeetups();
      if (mounted) setState(() => _review = actions.review());
    });
  }

  Future<String?> _verificationInput({required bool authenticator}) {
    return showDialog<String>(
      context: context,
      builder: (_) => _DeletionInputDialog(authenticator: authenticator),
    );
  }

  @override
  Widget build(BuildContext context) {
    final methods = widget.actions.methods;
    final emailActions = widget.actions is EmailAccountDeletionActions
        ? widget.actions as EmailAccountDeletionActions
        : null;
    final method = _method;
    final canConfirm =
        method == DeletionVerification.google ||
        (method == DeletionVerification.password && _secret.text.isNotEmpty);
    return PopScope(
      canPop: !_busy,
      child: BuyerModalSheet(
        title: _verifying ? 'Verify your identity' : 'Review account deletion',
        subtitle: _verifying ? 'Step 2 of 2' : 'Step 1 of 2',
        icon: Icons.person_remove_outlined,
        onClose: () {
          if (!_busy) Navigator.pop(context);
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!_verifying)
              FutureBuilder<AccountDeletionReview>(
                future: _review,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Column(
                      children: [
                        const Text(
                          'Couldn’t load your account details. Try again before continuing.',
                        ),
                        TextButton(
                          onPressed: () => setState(() {
                            _review = widget.actions.review();
                          }),
                          child: const Text('Retry'),
                        ),
                      ],
                    );
                  }
                  if (!snapshot.hasData) return const LinearProgressIndicator();
                  final summary = snapshot.requireData;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Plan or trial: ${summary.subscriptionLabels.isEmpty ? 'No Stripe subscription' : summary.subscriptionLabels.join(', ')}',
                      ),
                      Text(
                        'Remaining HocaCredits: ${_money(summary.creditsMinor)} HC',
                      ),
                      Text(
                        'Earned rewards remaining: USD ${_money(summary.rewardsMinor)}',
                      ),
                      Text(
                        'Pending payouts: USD ${_money(summary.payoutsMinor)}',
                      ),
                      Text('Active meetups: ${summary.activeMeetups}'),
                      if (summary.activeMeetups > 0) ...[
                        const SizedBox(height: 8),
                        const Text(
                          'Cancel all active meetups before continuing with account deletion.',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        if (emailActions != null) ...[
                          const SizedBox(height: 8),
                          OutlinedButton(
                            onPressed: _busy
                                ? null
                                : () => _cancelMeetups(emailActions),
                            child: Text(
                              _busy
                                  ? 'Canceling meetups…'
                                  : 'Cancel all active meetups',
                            ),
                          ),
                        ],
                      ],
                      if (_error != null) Text(_error!),
                      const SizedBox(height: 16),
                      const Text(
                        'We check that subscription renewals stop. Pending payouts and balances are kept for settlement or review.',
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Deleting your account does not automatically refund past subscription payments or fees. Billing Support can help with incorrect or unauthorized charges and refunds required by law.',
                      ),
                      const SizedBox(height: 16),
                      BuyerPrimaryButton(
                        label: emailActions != null && _emailToken == null
                            ? 'Continue to email verification'
                            : 'Continue to identity verification',
                        onPressed:
                            _busy ||
                                methods.isEmpty ||
                                summary.activeMeetups > 0
                            ? null
                            : () => setState(() {
                                _method = methods.firstOrNull;
                                _verifying = true;
                              }),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Keep my account'),
                      ),
                    ],
                  );
                },
              )
            else if (emailActions != null && _emailToken == null) ...[
              const Text(
                'We’ll email a confirmation link to your verified address and sign you out. Open the link within 20 minutes and sign in again to finish. Sending the link does not submit your request.',
              ),
              const SizedBox(height: 12),
              BuyerPrimaryButton(
                label: 'Send email and sign out',
                onPressed: _busy
                    ? null
                    : () => _perform(() async {
                        await emailActions.sendEmailLink(
                          beforeSignOut: () {
                            if (context.mounted) Navigator.pop(context);
                          },
                        );
                      }),
              ),
              if (_error != null) Text(_error!),
            ] else if (emailActions != null) ...[
              const Text(
                'Continue to verify your authenticator if you’ve set one up, then confirm your request.',
              ),
              if (_error != null) Text(_error!),
              const SizedBox(height: 12),
              BuyerPrimaryButton(
                label: _busy ? 'Verifying…' : 'Continue to confirmation',
                onPressed: _busy
                    ? null
                    : () => _perform(() async {
                        final stopped = await emailActions.confirmWithEmail(
                          emailToken: _emailToken!,
                          readAuthenticatorCode: () =>
                              _verificationInput(authenticator: true),
                          readConfirmationPhrase: () =>
                              _verificationInput(authenticator: false),
                        );
                        if (context.mounted && stopped != null)
                          Navigator.pop(context, stopped);
                      }),
              ),
              TextButton(
                onPressed: _busy
                    ? null
                    : () => setState(() {
                        _verifying = false;
                        _error = null;
                        _emailToken = null;
                        _review = widget.actions.review();
                      }),
                child: const Text('Back to review'),
              ),
            ] else ...[
              if (methods.length > 1)
                DropdownButton<DeletionVerification>(
                  value: method,
                  isExpanded: true,
                  items: [
                    for (final option in methods)
                      DropdownMenuItem(
                        value: option,
                        child: Text(switch (option) {
                          DeletionVerification.password => 'Account password',
                          DeletionVerification.google => 'Google sign-in',
                        }),
                      ),
                  ],
                  onChanged: _busy
                      ? null
                      : (selected) => setState(() {
                          _method = selected;
                          _secret.clear();
                          _error = null;
                        }),
                ),
              if (method == DeletionVerification.password)
                TextField(
                  key: const ValueKey('lifecycle-delete-password'),
                  controller: _secret,
                  enabled: !_busy,
                  obscureText: true,
                  enableSuggestions: false,
                  autocorrect: false,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Account password',
                  ),
                ),
              if (method == DeletionVerification.google)
                const Text(
                  'Google will ask you to confirm the account you use with Hocalist.',
                ),
              const SizedBox(height: 12),
              const Text(
                'Confirming submits a request to permanently delete your Hocalist account. You can track its status here.',
              ),
              if (_error != null)
                Text(
                  _error!,
                  key: const ValueKey('lifecycle-delete-error'),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              const SizedBox(height: 12),
              FilledButton(
                key: const ValueKey('lifecycle-delete-confirm'),
                style: FilledButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.error,
                  foregroundColor: Theme.of(context).colorScheme.onError,
                ),
                onPressed: !canConfirm || _busy || method == null
                    ? null
                    : () => _perform(() async {
                        final secret = _secret.text;
                        _secret.clear();
                        final stopped = await widget.actions.confirm(
                          operationKey: widget.operationKey,
                          method: method,
                          secret: secret,
                        );
                        if (context.mounted) {
                          Navigator.pop(context, stopped);
                        }
                      }),
                child: Text(_busy ? 'Verifying…' : 'Confirm deletion request'),
              ),
              TextButton(
                onPressed: _busy
                    ? null
                    : () => setState(() {
                        _secret.clear();
                        _error = null;
                        _verifying = false;
                        _review = widget.actions.review();
                      }),
                child: const Text('Back to review'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DeletionInputDialog extends StatefulWidget {
  const _DeletionInputDialog({required this.authenticator});
  final bool authenticator;

  @override
  State<_DeletionInputDialog> createState() => _DeletionInputDialogState();
}

class _DeletionInputDialogState extends State<_DeletionInputDialog> {
  final _value = TextEditingController();

  @override
  void dispose() {
    _value.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authenticator = widget.authenticator;
    final valid = authenticator
        ? RegExp(r'^[0-9]{6}$').hasMatch(_value.text)
        : _value.text == 'DELETE ACCOUNT';
    return AlertDialog(
      title: Text(
        authenticator ? 'Verify your authenticator' : 'Submit deletion request',
      ),
      content: TextField(
        controller: _value,
        autofocus: true,
        autocorrect: false,
        enableSuggestions: false,
        keyboardType: authenticator ? TextInputType.number : TextInputType.text,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          labelText: authenticator ? 'Six-digit code' : 'Type DELETE ACCOUNT',
          helperText: authenticator
              ? null
              : 'Pending payouts can delay deletion.',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: valid ? () => Navigator.pop(context, _value.text) : null,
          child: Text(authenticator ? 'Verify code' : 'Submit request'),
        ),
      ],
    );
  }
}
