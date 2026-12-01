import 'package:flutter/material.dart';

import '../../data/phase2/accounts/account_lifecycle_backend.dart';
import '../../data/phase2/accounts/verified_account_deletion.dart';
import '../../theme/buyer_ui_foundation.dart';

Future<bool?> showDeletionReview(
  BuildContext context, {
  required AccountDeletionActions actions,
  required String operationKey,
  required bool Function() sessionCurrent,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _DeletionReviewSheet(
      actions: actions,
      operationKey: operationKey,
      sessionCurrent: sessionCurrent,
    ),
  );
}

class _DeletionReviewSheet extends StatefulWidget {
  const _DeletionReviewSheet({
    required this.actions,
    required this.operationKey,
    required this.sessionCurrent,
  });

  final AccountDeletionActions actions;
  final String operationKey;
  final bool Function() sessionCurrent;

  @override
  State<_DeletionReviewSheet> createState() => _DeletionReviewSheetState();
}

class _DeletionReviewSheetState extends State<_DeletionReviewSheet> {
  late Future<AccountDeletionReview> _review = widget.actions.review();
  final _secret = TextEditingController();
  DeletionVerification? _method;
  bool _verifying = false, _busy = false, _codeSent = false;
  String? _error;

  @override
  void dispose() {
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

  @override
  Widget build(BuildContext context) {
    final methods = widget.actions.methods;
    final method = _method;
    final canConfirm =
        method == DeletionVerification.google ||
        (method == DeletionVerification.password && _secret.text.isNotEmpty) ||
        (method == DeletionVerification.phone &&
            _codeSent &&
            RegExp(r'^[0-9]{6,10}$').hasMatch(_secret.text));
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
                        label: 'Continue to identity verification',
                        onPressed: methods.isEmpty
                            ? null
                            : () => setState(() {
                                _method = methods.first;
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
            else ...[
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
                          DeletionVerification.phone => 'Text message code',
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
              if (method == DeletionVerification.phone)
                TextButton(
                  onPressed: _busy
                      ? null
                      : () => _perform(() async {
                          await widget.actions.sendPhoneCode();
                          if (mounted) setState(() => _codeSent = true);
                        }),
                  child: Text(
                    _codeSent
                        ? 'Send code again'
                        : 'Send text verification code',
                  ),
                ),
              if (method == DeletionVerification.password ||
                  (method == DeletionVerification.phone && _codeSent))
                TextField(
                  key: const ValueKey('lifecycle-delete-password'),
                  controller: _secret,
                  enabled: !_busy,
                  obscureText: method == DeletionVerification.password,
                  keyboardType: method == DeletionVerification.phone
                      ? TextInputType.number
                      : null,
                  enableSuggestions: false,
                  autocorrect: false,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: method == DeletionVerification.phone
                        ? 'Verification code'
                        : 'Account password',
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
                        if (context.mounted) Navigator.pop(context, stopped);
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
