import 'package:flutter_stripe/flutter_stripe.dart';

class StripeNativeHelper {
  static Future<String> presentPaymentSheet({
    required String publishableKey,
    required String clientSecret,
    required String name,
    required String email,
    required String addressLine1,
    required String city,
    required String state,
    required String postalCode,
    required String countryCode,
  }) async {
    Stripe.publishableKey = publishableKey;
    await Stripe.instance.applySettings();

    await Stripe.instance.initPaymentSheet(
      paymentSheetParameters: SetupPaymentSheetParameters(
        paymentIntentClientSecret: clientSecret,
        merchantDisplayName: 'PsychicHeroes',
        billingDetails: BillingDetails(
          name: name.isNotEmpty ? name : null,
          email: email.isNotEmpty ? email : null,
          address: Address(
            line1: addressLine1,
            line2: '',
            city: city,
            state: state,
            postalCode: postalCode,
            country: countryCode,
          ),
        ),
      ),
    );

    try {
      await Stripe.instance.presentPaymentSheet();
    } on StripeException catch (e) {
      if (e.error.code == FailureCode.Canceled) {
        throw Exception('Payment was cancelled.');
      }
      throw Exception(e.error.localizedMessage ?? e.error.message ?? 'Stripe payment failed.');
    }

    return clientSecret.split('_secret_').first;
  }
}
