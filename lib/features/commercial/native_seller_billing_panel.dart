import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_stripe/flutter_stripe.dart'
    show FailureCode, StripeException;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../data/phase2/providers/provider_runtime.dart';
import '../../theme/seller_ui_foundation.dart';
import 'stripe_test_payment_sheet.dart';

typedef NativeBillingCall =
    Future<Map<String, dynamic>> Function(Map<String, dynamic> body);

bool get nativeLiveSellerBilling =>
    const bool.fromEnvironment('HOCALIST_NATIVE_LIVE_BILLING_UI') &&
    !kIsWeb &&
    defaultTargetPlatform == TargetPlatform.android;

class NativeSellerBillingPanel extends StatefulWidget {
  const NativeSellerBillingPanel({
    this.call,
    this.collect,
    this.paymentMethodOnly = false,
    this.creditsOnly = false,
    this.customCreditAmount = false,
    this.showPaymentMethod = true,
    this.onCreditsChanged,
    this.live = false,
    super.key,
  });

  final NativeBillingCall? call;
  final Future<void> Function(Map<String, dynamic>)? collect;
  final bool paymentMethodOnly;
  final bool creditsOnly;
  final bool customCreditAmount;
  final bool showPaymentMethod;
  final VoidCallback? onCreditsChanged;
  final bool live;

  @override
  State<NativeSellerBillingPanel> createState() =>
      _NativeSellerBillingPanelState();
}

class _NativeSellerBillingPanelState extends State<NativeSellerBillingPanel> {
  static const _isolatedWallet = bool.fromEnvironment(
    'HOCALIST_ISOLATED_WALLET_QA',
  );
  static const _plans = {
    'pro': ('Pro', '\$15.00'),
    'elite': ('Elite', '\$30.00'),
  };

  Map<String, dynamic>? _status;
  bool _busy = false;
  String? _notice;
  String? _creditRequestKey;
  String? _creditIntent;
  int? _creditRequestAmount;
  int? _enteredCreditAmount;
  String? _reportedCreditIntent;

  @override
  void initState() {
    super.initState();
    if (!widget.paymentMethodOnly && !(widget.live && widget.creditsOnly)) {
      _run(_refresh);
    }
  }

  Future<Map<String, dynamic>> _server(Map<String, dynamic> body) async {
    final injected = widget.call;
    final data = injected == null
        ? await _authenticatedCall(body)
        : await injected(body);
    if (data['test_mode'] != !widget.live) {
      throw StateError('Unexpected billing mode');
    }
    return data;
  }

