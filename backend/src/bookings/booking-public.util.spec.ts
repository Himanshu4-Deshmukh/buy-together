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
    expect(result).not.toHaveProperty('lockedDiscountPercent');
    expect(result).not.toHaveProperty('finalPrice');
  });

  it('returns locked values after reveal', () => {
    const result = presentBooking({ ...source, discountVisible: true });
    expect(result.discountStatus).toBe('READY');
    expect(result.lockedDiscountPercent).toBe(1.5);
    expect(result.finalPrice).toBe(98.5);
  });
});
