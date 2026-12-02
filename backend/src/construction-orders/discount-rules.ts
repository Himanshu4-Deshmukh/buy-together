import { BadRequestException } from '@nestjs/common';

export type DiscountRow = {
  _id?: unknown;
  scope: 'all' | 'category' | 'brand';
  category_id?: string;
  brand_id?: string;
  period: 'daily' | 'weekly' | 'monthly';
  type: 'percent' | 'flat';
  value: number;
  active: boolean;
  start_at: Date | string;
  end_at: Date | string;
  updated_at?: Date | string;
  updatedAt?: Date | string;
  created_at?: Date | string;
  createdAt?: Date | string;
};

const scopePriority: Record<DiscountRow['scope'], number> = {
  brand: 0,
  category: 1,
  all: 2,
};
const periodPriority: Record<DiscountRow['period'], number> = {
  daily: 0,
  weekly: 1,
  monthly: 2,
};

export function selectDiscount(
  rows: DiscountRow[],
  categoryId: string,
  brandId: string,
  now = new Date(),
): DiscountRow | undefined {
  return rows
    .filter((row) =>
      row.active &&
      new Date(row.start_at).getTime() <= now.getTime() &&
      new Date(row.end_at).getTime() >= now.getTime() &&
      (row.scope === 'all' ||
        (row.scope === 'category' && row.category_id === categoryId) ||
        (row.scope === 'brand' && row.category_id === categoryId && row.brand_id === brandId)),
    )
    .sort((a, b) =>
      scopePriority[a.scope] - scopePriority[b.scope] ||
      periodPriority[a.period] - periodPriority[b.period] ||
      new Date(b.updated_at ?? b.updatedAt ?? b.created_at ?? b.createdAt ?? 0).getTime() -
        new Date(a.updated_at ?? a.updatedAt ?? a.created_at ?? a.createdAt ?? 0).getTime(),
    )[0];
}

export function discountedPrice(basePrice: number, discount: DiscountRow) {
  const price = Math.max(0, discount.type === 'percent'
    ? basePrice * (1 - discount.value / 100)
    : basePrice - discount.value);
  return {
    price,
    percentOff: basePrice > 0 ? (basePrice - price) / basePrice * 100 : 0,
  };
}

export function validateDiscount(
  input: { scopeType: string; categoryId?: string; brandId?: string; discountType: string; value: number },
) {
  const scope = input.scopeType.toLowerCase();
  const type = input.discountType.toLowerCase();
  if (!['all', 'category', 'brand'].includes(scope)) {
    throw new BadRequestException('Choose a valid discount target');
  }
  if (scope !== 'all' && !input.categoryId) {
    throw new BadRequestException('Choose a category for this discount');
  }
  if (scope === 'brand' && !input.brandId?.trim()) {
    throw new BadRequestException('Choose a brand for this discount');
  }
  if (!['percent', 'flat'].includes(type) || !Number.isFinite(input.value) || input.value <= 0) {
    throw new BadRequestException('Discount value must be greater than 0');
  }
  if (type === 'percent' && input.value > 100) {
    throw new BadRequestException('Percent discount cannot exceed 100');
  }
}
