import '../../components/pull_refresh.dart';
import 'package:hocalist/components/hocalist_loading_indicator.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../data/phase2/providers/stripe_test_billing_service.dart';
import '../../data/phase2/commercial/entitlement_backend.dart';
import '../../domain/phase2/commercial/commercial.dart';
import '../../theme/seller_ui_foundation.dart';
import 'live_billing_pilot_panel.dart';
import 'native_seller_billing_panel.dart';
import 'seller_plan_summary.dart';

/// Read-only subscription status; credit batches and weekly slots stay separate.
class SellerSubscriptionPanel extends StatefulWidget {
  const SellerSubscriptionPanel({
    this.load,
    this.loadEntitlement,
    this.focusManagePlans = false,
    super.key,
  });
  final bool focusManagePlans;

  final Future<Map<String, dynamic>?> Function()? load;
  final Future<SellerEntitlementView> Function()? loadEntitlement;

  @override
  State<SellerSubscriptionPanel> createState() =>
      _SellerSubscriptionPanelState();
}

class _SellerSubscriptionPanelState extends State<SellerSubscriptionPanel>
    with WidgetsBindingObserver {
  static const _pilotUi = bool.fromEnvironment(
    'HOCALIST_LIVE_BILLING_PILOT_UI',
  );
  static const _nativeBillingTest = bool.fromEnvironment(
    'HOCALIST_NATIVE_BILLING_TEST_UI',
  );
  Map<String, dynamic>? _status;
  Map<String, dynamic>? _liveStatus;
  bool _liveStatusLoaded = false;
  SellerEntitlementView? _entitlement;
  bool _loading = true;
  bool _failed = false;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    if (_pilotUi) WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    if (_pilotUi) WidgetsBinding.instance.removeObserver(this);
    _generation++;
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load(showLoading: false);
  }

  void _updateLiveStatus(Map<String, dynamic>? status) {
    final hasSubscription = _liveStatus?['subscription'] is Map;
    final subscription = status?['subscription'];
    final billing = _entitlement?.billing;
    setState(() {
      _liveStatus = status;
      _liveStatusLoaded = true;
    });
    if (subscription is Map
        ? billing?.plan?.name != subscription['plan'] ||
              billing?.providerStatus != subscription['status']
        : hasSubscription) {
      _load(showLoading: false);
    }
  }

  Future<void> _load({bool showLoading = true}) async {
    final generation = ++_generation;
    setState(() {
      if (showLoading) _loading = true;
      _failed = false;
    });
    try {
      final entitlementLoader =
          widget.loadEntitlement ??
          (widget.load == null
              ? createConfiguredEntitlementBackend()?.loadEntitlement
              : null);
      if (entitlementLoader != null) {
        final result = await entitlementLoader();
        if (!mounted || generation != _generation) return;
        final statusLoader =
            widget.load ??
            (widget.loadEntitlement == null
                ? StripeTestBillingService(Supabase.instance.client).fetchStatus
                : null);
        Map<String, dynamic>? billingStatus;
        if (result.billing.available &&
            statusLoader != null &&
            _liveStatus == null) {
          try {
            billingStatus = await statusLoader();
          } catch (_) {
            // Leave renewal status undisclosed when it cannot be verified.
          }
        }
        if (!mounted || generation != _generation) return;
        setState(() {
          _entitlement = result;
          _status = billingStatus;
          _loading = false;
        });
        return;
      }
      final result =
          await (widget.load ??
              StripeTestBillingService(Supabase.instance.client).fetchStatus)();
      if (!mounted || generation != _generation) return;
      if (result != null &&
          !{'free', 'pro', 'elite'}.contains(result['plan'])) {
        throw const FormatException('Invalid plan');
      }
      setState(() {
        _status = result;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _status = null;
        _entitlement = null;
        _failed = true;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => PullRefreshAction(
    onRefresh: _loading ? null : _load,
    child: _nativeBillingTest || nativeLiveSellerBilling
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              NativeSellerBillingPanel(
                showPaymentMethod: false,
                live: nativeLiveSellerBilling,
              ),
              _buildContent(context),
            ],
          )
        : _pilotUi
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LiveBillingPilotPanel(
                showCredits: false,
                onStatusChanged: _updateLiveStatus,
              ),
              _buildContent(context),
            ],
          )
        : _buildContent(context),
  );

  Widget _buildContent(BuildContext context) {
    if (_loading) {
      return const SellerStateNotice(
        icon: Icons.workspace_premium_outlined,
        title: 'Loading your plan…',
        trailing: HocalistLoadingIndicator(),
      );
    }
    if (_failed) {
      return SellerStateNotice(
        icon: Icons.error_outline,
        title: 'Could not load your plan',
        body: 'Try again to read your current subscription.',
        tone: SellerNoticeTone.error,
        actionLabel: 'Retry',
        onAction: _load,
      );
    }
    final entitlement = _entitlement;
    if (entitlement != null) {
      final billing = entitlement.billing;
      final liveSubscription = _liveStatus?['subscription'];
      final status = _liveStatus != null
          ? (liveSubscription is Map ? liveSubscription : null)
          : (!_pilotUi || _liveStatusLoaded)
          ? _status
          : null;
      return SellerPlanSummary(
        value: entitlement,
        focusManagePlans: widget.focusManagePlans,
        showBillingActions:
            !_nativeBillingTest &&
            !nativeLiveSellerBilling &&
            (!_pilotUi || (_liveStatusLoaded && _liveStatus == null)),
        cancelAtPeriodEnd:
            !billing.reviewRequired &&
            (_liveStatus != null || status?['requires_review'] == false) &&
            status?['plan'] == billing.plan?.name &&
            (status?['provider_status'] ?? status?['status']) ==
                billing.providerStatus &&
            status?['cancel_at_period_end'] == true,
      );
    }
    final status = _status;
    if (status == null) {
      return const SellerStateNotice(
        icon: Icons.workspace_premium_outlined,
        title: 'Seller subscription unavailable',
        body: 'No seller subscription record was returned.',
      );
    }
    final plan = switch (status['plan']) {
      'pro' => 'Pro',
      'elite' => 'Elite',
      _ => 'Free',
    };
    final review = status['requires_review'] == true;
    return SellerStateNotice(
      icon: Icons.workspace_premium_outlined,
      title: '$plan Seller plan',
      tone: review ? SellerNoticeTone.warning : SellerNoticeTone.brand,
      body: review
          ? 'Your billing record needs review. Paid access is not confirmed.'
          : status['plan'] == 'free'
          ? 'Your Free plan sets your weekly targeting limit. HocaCredits pay eligible offer fees.'
          : 'Your subscription is active. Your plan sets your weekly targeting limit. HocaCredits pay eligible offer fees.',
      detail: status['cancel_at_period_end'] == true
          ? const Text(
              'Cancellation is scheduled at the end of the paid period.',
            )
          : null,
    );
  }
}
