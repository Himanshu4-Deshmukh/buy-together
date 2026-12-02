import { BadRequestException } from '@nestjs/common';
import { discountedPrice, DiscountRow, selectDiscount, validateDiscount } from './discount-rules';

const now = new Date('2026-12-02T10:00:00.000Z');
const activeRow = (overrides: Partial<DiscountRow> = {}): DiscountRow => ({
  scope: 'all',
  period: 'monthly',
  type: 'percent',
  value: 10,
  active: true,
  start_at: new Date('2026-12-01T00:00:00.000Z'),
  end_at: new Date('2026-12-31T23:59:59.999Z'),
  ...overrides,
});

describe('discount rules', () => {
  it('prioritizes brand, then category, then all; period breaks ties within a scope', () => {
    const selected = selectDiscount([
      activeRow({ _id: 'all-daily', period: 'daily' }),
      activeRow({ _id: 'category', scope: 'category', category_id: 'cement', period: 'daily' }),
      activeRow({ _id: 'brand-monthly', scope: 'brand', category_id: 'cement', brand_id: 'A', period: 'monthly' }),
      activeRow({ _id: 'brand-weekly', scope: 'brand', category_id: 'cement', brand_id: 'A', period: 'weekly' }),
    ], 'cement', 'A', now);
    expect(selected?._id).toBe('brand-weekly');

    const dailyWins = selectDiscount([
      activeRow({ _id: 'weekly', scope: 'category', category_id: 'cement', period: 'weekly' }),
      activeRow({ _id: 'daily', scope: 'category', category_id: 'cement', period: 'daily' }),
    ], 'cement', 'A', now);
    expect(dailyWins?._id).toBe('daily');
  });

  it('ignores expired and inactive discounts', () => {
    const selected = selectDiscount([
      activeRow({ _id: 'expired-brand', scope: 'brand', category_id: 'cement', brand_id: 'A', end_at: new Date(now.getTime() - 1) }),
      activeRow({ _id: 'inactive-brand', scope: 'brand', category_id: 'cement', brand_id: 'A', active: false }),
      activeRow({ _id: 'valid-category', scope: 'category', category_id: 'cement' }),
    ], 'cement', 'A', now);
    expect(selected?._id).toBe('valid-category');
  });

  it('selects and applies one discount without stacking', () => {
    const selected = selectDiscount([
      activeRow({ _id: 'category', scope: 'category', category_id: 'cement', value: 20 }),
      activeRow({ _id: 'all', value: 10 }),
    ], 'cement', 'A', now)!;
    expect(discountedPrice(100, selected)).toEqual({ price: 80, percentOff: 20 });
  });

  it('validates targets, positive values, and the percent ceiling', () => {
    expect(() => validateDiscount({ scopeType: 'CATEGORY', discountType: 'PERCENT', value: 10 }))
      .toThrow(BadRequestException);
    expect(() => validateDiscount({ scopeType: 'BRAND', categoryId: 'cement', discountType: 'PERCENT', value: 10 }))
      .toThrow(BadRequestException);
    expect(() => validateDiscount({ scopeType: 'ALL', discountType: 'FLAT', value: 0 }))
      .toThrow(BadRequestException);
    expect(() => validateDiscount({ scopeType: 'ALL', discountType: 'PERCENT', value: 100.01 }))
      .toThrow(BadRequestException);
    expect(() => validateDiscount({ scopeType: 'ALL', discountType: 'PERCENT', value: 100 }))
      .not.toThrow();
  });
});
