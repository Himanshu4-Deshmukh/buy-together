export function presentBooking(booking: any) {
  const presented = { ...booking };
  const slot = presented.slotId && typeof presented.slotId === 'object' ? { ...presented.slotId } : null;
  if (!booking.tokenPaidAt) {
    for (const key of ['sellerName', 'sellerPhone', 'sellerPaymentDetails', 'sellerReceiptUrl', 'agreementDocumentUrl']) delete presented[key];
    if (slot) {
      delete slot.sellerName;
      delete slot.sellerPhone;
      delete slot.sellerPaymentDetails;
      presented.slotId = slot;
    }
  }
  presented.demoPaymentEnabled = process.env.NODE_ENV !== 'production' || process.env.ENABLE_DEMO_TOKEN_PAYMENTS === 'true';
  if (slot && booking.tokenPaidAt) presented.slotId = slot;
  const visible = booking.discountVisible === true;
  if (visible) return { ...presented, discountStatus: 'READY', discountVisible: true };
  const { lockedDiscountPercent: _lockedDiscountPercent, finalPrice: _finalPrice, discountVisible: _discountVisible, ...publicBooking } = presented;
  return {
    ...publicBooking,
    discountStatus: 'BEING_FINALISED',
    discountVisible: false,
  };
}
