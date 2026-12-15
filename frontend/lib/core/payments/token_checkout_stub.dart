Future<Map<String, String>> openTokenCheckout({
  required String keyId,
  required String orderId,
  required int amountInPaise,
  required String productName,
  required String paymentMethod,
}) =>
    Future<Map<String, String>>.error(
      UnsupportedError('Razorpay checkout is unavailable on this platform.'),
    );