  Future<Map<String, dynamic>> _authenticatedCall(
    Map<String, dynamic> body,
  ) async {
    final client = Supabase.instance.client;
    final fence = ProviderSessionFence(client);
    final response = await client.functions.invoke(
      widget.live
          ? 'hocalist-stripe-native-billing'
          : 'hocalist-stripe-native-billing-test',
      body: body,
      headers: {'Authorization': 'Bearer ${await fence.freshToken()}'},
    );
    fence.check();
    if (response.status != 200 || response.data is! Map) {
      throw StateError('Stripe operation unavailable');
    }
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<void> _collect(Map<String, dynamic> data) =>
      (widget.collect ??
      (widget.live
          ? presentStripeLivePaymentSheet
          : presentStripeTestPaymentSheet))(data);

  Future<void> _refresh() async {
    if (widget.live && widget.creditsOnly && _creditIntent == null) return;
    final result = await _server({
      'action': widget.creditsOnly ? 'credit_status' : 'status',
      if (widget.creditsOnly) 'intent_id': ?_creditIntent,
    });
    if (!mounted) return;
    setState(() => _status = result);
    if (widget.creditsOnly &&
        result['credited'] == true &&
        _creditIntent != null &&
        _reportedCreditIntent != _creditIntent) {
      _reportedCreditIntent = _creditIntent;
      widget.onCreditsChanged?.call();
    }
  }

  Future<void> _buyTestCredits([int? amount]) async {
    String? quoteVersion;
    if (_isolatedWallet && amount != null) {
      final quote = await _server({
        'action': 'credit_quote',
        'amount_minor': amount,
      });
      if (!mounted) return;
      final initial = quote['initial_minor'] as int;
      final winning = quote['winning_minor'] as int;
      final band = quote['band_minor'] as int?;
      if (!await _confirm(
        'Confirm test top-up',
        '${_formatCredits(amount)} HC. '
            '${band == null ? 'Standard targeting rates.' : '${_formatCredits(band)} HC prepaid tier.'}\n'
            'Buyer reply: ${_formatCredits(initial)} HC. '
            'Total with a confirmed purchase: ${_formatCredits(winning)} HC.',
        'Continue to test payment',
      )) {
        return;
      }
      quoteVersion = quote['version'] as String;
    }
    if (_creditRequestAmount != amount) {
      _creditRequestKey = null;
      _creditRequestAmount = amount;
    }
    final result = await _server({
      'action': 'credit_begin',
      'request_key': _creditRequestKey ??= const Uuid().v4(),
      'amount_minor': ?amount,
      if (_isolatedWallet) 'quote_version': quoteVersion,
    });
    if (!mounted) return;
    _creditIntent = result['intent_id'] as String;
    try {
      await _collect(result);
    } finally {
      _creditRequestKey = null;
    }
    await _refresh();
  }

  Future<void> _buyLiveCredits(int amount) async {
    if (_creditRequestAmount != amount) {
      _creditRequestKey = null;
      _creditRequestAmount = amount;
    }
    final result = await _server({
      'action': 'credit_begin',
      'request_key': _creditRequestKey ??= const Uuid().v4(),
      'amount_minor': amount,
    });
    if (!mounted) return;
    _creditIntent = result['intent_id'] as String;
    if (result['kind'] == 'payment') {
      try {
        await _collect(result);
      } on StripeException catch (error) {
        if (error.error.code != FailureCode.Canceled) rethrow;
        await _server({'action': 'credit_cancel', 'intent_id': _creditIntent});
      }
    }
    await _refresh();
    for (var attempt = 0; attempt < 4; attempt++) {
      if (!mounted ||
          _status?['credited'] == true ||
          _status?['state'] != 'open') {
        break;
      }
      await Future<void>.delayed(const Duration(seconds: 2));
      if (mounted) await _refresh();
    }
    if (_status?['credited'] == true || _status?['state'] == 'expired') {
      _creditRequestKey = null;
    }
  }

  int? _parseTopUp(String value) {
    final match = RegExp(
      r'^(\d{1,6})(?:\.(\d{0,2}))?$',
    ).firstMatch(value.trim());
    if (match == null) return null;
    final cents =
        int.parse(match[1]!) * 100 +
        int.parse((match[2] ?? '').padRight(2, '0'));
    return cents >= 50 ? cents : null;
  }

  String _formatCredits(int cents) =>
      (cents / 100).toStringAsFixed(cents % 100 == 0 ? 0 : 2);

  Future<void> _run(Future<void> Function() work) async {
    setState(() {
      _busy = true;
      _notice = null;
    });
    try {
      await work();
    } on StripeException catch (error) {
      if (mounted && error.error.code != FailureCode.Canceled) {
        setState(
          () => _notice = 'Stripe could not complete the payment. Try again.',
        );
      }
      try {
        await _refresh();
      } catch (_) {
        // The next refresh can recover a pending Stripe operation.
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _notice = 'Could not verify billing. Refresh and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _setup(String purpose, [String? plan]) async {
    if (widget.live) {
      final update = purpose == 'update_card';
      final setup = await _server({
        'action': update ? 'start_card_update' : 'start_subscription',
        'request_key': const Uuid().v4(),
        if (!update) 'choice': purpose,
        if (!update) 'plan': plan,
      });
      try {
        await _collect(setup);
      } on StripeException catch (error) {
        if (!update && error.error.code == FailureCode.Canceled) {
          await _server({
            'action': 'discard_subscription_setup',
            'checkout_id': setup['checkout_id'],
          });
        }
        rethrow;
      }
      if (!mounted) return;
      final result = await _server({
        'action': update ? 'finish_card_update' : 'finish_subscription',
        'intent_id': setup['intent_id'],
      });
      if (result['kind'] == 'payment') await _collect(result);
      await _refresh();
      if (mounted && result['card_updated'] == true) {
        setState(() => _notice = 'Payment method updated.');
      }
      return;
    }
    final setup = await _server({
      'action': 'setup_card',
      'purpose': purpose,
      'plan': ?plan,
      'request_key': const Uuid().v4(),
    });
    await _collect(setup);
    if (!mounted) return;
    final result = await _server({
      'action': 'finish_setup',
      'intent_id': setup['intent_id'],
    });
    if (result['kind'] == 'payment') await _collect(result);
    await _refresh();
  }

  Future<void> _managePaymentMethod() async {
    await _refresh();
    if (!mounted) return;
    final subscription = _status?['subscription'];
    if (subscription is! Map ||
        !{'active', 'trialing'}.contains(subscription['status'])) {
      setState(() {
        _notice = widget.live
            ? 'Choose a subscription before updating its payment method.'
            : 'Start a Stripe test plan above to manage its card.';
      });
      return;
    }
    await _setup('update_card');
  }

  Future<bool> _confirm(String title, String detail, String button) async {
    return await showDialog<bool>(
          context: context,
          builder: (dialog) => AlertDialog(
            title: Text(title),
            content: Text(detail),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog, false),
                child: const Text('Go back'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialog, true),
                child: Text(button),
              ),
            ],
          ),
        ) ??
        false;
  }

