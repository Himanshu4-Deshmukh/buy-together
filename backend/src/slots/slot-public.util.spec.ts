import { presentSlot } from './slot-public.util';

describe('public slot serialization', () => {
  it('strips private discount fields from populated and plain slot responses', () => {
    const publicSlot = presentSlot({
      productName: 'Sample product',
      baseDiscountPercent: 1,
      currentDiscountPercent: 1.2,
      finalDiscountPercent: 1.5,
      perDayIncreasePercent: 0.02,
      lockedDiscountPercent: 1.5,
      productId: { name: 'Sample product', maxDiscountPercent: 1.3 },
    });
    expect(publicSlot).toEqual({
      productName: 'Sample product',
      currentDiscountPercent: 1.2,
      productId: { name: 'Sample product' },
    });
  });

  it('hides seller contact details in public slot responses', () => {
    const publicSlot = presentSlot({
      categoryName: 'Property',
      sellerName: 'Private Seller',
      sellerPhone: '8000000000',
      sellerEmail: 'seller@example.com',
      sellerAddress: 'Private address',
      sellerPaymentDetails: 'Private payment details',
    });

    expect(publicSlot.categoryName).toBe('Properties');
    expect(publicSlot).not.toHaveProperty('sellerName');
    expect(publicSlot).not.toHaveProperty('sellerPhone');
    expect(publicSlot).not.toHaveProperty('sellerEmail');
    expect(publicSlot).not.toHaveProperty('sellerAddress');
    expect(publicSlot).not.toHaveProperty('sellerPaymentDetails');
  });

  it('retains seller workflow details in admin slot responses', () => {
    const adminSlot = presentSlot(
      { sellerName: 'Private Seller', sellerPhone: '8000000000' },
      true,
    );
    expect(adminSlot.sellerName).toBe('Private Seller');
    expect(adminSlot.sellerPhone).toBe('8000000000');
  });
});
