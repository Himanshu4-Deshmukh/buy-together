export function presentBooking(booking: any) {
  const visible = booking.discountVisible !== false;
  if (visible) return { ...booking, discountStatus: 'READY', discountVisible: true };
  const { lockedDiscountPercent: _lockedDiscountPercent, finalPrice: _finalPrice, discountVisible: _discountVisible, ...publicBooking } = booking;
  return {
    ...publicBooking,
    discountStatus: 'BEING_FINALISED',
    discountVisible: false,
  };
}
