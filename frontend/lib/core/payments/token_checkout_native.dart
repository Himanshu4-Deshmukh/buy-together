import 'dart:async';

import 'package:razorpay_flutter/razorpay_flutter.dart';

Future<Map<String, String>> openTokenCheckout({
  required String keyId,
  required String orderId,
  required int amountInPaise,
  required String productName,
  required String paymentMethod,
  String paymentPurpose = 'Token payment',
}) {
  final razorpay = Razorpay();
  final result = Completer<Map<String, String>>();
  razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS,
      (PaymentSuccessResponse response) {
    if (result.isCompleted) return;
    result.complete({
      'razorpay_order_id': response.orderId ?? '',
      'razorpay_payment_id': response.paymentId ?? '',
      'razorpay_signature': response.signature ?? '',
    });
  });
  razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, (PaymentFailureResponse response) {
    if (result.isCompleted) return;
    result.completeError(
      StateError(
          response.message ?? 'Razorpay could not complete the payment.'),
    );
  });
  razorpay.open({
    'key': keyId,
    'order_id': orderId,
    'amount': amountInPaise,
    'currency': 'INR',
    'name': 'Buy Together',
    'description': '$paymentPurpose for $productName',
    'method': {
      'upi': paymentMethod == 'UPI',
      'card': paymentMethod == 'CARD',
      'netbanking': paymentMethod == 'NETBANKING',
      'wallet': false,
      'paylater': false,
      'emi': false,
    },
  });
  return result.future.whenComplete(razorpay.clear);
}
