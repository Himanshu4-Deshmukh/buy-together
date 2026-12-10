export const CATEGORY_FLOWS = {
  automobile: 'automobile_buying_v1',
} as const;

export function automobileBuyingFlowEnabled(value: string | undefined) {
  return value?.trim().toLowerCase() !== 'false';
}
