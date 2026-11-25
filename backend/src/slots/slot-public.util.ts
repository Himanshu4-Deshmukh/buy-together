const PRIVATE_SLOT_DISCOUNT_KEYS = [
  'baseDiscountPercent',
  'finalDiscountPercent',
  'perDayIncreasePercent',
  'lockedDiscountPercent',
];

export function presentSlot(slot: any) {
  const publicSlot = { ...slot };
  for (const key of PRIVATE_SLOT_DISCOUNT_KEYS) delete publicSlot[key];
  if (publicSlot.productId && typeof publicSlot.productId === 'object' && typeof publicSlot.productId.name === 'string') {
    publicSlot.productId = { ...publicSlot.productId };
    delete publicSlot.productId.maxDiscountPercent;
  }
  return publicSlot;
}
