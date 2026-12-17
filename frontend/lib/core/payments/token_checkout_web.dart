import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

@JS('globalThis.Razorpay')
external JSAny? get _razorpayConstructor;

@JS('Razorpay')
@staticInterop
class _RazorpayCheckout {
  external factory _RazorpayCheckout(JSAny options);
}

extension on _RazorpayCheckout {
  external void on(String event, JSFunction callback);
  external void open();
}

Future<Map<String, String>> openTokenCheckout({
  required String keyId,
  required String orderId,
  required int amountInPaise,
  required String productName,
  required String paymentMethod,
  String paymentPurpose = 'Token payment',
}) async {
  await _loadCheckoutScript();
  if (_razorpayConstructor == null) {
    throw StateError('Razorpay checkout did not load.');
  }
  final result = Completer<Map<String, String>>();
  final method = switch (paymentMethod) {
    'UPI' => 'upi',
    'CARD' => 'card',
    _ => 'netbanking',
  };
  final options = <String, Object?>{
    'key': keyId,
    'order_id': orderId,
    'amount': amountInPaise,
    'currency': 'INR',
    'name': 'Buy Together',
    'description': '$paymentPurpose for $productName',
    'config': {
      'display': {
        'blocks': {
          'allowed': {
            'name': 'Pay using ${paymentMethod.toLowerCase()}',
            'instruments': [
              {'method': method},
            ],
          },
        },
        'sequence': ['block.allowed'],
        'preferences': {'show_default_blocks': false},
      },
    },
    'modal': {
      'ondismiss': (() {
        if (!result.isCompleted) {
          result.completeError(StateError('Payment checkout was closed.'));
        }
      }).toJS,
    },
  }.jsify()!;
  final checkout = _RazorpayCheckout(options);
  checkout.on(
    'payment.success',
    ((JSAny? rawResponse) {
      if (result.isCompleted) return;
      final values = rawResponse?.dartify();
      if (values is Map) {
        result.complete({
          'razorpay_order_id': values['razorpay_order_id']?.toString() ?? '',
          'razorpay_payment_id':
              values['razorpay_payment_id']?.toString() ?? '',
          'razorpay_signature': values['razorpay_signature']?.toString() ?? '',
        });
      } else {
        result.completeError(
            StateError('Razorpay returned an invalid response.'));
      }
    }).toJS,
  );
  checkout.on(
    'payment.failed',
    ((JSAny? rawResponse) {
      if (result.isCompleted) return;
      final values = rawResponse?.dartify();
      final message = values is Map
          ? (values['error'] is Map
              ? values['error']['description']?.toString()
              : null)
          : null;
      result.completeError(
        StateError(message ?? 'Razorpay could not complete the payment.'),
      );
    }).toJS,
  );
  checkout.open();
  return result.future;
}

Future<void> _loadCheckoutScript() async {
  if (_razorpayConstructor != null) return;
  final script = web.HTMLScriptElement()
    ..src = 'https://checkout.razorpay.com/v1/checkout.js';
  final loaded = Completer<void>();
  script.addEventListener(
    'load',
    ((web.Event _) {
      if (!loaded.isCompleted) loaded.complete();
    }).toJS,
  );
  script.addEventListener(
    'error',
    ((web.Event _) {
      if (!loaded.isCompleted) {
        loaded.completeError(StateError('Could not load Razorpay checkout.'));
      }
    }).toJS,
  );
  web.document.head?.append(script);
  await loaded.future.timeout(const Duration(seconds: 20));
}
