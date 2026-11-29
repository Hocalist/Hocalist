import 'package:flutter_stripe/flutter_stripe.dart'
    show SetupPaymentSheetParameters, Stripe;

Future<void> presentStripeTestPaymentSheet(Map<String, dynamic> data) async {
  final key = data['publishable_key'];
  final secret = data['client_secret'];
  final kind = data['kind'];
  if (data['test_mode'] != true ||
      key is! String ||
      !RegExp(r'^pk_test_[A-Za-z0-9]+$').hasMatch(key) ||
      secret is! String ||
      (kind == 'setup'
          ? !secret.startsWith('seti_')
          : kind != 'payment' || !secret.startsWith('pi_'))) {
    throw StateError('Invalid Stripe test session');
  }
  Stripe.publishableKey = key;
  await Stripe.instance.applySettings();
  await Stripe.instance.initPaymentSheet(
    paymentSheetParameters: SetupPaymentSheetParameters(
      merchantDisplayName: 'Hocalist Test',
      setupIntentClientSecret: kind == 'setup' ? secret : null,
      paymentIntentClientSecret: kind == 'payment' ? secret : null,
      allowsDelayedPaymentMethods: false,
    ),
  );
  await Stripe.instance.presentPaymentSheet();
}
