class StripeWebPlatform {
  static String registerCardElementView(String publishableKey) {
    return '';
  }

  static Future<Map<String, dynamic>> confirmCardPayment(
    String clientSecret,
    Map<String, dynamic> billingDetails,
  ) async {
    return {'error': 'Stripe Web Elements only supported on web.'};
  }
}
