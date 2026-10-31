export interface PriceTierValue {
  buyers: number;
  unitPrice: number;
}

/** Returns the most favorable tier unlocked by the current eligible buyer count. */
export function selectPriceTier(tiers: PriceTierValue[], eligibleBuyers: number): PriceTierValue | undefined {
  return [...tiers]
    .filter((tier) => tier.buyers <= eligibleBuyers)
    .sort((a, b) => b.buyers - a.buyers)[0];
}
