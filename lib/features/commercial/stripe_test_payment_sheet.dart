import 'package:flutter_stripe/flutter_stripe.dart'
    show SetupPaymentSheetParameters, Stripe;

const _stripeReturnScheme = String.fromEnvironment(
  'HOCALIST_STRIPE_RETURN_SCHEME',
  defaultValue: 'com.hocalist.app',
);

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
  Stripe.urlScheme = _stripeReturnScheme;
  Stripe.setReturnUrlSchemeOnAndroid = true;
  await Stripe.instance.applySettings();
  await Stripe.instance.initPaymentSheet(
    paymentSheetParameters: SetupPaymentSheetParameters(
      merchantDisplayName: live ? 'Hocalist' : 'Hocalist Test',
      setupIntentClientSecret: kind == 'setup' ? secret : null,
      paymentIntentClientSecret: kind == 'payment' ? secret : null,
      returnURL: '$_stripeReturnScheme://safepay',
      allowsDelayedPaymentMethods: false,
    ),
  );
  await Stripe.instance.presentPaymentSheet();
}
