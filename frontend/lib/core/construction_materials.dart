class ConstructionMaterial {
  const ConstructionMaterial({
    required this.key,
    required this.name,
    required this.minimumQuantity,
    required this.unit,
    required this.minimumLabel,
    required this.brandOptions,
    this.orderMinimumQuantity,
    this.orderUnit,
    this.priceAliases = const [],
  });

  final String key;
  final String name;
  final int minimumQuantity;
  final String unit;
  final String minimumLabel;
  final List<String> brandOptions;
  final int? orderMinimumQuantity;
  final String? orderUnit;
  final List<String> priceAliases;

  static const all = <ConstructionMaterial>[
    ConstructionMaterial(
      key: 'cement',
      name: 'Cement',
      minimumQuantity: 100,
      unit: 'bag',
      minimumLabel: 'Min 100 bags',
      brandOptions: ['UltraTech', 'Ambuja', 'Shree', 'ACC', 'Dalmia'],
      priceAliases: ['cement'],
      orderMinimumQuantity: 100,
      orderUnit: 'bags',
    ),
    ConstructionMaterial(
      key: 'steel',
      name: 'Steel',
      minimumQuantity: 2,
      unit: 'ton',
      minimumLabel: 'Min 2 ton',
      brandOptions: [
        'Tata Tiscon',
        'JSW Neosteel',
        'SAIL TMT',
        'Jindal Panther',
      ],
      priceAliases: ['steel', 'tmt'],
      orderMinimumQuantity: 2,
      orderUnit: 'ton',
    ),
    ConstructionMaterial(
      key: 'sand',
      name: 'Sand',
      minimumQuantity: 1200,
      unit: 'cuft',
      minimumLabel: 'Min 2 trucks (1200 cuft)',
      brandOptions: [],
      priceAliases: ['sand'],
      orderMinimumQuantity: 2,
      orderUnit: 'trucks',
    ),
    ConstructionMaterial(
      key: 'aggregate',
      name: 'Aggregate',
      minimumQuantity: 1200,
      unit: 'cuft',
      minimumLabel: 'Min 1200 cuft',
      brandOptions: [],
      priceAliases: ['aggregate', 'gravel'],
      orderMinimumQuantity: 1200,
      orderUnit: 'cuft',
    ),
    ConstructionMaterial(
      key: 'bricks',
      name: 'Bricks',
      minimumQuantity: 6000,
      unit: 'brick',
      minimumLabel: 'Min 6000 bricks',
      brandOptions: ['Red bricks', 'Fly ash bricks'],
      priceAliases: ['brick'],
      orderMinimumQuantity: 6000,
      orderUnit: 'bricks',
    ),
  ];

  static ConstructionMaterial? byKey(String? key) {
    for (final material in all) {
      if (material.key == key) return material;
    }
    return null;
  }

  static ConstructionMaterial? fromSlot(Map<String, dynamic> slot) {
    final key = slot['materialKey']?.toString();
    final exact = byKey(key);
    if (exact != null) return exact;
    final name = '${slot['productName'] ?? ''} ${slot['brandModel'] ?? ''}'
        .toLowerCase();
    for (final material in all) {
      if (name.contains(material.name.toLowerCase())) return material;
    }
    return null;
  }
}
