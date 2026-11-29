import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../theme/seller_ui_foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../data/phase2/providers/provider_runtime.dart';
import '../../domain/phase2/commercial/commercial.dart';
import 'billing_session_navigation.dart';
import 'native_billing_navigation.dart';
import 'native_seller_billing_panel.dart';

// Checkout returns to this hosted origin. Starting there as well preserves its
// own authenticated website session, including from a localhost app preview.
Uri sellerBillingWebsite({PlanCode? plan}) {
  final billing = Uri.parse('https://hocalist.com/billing');
  return plan == null
      ? billing
      : billing.replace(
          queryParameters: {'plan': plan.name},
          fragment: 'seller-plans',
        );
}

/// Routes payment-method management and hosted checkout to their billing flows.
class SellerPaymentPanel extends StatefulWidget {
  const SellerPaymentPanel({
    this.open,
    this.creditPurchase = false,
    this.label,
    this.compact = false,
    this.preserveDraft = false,
    this.plan,
    super.key,
  });
  final bool compact;
  final bool preserveDraft;
  final String? label;
  final Future<bool> Function(Uri)? open;
  final bool creditPurchase;
  final PlanCode? plan;
  @override
  State<SellerPaymentPanel> createState() => _SellerPaymentPanelState();
}

class _SellerPaymentPanelState extends State<SellerPaymentPanel> {
  bool _busy = false;
  bool _failed = false;
  bool _checkoutPaused = false;
  Future<void> _open() async {
    if (_busy) return;
    if (widget.plan != null &&
        widget.open == null &&
        const bool.fromEnvironment('HOCALIST_USB_QA')) {
      setState(() => _checkoutPaused = true);
      return;
    }
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      if (widget.open == null &&
          !kIsWeb &&
          const bool.fromEnvironment('HOCALIST_BILLING_APP_SESSION')) {
        final client = Supabase.instance.client;
        final fence = ProviderSessionFence(client);
        final token = await fence.freshToken(
          minimumValidity: const Duration(minutes: 30),
        );
        fence.check();
        final destination = await nativeBillingDestination(
          token,
          plan: widget.plan,
        );
        fence.check();
        // A token refresh can rebuild the account/plan surface. The explicit
        // native launch intent belongs to this authenticated user, not that
        // transient panel. The fence still cancels sign-out/identity changes;
        // only updating panel state requires it to remain mounted.
        final opened = await launchUrl(
          destination,
          mode: LaunchMode.externalApplication,
        );
        if (mounted) {
          setState(() {
            _busy = false;
            _failed = !opened;
          });
        }
        return;
      }
      if (widget.open == null &&
          kIsWeb &&
          const bool.fromEnvironment('HOCALIST_BILLING_APP_SESSION')) {
        final client = Supabase.instance.client;
        final userId = client.auth.currentUser?.id;
        if (userId != null) {
          final fence = ProviderSessionFence(client);
          final token = await fence.freshToken(
            minimumValidity: const Duration(minutes: 30),
          );
          fence.check();
          if (!mounted) return;
          if (submitBillingSession(
            sellerBillingWebsite(plan: widget.plan),
            token,
            userId,
            newWindow: widget.preserveDraft,
          )) {
            if (mounted) setState(() => _busy = false);
            return;
          }
        }
      }
      final opened =
          await (widget.open ??
              (uri) => launchUrl(
                uri,
                mode: kIsWeb
                    ? LaunchMode.platformDefault
                    : LaunchMode.externalApplication,
                webOnlyWindowName: kIsWeb
                    ? (widget.preserveDraft ? '_blank' : '_self')
                    : null,
              ))(sellerBillingWebsite(plan: widget.plan));
      if (mounted) {
        setState(() {
          _busy = false;
          _failed = !opened;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (nativeLiveSellerBilling &&
        widget.open == null &&
        widget.plan == null &&
        widget.label == null) {
      return NativeSellerBillingPanel(
        live: true,
        paymentMethodOnly: !widget.creditPurchase,
        creditsOnly: widget.creditPurchase,
      );
    }
    if (const bool.fromEnvironment('HOCALIST_NATIVE_BILLING_TEST_UI') &&
        !kIsWeb &&
        defaultTargetPlatform == TargetPlatform.android &&
        widget.open == null &&
        widget.plan == null &&
        widget.label == null &&
        !widget.creditPurchase) {
      return const NativeSellerBillingPanel(paymentMethodOnly: true);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!widget.compact)
          SellerStateNotice(
            icon: Icons.credit_card_outlined,
            title: widget.label != null
                ? 'Your seller subscription'
                : widget.creditPurchase
                ? 'Buy HocaCredits on the website'
                : 'Manage payment methods securely',
            body: widget.label != null
                ? 'Compare monthly and annual plans, or manage your existing subscription on the Hocalist billing website.'
                : widget.creditPurchase
                ? 'Choose a credit pack on the Hocalist billing website. Credits are added after payment is confirmed.'
                : 'Open your seller billing account to manage payment methods. Your card details stay securely with the payment provider.',
          ),
        if (!widget.compact) const SizedBox(height: 12),
        if (_checkoutPaused)
          const SellerStateNotice(
            icon: Icons.lock_outline,
            title: 'Checkout is disabled in this test build',
            body: 'Plan selection uses Hocalist billing in the release app.',
          ),
        if (_failed)
          const SellerStateNotice(
            icon: Icons.error_outline,
            title: 'Could not open billing',
            body: 'Try again to open the Hocalist billing website.',
            tone: SellerNoticeTone.error,
          ),
        SellerPrimaryButton(
          label: _busy
              ? 'Opening billing…'
              : widget.label ??
                    (widget.creditPurchase
                        ? 'Open credit checkout'
                        : 'Manage payment method'),
          onPressed: _busy ? null : _open,
        ),
      ],
    );
  }
}
