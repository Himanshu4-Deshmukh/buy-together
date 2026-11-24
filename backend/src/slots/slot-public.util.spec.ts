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
});
