const PRIVATE_SLOT_DISCOUNT_KEYS = [
  'baseDiscountPercent',
  'finalDiscountPercent',
  'perDayIncreasePercent',
  'lockedDiscountPercent',
];

const PRIVATE_SELLER_KEYS = [
  'sellerName',
  'sellerPhone',
  'sellerEmail',
  'sellerAddress',
  'sellerPaymentDetails',
  'sellerDetails',
];

export function presentSlot(slot: any, includeSellerDetails = false) {
  const publicSlot = { ...slot };
  if (
    publicSlot.categoryId &&
    typeof publicSlot.categoryId === 'object' &&
    ('slug' in publicSlot.categoryId || 'name' in publicSlot.categoryId)
  ) {
    publicSlot.categoryId = { ...publicSlot.categoryId };
    if (publicSlot.categoryId.slug === 'property-buying') {
      publicSlot.categoryId.name = 'Properties';
    }
  }
  if (publicSlot.categoryName?.toLowerCase() === 'property') {
    publicSlot.categoryName = 'Properties';
  }
  if (!includeSellerDetails) {
    for (const key of PRIVATE_SELLER_KEYS) delete publicSlot[key];
  }
  for (const key of PRIVATE_SLOT_DISCOUNT_KEYS) delete publicSlot[key];
  if (publicSlot.productId && typeof publicSlot.productId === 'object' && typeof publicSlot.productId.name === 'string') {
    publicSlot.productId = { ...publicSlot.productId };
    delete publicSlot.productId.maxDiscountPercent;
  }
  return publicSlot;
}
