import { selectPriceTier } from './price-tier.util';

describe('selectPriceTier', () => {
  const tiers = [
    { buyers: 5, unitPrice: 26000 },
    { buyers: 10, unitPrice: 24000 },
    { buyers: 20, unitPrice: 22500 },
  ];

  it('returns no price before the first tier is reached', () => {
    expect(selectPriceTier(tiers, 4)).toBeUndefined();
  });

  it('returns the highest unlocked tier', () => {
    expect(selectPriceTier(tiers, 13)).toEqual({ buyers: 10, unitPrice: 24000 });
  });

  it('uses the largest tier at maximum participation', () => {
    expect(selectPriceTier(tiers, 20)).toEqual({ buyers: 20, unitPrice: 22500 });
  });
});
