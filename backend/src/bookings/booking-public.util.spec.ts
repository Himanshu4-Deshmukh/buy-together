import { presentBooking } from './booking-public.util';

describe('booking response disclosure', () => {
  const source = {
    productName: 'Sample item',
    lockedDiscountPercent: 1.5,
    finalPrice: 98.5,
    discountRevealAt: new Date('2026-12-01T00:00:00.000Z'),
    discountVisible: false,
  };

  it('hides locked discount and final price until the reveal time', () => {
    const result = presentBooking(source);
    expect(result.discountStatus).toBe('BEING_FINALISED');
    expect(result.discountRevealAt).toEqual(source.discountRevealAt);
    expect(result).not.toHaveProperty('lockedDiscountPercent');
    expect(result).not.toHaveProperty('finalPrice');
  });

  it('hides locked discount fields for legacy records without a visibility flag', () => {
    const result = presentBooking({ lockedDiscountPercent: 4, finalPrice: 96 });
    expect(result.discountStatus).toBe('BEING_FINALISED');
    expect(result.tokenAmount).toBeNull();
    expect(result).not.toHaveProperty('lockedDiscountPercent');
    expect(result).not.toHaveProperty('finalPrice');
  });

  it('returns locked values after reveal', () => {
    const result = presentBooking({ ...source, discountVisible: true });
    expect(result.discountStatus).toBe('READY');
    expect(result.lockedDiscountPercent).toBe(1.5);
    expect(result.finalPrice).toBe(98.5);
  });

  it('hides seller contact and payment details even after token receipt', () => {
    const result = presentBooking({
      tokenPaidAt: new Date(),
      sellerName: 'Private Seller',
      sellerPhone: '8000000000',
      sellerEmail: 'seller@example.com',
      sellerAddress: 'Private address',
      sellerPaymentDetails: 'Bank account details',
      categoryId: { slug: 'property-buying', name: 'Property' },
      slotId: {
        sellerName: 'Private Seller',
        sellerPhone: '8000000000',
        sellerPaymentDetails: 'Bank account details',
      },
    });

    expect(result.categoryId.name).toBe('Properties');
    expect(result).not.toHaveProperty('sellerName');
    expect(result).not.toHaveProperty('sellerPhone');
    expect(result).not.toHaveProperty('sellerEmail');
    expect(result).not.toHaveProperty('sellerAddress');
    expect(result).not.toHaveProperty('sellerPaymentDetails');
    expect(result.slotId).not.toHaveProperty('sellerName');
    expect(result.slotId).not.toHaveProperty('sellerPhone');
    expect(result.slotId).not.toHaveProperty('sellerPaymentDetails');
  });
});
