import 'stripe_web_helper_stub.dart'
    if (dart.library.html) 'stripe_web_helper_web.dart';

class StripeWebHelper {
  static String registerCardElementView(String publishableKey) {
    return StripeWebPlatform.registerCardElementView(publishableKey);
  }

  static Future<Map<String, dynamic>> confirmCardPayment(
    String clientSecret,
    Map<String, dynamic> billingDetails,
  ) {
    return StripeWebPlatform.confirmCardPayment(clientSecret, billingDetails);
  }
}
