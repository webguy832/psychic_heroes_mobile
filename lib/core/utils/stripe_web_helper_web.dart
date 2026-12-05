import 'dart:convert';
// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;
// ignore: avoid_web_libraries_in_flutter
import 'dart:js_util' as js_util;
import 'dart:ui_web' as ui_web;

class StripeWebPlatform {
  static int _counter = 0;

  static String registerCardElementView(String publishableKey) {
    _counter++;
    final viewType = 'ph-stripe-card-view-$_counter';
    final containerId = 'ph-stripe-card-container-$_counter';

    ui_web.platformViewRegistry.registerViewFactory(viewType, (int viewId) {
      final wrapper = html.DivElement()
        ..style.width = '100%'
        ..style.height = '100%'
        ..style.display = 'flex'
        ..style.alignItems = 'center'
        ..style.padding = '0 12px'
        ..style.boxSizing = 'border-box';

      final cardDiv = html.DivElement()
        ..id = containerId
        ..style.width = '100%';
      wrapper.append(cardDiv);

      // Mount Stripe Elements once the DOM node is attached
      Future.delayed(const Duration(milliseconds: 80), () {
        try {
          js_util.callMethod(
            html.window,
            'phStripeInit',
            [containerId, publishableKey],
          );
        } catch (_) {}
      });

      return wrapper;
    });

    return viewType;
  }

  static Future<Map<String, dynamic>> confirmCardPayment(
    String clientSecret,
    Map<String, dynamic> billingDetails,
  ) async {
    try {
      final promise = js_util.callMethod(
        html.window,
        'phStripeConfirmCardPayment',
        [clientSecret, jsonEncode(billingDetails)],
      );
      final rawResult = await js_util.promiseToFuture<dynamic>(promise);
      if (rawResult is String && rawResult.isNotEmpty) {
        final decoded = jsonDecode(rawResult);
        if (decoded is Map<String, dynamic>) {
          return decoded;
        }
      }
      return {'error': 'Invalid response from Stripe.'};
    } catch (e) {
      return {'error': e.toString()};
    }
  }
}
