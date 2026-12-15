export function presentBooking(booking: any) {
  const presented = { ...booking };
  presented.tokenAmount ??= null;
  if (Array.isArray(presented.vehicleBookingDocuments)) {
    presented.vehicleBookingDocuments = presented.vehicleBookingDocuments.map((document: any) => ({
      type: document.type,
      fileName: document.fileName,
      uploadedAt: document.uploadedAt,
      status: document.status,
    }));
  }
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
  // Token collection is intentionally simulated until a real payment rollout.
  presented.demoPaymentEnabled = true;
  presented.paymentGatewayEnabled = false;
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
