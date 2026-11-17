export const MILLISECONDS_PER_DAY = 24 * 60 * 60 * 1000;

export function effectiveFinalDiscountPercent(finalPercent: number, productCap?: number | null): number {
  return productCap == null ? finalPercent : Math.min(finalPercent, productCap);
}

export function currentDiscountPercent(
  now: Date | number,
  createdAt: Date | number,
  deadline: Date | number,
  basePercent: number,
  finalPercent: number,
): number {
  const start = new Date(createdAt).getTime();
  const end = new Date(deadline).getTime();
  const current = new Date(now).getTime();
  const lifetime = end - start;
  if (lifetime <= 0 || current >= end) return finalPercent;
  const progress = Math.min(1, Math.max(0, (current - start) / lifetime));
  return basePercent + (finalPercent - basePercent) * progress;
}

export function perDayIncreasePercent(
  createdAt: Date | number,
  deadline: Date | number,
  basePercent: number,
  finalPercent: number,
): number {
  const lifetime = new Date(deadline).getTime() - new Date(createdAt).getTime();
  if (lifetime <= 0) return 0;
  return (finalPercent - basePercent) / (lifetime / MILLISECONDS_PER_DAY);
}

export function formatDiscountPercent(value: number): string {
  return value.toFixed(2);
}
