import 'package:flutter_stripe/flutter_stripe.dart'
    show LinkDisplay, LinkDisplayParams, SetupPaymentSheetParameters, Stripe;

Future<void> presentStripeTestPaymentSheet(Map<String, dynamic> data) =>
    _presentStripePaymentSheet(data, live: false);

Future<void> presentStripeLivePaymentSheet(Map<String, dynamic> data) =>
    _presentStripePaymentSheet(data, live: true);

Future<void> _presentStripePaymentSheet(
  Map<String, dynamic> data, {
  required bool live,
}) async {
  final key = data['publishable_key'];
  final secret = data['client_secret'];
  final kind = data['kind'];
  final intent = data['intent_id'];
  final keyPrefix = live ? 'pk_live_' : 'pk_test_';
  final intentPrefix = kind == 'setup' ? 'seti_' : 'pi_';
  if (data['test_mode'] != !live ||
      key is! String ||
      !RegExp('^$keyPrefix[A-Za-z0-9]+\$').hasMatch(key) ||
      secret is! String ||
      (kind != 'setup' && kind != 'payment') ||
      !secret.startsWith(intentPrefix) ||
      (live &&
          (intent is! String ||
              !RegExp('^$intentPrefix[A-Za-z0-9]+\$').hasMatch(intent) ||
              !secret.startsWith('${intent}_secret_')))) {
    throw StateError('Invalid Stripe payment session');
  }
  Stripe.publishableKey = key;
  await Stripe.instance.applySettings();
  await Stripe.instance.initPaymentSheet(
    paymentSheetParameters: SetupPaymentSheetParameters(
      merchantDisplayName: live ? 'Hocalist' : 'Hocalist Test',
      setupIntentClientSecret: kind == 'setup' ? secret : null,
      paymentIntentClientSecret: kind == 'payment' ? secret : null,
      // The Android live checkout uses Stripe's native card entry. Link opens
      // a separate browser flow whose return failed in the release pilot.
      linkDisplayParams: live
          ? const LinkDisplayParams(linkDisplay: LinkDisplay.never)
          : null,
      allowsDelayedPaymentMethods: false,
    ),
  );
  await Stripe.instance.presentPaymentSheet();
}
