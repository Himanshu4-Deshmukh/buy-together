import { currentDiscountPercent, effectiveFinalDiscountPercent, perDayIncreasePercent } from './discount.util';

describe('time-based slot discounts', () => {
  const start = new Date('2026-01-01T00:00:00.000Z');
  const deadline = new Date(start.getTime() + 20 * 24 * 60 * 60 * 1000);
  const at = (ratio: number) => new Date(start.getTime() + ratio * (deadline.getTime() - start.getTime()));

  it.each([
    [0, 1], [0.25, 1.125], [0.5, 1.25], [0.75, 1.375], [1, 1.5],
  ])('returns %s-lifetime discount %s', (ratio, expected) => {
    expect(currentDiscountPercent(at(ratio), start, deadline, 1, 1.5)).toBeCloseTo(expected, 12);
  });

  it('returns exactly final discount after deadline and never uses participant count', () => {
    expect(currentDiscountPercent(deadline.getTime() + 5000, start, deadline, 1, 1.5)).toBe(1.5);
    expect(currentDiscountPercent(at(0), start, deadline, 1, 1.5)).toBe(1);
  });

  it('computes daily increase using actual elapsed-time duration, including one hour and thirty days', () => {
    const oneHour = new Date(start.getTime() + 60 * 60 * 1000);
    const thirtyDays = new Date(start.getTime() + 30 * 24 * 60 * 60 * 1000);
    expect(perDayIncreasePercent(start, deadline, 1, 1.5)).toBeCloseTo(0.025, 12);
    expect(perDayIncreasePercent(start, oneHour, 1, 1.5)).toBeCloseTo(12, 12);
    expect(currentDiscountPercent(new Date(start.getTime() + 30 * 60 * 1000), start, oneHour, 1, 1.5)).toBe(1.25);
    expect(currentDiscountPercent(new Date(start.getTime() + 7.5 * 24 * 60 * 60 * 1000), start, thirtyDays, 1, 1.5)).toBe(1.125);
    expect(currentDiscountPercent(new Date(start.getTime() + 30 * 24 * 60 * 60 * 1000), start, thirtyDays, 1, 1.5)).toBe(1.5);
  });

  it('applies an optional product cap to the final discount', () => {
    expect(effectiveFinalDiscountPercent(1.5, 1.2)).toBe(1.2);
    expect(effectiveFinalDiscountPercent(1.5, undefined)).toBe(1.5);
  });
});
