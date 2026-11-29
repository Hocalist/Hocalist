import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';

import '../../data/phase2/providers/provider_runtime.dart';
import '../../theme/seller_ui_foundation.dart';

/// Displays provider-verified pilot activity separately from spendable credits
/// and established seller entitlements.
class LiveBillingPilotPanel extends StatefulWidget {
  const LiveBillingPilotPanel({
    required this.showCredits,
    this.load,
    this.openCheckout,
    this.onStatusChanged,
    super.key,
  });

  final bool showCredits;
  final Future<Map<String, dynamic>?> Function()? load;
  final Future<bool> Function(Map<String, dynamic>)? openCheckout;
  final ValueChanged<Map<String, dynamic>?>? onStatusChanged;

  @override
  State<LiveBillingPilotPanel> createState() => _LiveBillingPilotPanelState();
}

String? latestFundedLiveCreditPurchase(Map<String, dynamic>? data) {
  final purchases = data?['verified_credit_purchases'];
  if (purchases is! List) return null;
  for (final purchase in purchases) {
    if (purchase is Map &&
        purchase['wallet_funded'] == true &&
        purchase['verified_at'] is String) {
      return purchase['verified_at'] as String;
    }
  }
  return null;
}

class _LiveBillingPilotPanelState extends State<LiveBillingPilotPanel>
    with WidgetsBindingObserver {
  Map<String, dynamic>? _data;
  bool _failed = false;
  bool _loading = false;
  bool _opening = false;
  bool _checkoutFailed = false;
  bool _waitingForCheckout = false;
  String? _lastFundedPurchaseBeforeCheckout;
  Timer? _returnRefresh;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    _returnRefresh?.cancel();
    _generation++;
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _returnRefresh?.cancel();
    if (state != AppLifecycleState.resumed) return;
    if (_waitingForCheckout) {
      _refreshAfterReturn(0);
    } else {
      _refresh();
    }
  }

  Future<void> _refreshAfterReturn(int attempt) async {
    final generation = _generation + 1;
    await _refresh();
    if (!mounted || generation != _generation) return;
    final fundedPurchase = latestFundedLiveCreditPurchase(_data);
    final confirmed = widget.showCredits
        ? fundedPurchase != null &&
              fundedPurchase != _lastFundedPurchaseBeforeCheckout
        : _data?['subscription'] is Map;
    // The scheduled worker is the fallback when the immediate wake-up fails.
    // Wait for a new funded purchase, not just an existing payment receipt.
    final delays = widget.showCredits
        ? const [2, 3, 5, 10, 20, 40, 60, 60, 60, 60]
        : const [3, 3, 3];
    if (confirmed || attempt >= delays.length) {
      _waitingForCheckout = false;
      return;
    }
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (lifecycle != null && lifecycle != AppLifecycleState.resumed) return;
    _returnRefresh = Timer(Duration(seconds: delays[attempt]), () {
      _refreshAfterReturn(attempt + 1);
    });
  }

  Future<Map<String, dynamic>?> _loadStatus() async {
    final client = Supabase.instance.client;
    if (client.auth.currentSession == null) return null;
    final fence = ProviderSessionFence(client);
    final result = await client
        .schema('hocalist')
        .rpc('stripe_live_seller_status')
        .setHeader('Authorization', 'Bearer ${await fence.freshToken()}');
    fence.check();
    return result == null ? null : Map<String, dynamic>.from(result as Map);
  }

  Future<void> _refresh() async {
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final result = await (widget.load ?? _loadStatus)();
      if (!mounted || generation != _generation) return;
      setState(() {
        _data = result;
        _loading = false;
      });
      widget.onStatusChanged?.call(result);
    } catch (_) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _data = null;
        _failed = true;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    if (data == null) {
      if (_failed) {
        return SellerStateNotice(
          icon: Icons.cloud_off_outlined,
          title: 'Live billing status unavailable',
          body: 'Refresh to check your pilot activity.',
          actionLabel: 'Refresh',
          onAction: _refresh,
        );
      }
      return const SizedBox.shrink();
    }

    final notice = SellerStateNotice(
      icon: widget.showCredits
          ? Icons.account_balance_wallet_outlined
          : Icons.receipt_long_outlined,
      title: widget.showCredits
          ? 'Live pilot credit purchases'
          : 'Live pilot subscription',
      body: widget.showCredits
          ? _creditSummary(data['verified_credit_purchases'])
          : _planSummary(context, data['subscription']),
      actionLabel: 'Refresh',
      onAction: _loading ? null : _refresh,
    );
    if (_loading) return notice;
    final options = switch (data['credit_options']) {
      final List values =>
        values
            .whereType<Map>()
            .where(
              (option) =>
                  option['id'] is String &&
                  option['amount_minor'] is int &&
                  (option['amount_minor'] as int) > 0,
            )
            .toList(),
      _ => <Map>[],
    };
    final subscription = data['subscription'];
    final subscribed =
        subscription is Map &&
        !{'canceled', 'incomplete_expired'}.contains(subscription['status']);
    final canBuy = data['checkout_available'] == true;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        notice,
        if (widget.showCredits && canBuy && options.isNotEmpty)
          TextButton(
            onPressed: _opening ? null : () => _chooseCreditAmount(options),
            child: const Text('Buy live HocaCredits'),
          ),
        if (!widget.showCredits && canBuy && !subscribed) ...[
          TextButton(
            onPressed: _opening
                ? null
                : () => _chooseSubscription('pro', 'Pro', 1500),
            child: const Text('Pro · \$15/month'),
          ),
          TextButton(
            onPressed: _opening
                ? null
                : () => _chooseSubscription('elite', 'Elite', 3000),
            child: const Text('Elite · \$30/month'),
          ),
        ],
        if (!widget.showCredits && data['portal_available'] == true)
          TextButton(
            onPressed: _opening ? null : () => _checkout({'kind': 'portal'}),
            child: const Text('Manage live billing'),
          ),
        if (_checkoutFailed)
          const Text(
            'Could not open Stripe. Refresh or retry the same choice.',
          ),
      ],
    );
  }

  String _formatMinor(int amount) =>
      '${amount ~/ 100}.${(amount % 100).toString().padLeft(2, '0')}';

  Future<void> _chooseSubscription(String plan, String name, int amount) async {
    final trialAvailable = _data?['subscription_trial_available'] == true;
    final price = '\$${_formatMinor(amount)}';
    final choice = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$name Seller',
                style: Theme.of(sheetContext).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              if (trialAvailable) ...[
                OutlinedButton(
                  onPressed: () => Navigator.pop(sheetContext, 'trial'),
                  child: const Text('Start 14-day free trial'),
                ),
                Text(
                  '\$0.00 due today. $price/month after 14 days unless you cancel.',
                ),
                const SizedBox(height: 20),
              ],
              FilledButton(
                onPressed: () => Navigator.pop(sheetContext, 'pay_now'),
                child: const Text('Pay now'),
              ),
              Text('$price due today. Renews monthly unless you cancel.'),
            ],
          ),
        ),
      ),
    );
    if (choice == null || !mounted) return;
    await _checkout({'plan': plan, 'subscription_start': choice});
  }

  Future<bool> _openProvider(Map<String, dynamic> body) async {
    final client = Supabase.instance.client;
    if (client.auth.currentSession == null) return false;
    final fence = ProviderSessionFence(client);
    final response = await client.functions.invoke(
      'hocalist-stripe-live-pilot',
      body: body,
      headers: {'Authorization': 'Bearer ${await fence.freshToken()}'},
    );
    fence.check();
    final data = response.data;
    if (response.status != 200 || data is! Map || data['url'] is! String)
      return false;
    final uri = Uri.tryParse(data['url'] as String);
    final host = body['kind'] == 'portal'
        ? 'billing.stripe.com'
        : 'checkout.stripe.com';
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host != host ||
        uri.hasPort ||
        uri.userInfo.isNotEmpty)
      return false;
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _checkout(Map<String, dynamic> action) async {
    if (_opening) return;
    _waitingForCheckout = action['kind'] != 'portal';
    _lastFundedPurchaseBeforeCheckout = latestFundedLiveCreditPurchase(_data);
    setState(() {
      _opening = true;
      _checkoutFailed = false;
    });
    var opened = false;
    try {
      opened = await (widget.openCheckout ?? _openProvider)({
        ...action,
        if (action['kind'] != 'portal') 'idempotency_key': const Uuid().v4(),
      });
    } catch (_) {
      // The server retains an interrupted checkout for safe retry.
    }
    if (!mounted) return;
    if (!opened) _waitingForCheckout = false;
    setState(() {
      _opening = false;
      _checkoutFailed = !opened;
    });
  }

  Future<void> _chooseCreditAmount(List<Map> options) async {
    final option = await showModalBottomSheet<Map>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final option in options)
              ListTile(
                title: Text(
                  '\$${_formatMinor(option['amount_minor'] as int)} USD',
                ),
                subtitle: Text(
                  '${_formatMinor(option['amount_minor'] as int)} HocaCredits',
                ),
                onTap: () => Navigator.pop(context, option),
              ),
          ],
        ),
      ),
    );
    if (option == null || !mounted) return;
    await _checkout({'kind': 'credit_deposit', 'option_id': option['id']});
  }

  String _planSummary(BuildContext context, Object? subscription) {
    if (subscription is! Map) return 'No live subscription has been verified.';
    final name = switch (subscription['plan']) {
      'pro' => 'Pro',
      'elite' => 'Elite',
      _ => null,
    };
    if (name == null) return 'No live subscription has been verified.';
    final status = switch (subscription['status']) {
      'trialing' => 'Trial active',
      'active' => 'Active in Stripe',
      'canceled' => 'Canceled',
      'past_due' => 'Payment past due',
      'unpaid' => 'Unpaid',
      'paused' => 'Paused',
      _ => 'Pending',
    };
    final end = DateTime.tryParse('${subscription['paid_until']}')?.toLocal();
    final period = end == null
        ? ''
        : '\nPeriod ends ${MaterialLocalizations.of(context).formatMediumDate(end)}.';
    final renewal = switch (subscription['cancel_at_period_end']) {
      true => '\nWon’t renew.',
      false when subscription['status'] == 'trialing' =>
        '\nRenews automatically unless canceled.',
      _ => '',
    };
    return '$name · $status$period$renewal';
  }

  String _creditSummary(Object? purchases) {
    if (purchases is! List || purchases.isEmpty)
      return 'No live credit purchases have been verified.';
    final latest = purchases.first;
    final amount = latest is Map ? latest['amount_minor'] : null;
    if (amount is! int || amount <= 0)
      return 'Live credit purchase details are unavailable.';
    final formatted = _formatMinor(amount);
    if (latest is Map && latest['wallet_funded'] == true) {
      return '$formatted HC added to your live wallet.';
    }
    return '$formatted HC purchase verified by Stripe. Pending wallet credit.';
  }
}
