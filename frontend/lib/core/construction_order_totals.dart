class ConstructionOrderDisplayConfig {
  const ConstructionOrderDisplayConfig({
    required this.label,
    required this.unit,
    this.quantityScale = 1,
    this.priceScale = 1,
  });

  final String label;
  final String unit;
  final double quantityScale;
  final double priceScale;

  static const byCategory = <String, ConstructionOrderDisplayConfig>{
    'cement': ConstructionOrderDisplayConfig(label: 'Cement', unit: 'bag'),
    'steel': ConstructionOrderDisplayConfig(label: 'Steel', unit: 'tonne'),
    'bricks': ConstructionOrderDisplayConfig(label: 'Bricks', unit: 'brick'),
    'sand': ConstructionOrderDisplayConfig(
      label: 'Sand',
      unit: 'brass',
      quantityScale: 0.01,
      priceScale: 100,
    ),
    'aggregate': ConstructionOrderDisplayConfig(label: 'Aggregate', unit: 'cu ft'),
  };
}

class ConstructionOrderTotals {
  const ConstructionOrderTotals({
    required this.subtotal,
    required this.discountAmount,
    required this.total,
  });

  final double subtotal;
  final double discountAmount;
  final double total;
}

ConstructionOrderTotals calculateConstructionOrderTotals({
  required double quantity,
  required double unitPrice,
  required double discountPercent,
}) {
  final subtotal = quantity * unitPrice;
  final discountAmount = subtotal * discountPercent / 100;
  return ConstructionOrderTotals(
    subtotal: subtotal,
    discountAmount: discountAmount,
    total: subtotal - discountAmount,
  );
}
