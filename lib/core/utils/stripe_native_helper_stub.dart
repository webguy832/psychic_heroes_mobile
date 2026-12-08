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
    throw UnsupportedError('Native PaymentSheet is only available on mobile.');
  }
}