  String _date(Object? seconds) {
    if (seconds is! int) return 'the end of this period';
    final timestamp = DateTime.fromMillisecondsSinceEpoch(seconds * 1000);
    return MaterialLocalizations.of(context).formatMediumDate(timestamp);
  }

  Future<void> _choosePlan(String code) async {
    final (name, price) = _plans[code]!;
    final trial = _status?['trial_available'] == true;
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('$name Seller', style: Theme.of(sheet).textTheme.titleLarge),
              if (trial) ...[
                OutlinedButton(
                  onPressed: () => Navigator.pop(sheet, 'trial'),
                  child: const Text('Start 14-day free trial'),
                ),
                Text(
                  '\$0.00 due today. $price/month after 14 days unless you cancel.',
                ),
                const SizedBox(height: 12),
              ],
              FilledButton(
                onPressed: () => Navigator.pop(sheet, 'pay_now'),
                child: const Text('Pay now'),
              ),
              Text('$price due today. Renews monthly unless you cancel.'),
              const SizedBox(height: 8),
              if (!widget.live)
                const Text('Stripe test mode. Use a Stripe test card only.'),
            ],
          ),
        ),
      ),
    );
    if (choice != null && mounted && !_busy) {
      await _run(() => _setup(choice, code));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.creditsOnly && widget.live) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Add HocaCredits',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              TextField(
                decoration: const InputDecoration(
                  labelText: 'Amount (USD)',
                  prefixText: '\$',
                ),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                enabled: !_busy && _status?['state'] != 'open',
                onChanged: (value) =>
                    setState(() => _enteredCreditAmount = _parseTopUp(value)),
              ),
              if (_busy) const LinearProgressIndicator(),
              if (_notice != null) Text(_notice!),
              if (_status?['credited'] == true)
                const Text('HocaCredits added to your wallet.'),
              if (_status?['state'] == 'open' && !_busy)
                const Text('Your payment is awaiting confirmation.'),
              if (_status?['state'] == 'open')
                TextButton(
                  onPressed: _busy ? null : () => _run(_refresh),
                  child: const Text('Refresh payment status'),
                )
              else
                FilledButton(
                  onPressed: _busy || _enteredCreditAmount == null
                      ? null
                      : () =>
                            _run(() => _buyLiveCredits(_enteredCreditAmount!)),
                  child: const Text('Continue to payment'),
                ),
            ],
          ),
        ),
      );
    }
    if (widget.creditsOnly) {
      final balance = _status?['balance'];
      final balanceMinor = _status?['balance_minor'];
      final creditedMinor = _status?['credited_minor'];
      final credits = _status?['pack_credits'];
      final cents = _status?['pack_cents'];
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'HocaCredits · Stripe test mode',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const Text(
                _isolatedWallet
                    ? 'Test deals use this wallet. Stripe test cards only.'
                    : 'This test wallet is separate from your live balance.',
              ),
              if (balanceMinor is int)
                Text('Test wallet: ${_formatCredits(balanceMinor)} HC')
              else if (balance is int)
                Text('Test wallet: $balance HC'),
              if (_status?['credited'] == true && _notice == null)
                Text(
                  creditedMinor is int
                      ? '${_formatCredits(creditedMinor)} test HocaCredits added.'
                      : '$credits test HocaCredits added.',
                ),
              if (_busy) const LinearProgressIndicator(),
              if (_notice != null) Text(_notice!),
              if ((widget.customCreditAmount || _isolatedWallet) &&
                  balanceMinor is int) ...[
                const SizedBox(height: 12),
                TextField(
                  key: const Key('offerTopUpAmount'),
                  decoration: const InputDecoration(
                    labelText: 'Amount (USD)',
                    prefixText: '\$',
                    helperText: 'Minimum \$0.50. \$1 = 1 test HocaCredit.',
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  enabled: !_busy,
                  onChanged: (value) =>
                      setState(() => _enteredCreditAmount = _parseTopUp(value)),
                ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: _busy || _enteredCreditAmount == null
                      ? null
                      : () => _run(() => _buyTestCredits(_enteredCreditAmount)),
                  child: const Text('Add test funds'),
                ),
              ] else if (credits is int && cents is int)
                FilledButton(
                  onPressed: _busy ? null : () => _run(_buyTestCredits),
                  child: Text(
                    'Buy $credits test HC · \$${(cents / 100).toStringAsFixed(2)}',
                  ),
                ),
              TextButton(
                onPressed: _busy ? null : () => _run(_refresh),
                child: const Text('Refresh test wallet'),
              ),
            ],
          ),
        ),
      );
    }
    final value = _status?['subscription'];
    final subscription = value is Map ? value : null;
    final plan = _plans[subscription?['plan']];
    final status = subscription?['status'];
    final active = status == 'active' || status == 'trialing';
    final scheduled = _plans[subscription?['scheduled_plan']];
    final cancellation = subscription?['cancel_at_period_end'] == true;
    final last4 = subscription?['card_last4'];
    final date = _date(subscription?['period_end']);
    if (widget.paymentMethodOnly) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SellerStateNotice(
            icon: Icons.credit_card_outlined,
            title: widget.live
                ? 'Manage payment methods'
                : 'Manage test payment methods',
            body: widget.live
                ? 'Update the card for your current subscription securely in Hocalist.'
                : 'Update the card for your Stripe test subscription inside Hocalist. Use a Stripe test card only.',
          ),
          const SizedBox(height: 12),
          if (last4 is String) Text('Test card ending in $last4'),
          if (_notice != null) Text(_notice!),
          SellerPrimaryButton(
            label: _busy ? 'Opening billing…' : 'Manage payment method',
            onPressed: _busy ? null : () => _run(_managePaymentMethod),
          ),
        ],
      );
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.live
                  ? 'Seller billing'
                  : 'Seller billing · Stripe test mode',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if (!widget.live)
              const Text(
                'Test card activity here is separate from your live subscription.',
              ),
            if (_busy) const LinearProgressIndicator(),
            if (_notice != null) Text(_notice!),
            if (_status != null && subscription == null)
              for (final entry in _plans.entries)
                OutlinedButton(
                  onPressed: _busy ? null : () => _choosePlan(entry.key),
                  child: Text('${entry.value.$1} · ${entry.value.$2}/month'),
                ),
            if (plan != null && active) ...[
              Text(
                '${plan.$1} · ${status == 'trialing' ? 'Trial active' : 'Active'}',
              ),
              Text(
                cancellation
                    ? 'Won’t renew. Access ends $date.'
                    : 'Next billing date $date.',
              ),
              if (scheduled != null)
                Text('${scheduled.$1} is scheduled for $date.'),
              if (widget.showPaymentMethod && last4 is String)
                Text('Card ending in $last4'),
              if (!cancellation)
                for (final entry in _plans.entries)
                  if (entry.key != subscription?['plan'] &&
                      entry.value != scheduled)
                    OutlinedButton(
                      onPressed: _busy
                          ? null
                          : () async {
                              final accepted = await _confirm(
                                'Switch to ${entry.value.$1}?',
                                '\$0.00 due today. Your new plan starts $date at ${entry.value.$2}/month.',
                                'Schedule plan change',
                              );
                              if (accepted && mounted && !_busy) {
                                await _run(() async {
                                  await _server({
                                    'action': 'change_plan',
                                    'plan': entry.key,
                                    'request_key': const Uuid().v4(),
                                  });
                                  await _refresh();
                                });
                              }
                            },
                      child: Text('Switch to ${entry.value.$1}'),
                    ),
              if (widget.showPaymentMethod)
                OutlinedButton(
                  onPressed: _busy
                      ? null
                      : () => _run(() => _setup('update_card')),
                  child: const Text('Update card'),
                ),
              if (!cancellation)
                TextButton(
                  onPressed: _busy
                      ? null
                      : () async {
                          final accepted = await _confirm(
                            'Cancel subscription?',
                            'Your current plan stays active until $date. It won’t renew.',
                            'Confirm cancellation',
                          );
                          if (accepted && mounted && !_busy) {
                            await _run(() async {
                              await _server({
                                'action': widget.live
                                    ? 'cancel_subscription'
                                    : 'cancel',
                                'request_key': const Uuid().v4(),
                              });
                              await _refresh();
                            });
                          }
                        },
                  child: const Text('Cancel subscription'),
                ),
            ],
            if (status == 'incomplete')
              FilledButton(
                onPressed: _busy
                    ? null
                    : () => _run(() async {
                        await _collect(
                          await _server({
                            'action': 'complete_payment',
                            if (widget.live)
                              'checkout_id': subscription?['checkout_id'],
                          }),
                        );
                        await _refresh();
                      }),
                child: const Text('Finish payment'),
              ),
            TextButton(
              onPressed: _busy ? null : () => _run(_refresh),
              child: const Text('Refresh billing'),
            ),
          ],
        ),
      ),
    );
  }
}
