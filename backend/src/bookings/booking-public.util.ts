export function presentBooking(booking: any) {
  const presented = { ...booking };
  if (
    presented.categoryId &&
    typeof presented.categoryId === 'object' &&
    ('slug' in presented.categoryId || 'name' in presented.categoryId)
  ) {
    presented.categoryId = { ...presented.categoryId };
    if (presented.categoryId.slug === 'property-buying') {
      presented.categoryId.name = 'Properties';
    }
  }
  const slot = presented.slotId && typeof presented.slotId === 'object' ? { ...presented.slotId } : null;
  const privateSellerFields = [
    'sellerName',
    'sellerPhone',
    'sellerEmail',
    'sellerAddress',
    'sellerPaymentDetails',
    'sellerDetails',
  ];
  for (const key of privateSellerFields) delete presented[key];
  if (slot) {
    for (const key of privateSellerFields) delete slot[key];
    presented.slotId = slot;
  }
  if (!booking.tokenPaidAt) {
    delete presented.tokenPaidAmount;
    delete presented.sellerReceiptUrl;
    delete presented.agreementDocumentUrl;
  }
  presented.demoPaymentEnabled = process.env.NODE_ENV !== 'production' || process.env.ENABLE_DEMO_TOKEN_PAYMENTS === 'true';
  presented.paymentGatewayEnabled = Boolean(process.env.RAZORPAY_KEY_ID && process.env.RAZORPAY_KEY_SECRET && process.env.RAZORPAY_WEBHOOK_SECRET);
  presented.offerResponse ??= booking.tokenPaidAt ? 'ACCEPTED' : 'PENDING';
  const visible = booking.discountVisible === true;
  if (visible) return { ...presented, discountStatus: 'READY', discountVisible: true };
  const { lockedDiscountPercent: _lockedDiscountPercent, finalPrice: _finalPrice, discountVisible: _discountVisible, ...publicBooking } = presented;
  return {
    ...publicBooking,
    discountStatus: 'BEING_FINALISED',
    discountVisible: false,
  };
}
