import 'package:flutter/material.dart';

import '../core/construction_materials.dart';
import '../core/network/api_client.dart';
import '../ui/design_system.dart';
import 'steel_booking_sheet.dart';

class ConstructionMaterialsScreen extends StatefulWidget {
  const ConstructionMaterialsScreen({
    super.key,
    required this.categoryId,
    this.fetchProducts,
  });

  final String categoryId;
  final Future<List<dynamic>> Function()? fetchProducts;

  @override
  State<ConstructionMaterialsScreen> createState() =>
      _ConstructionMaterialsScreenState();
}

class _ConstructionMaterialsScreenState
    extends State<ConstructionMaterialsScreen> {
  List<Map<String, dynamic>> _products = [];
  final Map<String, double> _cementPrices = {};
  final Map<String, Map<String, dynamic>> _categoryPricing = {};
  Map<String, dynamic> _steelConfig = _mockSteelConfig();
  Map<String, dynamic>? _discountBanner;
  bool _categoryLoading = false;
  bool _loading = true;
  String? _error;
  ConstructionMaterial? _selectedMaterial;

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  Future<void> _loadProducts() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = widget.fetchProducts != null
          ? await widget.fetchProducts!()
          : await ApiClient.instance.list('/products', query: {
              'categoryId': widget.categoryId,
              'limit': 50,
            });
      List<dynamic> priceRows = const [];
      try {
        priceRows = await ApiClient.instance
            .list('/construction-orders/cement-brand-prices');
      } catch (_) {}
      try {
        final response = await ApiClient.instance.get<Map<String, dynamic>>(
          '/construction-orders/steel-config',
        );
        if (response.data != null) _steelConfig = response.data!;
      } catch (_) {
        _steelConfig = _mockSteelConfig();
      }
      if (!mounted) return;
      setState(() {
        _products = rows
            .whereType<Map>()
            .map((row) => Map<String, dynamic>.from(row))
            .toList();
        _cementPrices
          ..clear()
          ..addEntries(priceRows.whereType<Map>().map((row) {
            final price = (row['pricePerBag'] as num?)?.toDouble();
            return MapEntry(row['brand']?.toString() ?? '', price ?? 0);
          }).where((entry) => entry.key.isNotEmpty && entry.value > 0));
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error =
            'Listed prices could not be loaded. You can still book; the admin can set the group price.';
      });
    }
  }

  double? _priceFor(ConstructionMaterial material, {String? brand}) {
    final serverBrands = _selectedMaterial?.key == material.key
        ? (_categoryPricing[material.key]?['brands'] as List? ?? const [])
            .whereType<Map>()
        : const <Map>[];
    final serverPrices = serverBrands
        .where((row) => brand == null || row['name'] == brand)
        .map((row) => (row['discountedPrice'] as num?)?.toDouble())
        .whereType<double>()
        .toList();
    if (serverPrices.isNotEmpty) {
      return serverPrices.reduce((a, b) => a < b ? a : b);
    }
    if (material.key == 'cement') {
      if (brand != null) return _cementPrices[brand];
      final prices = _cementPrices.values.toList();
      return prices.isEmpty ? null : prices.reduce((a, b) => a < b ? a : b);
    }
    if (material.key == 'steel') {
      final brands =
          (_steelConfig['brands'] as List? ?? const []).whereType<Map>();
      final selected =
          brands.where((row) => brand == null || row['name'] == brand);
      final prices = selected
          .expand((row) => (row['sizes'] as List? ?? const []))
          .whereType<Map>()
          .map((size) => (size['pricePerTon'] as num?)?.toDouble())
          .whereType<double>()
          .toList();
      return prices.isEmpty ? null : prices.reduce((a, b) => a < b ? a : b);
    }
    for (final product in _products) {
      final label =
          '${product['name'] ?? ''} ${product['brand'] ?? ''}'.toLowerCase();
      final matchesMaterial = material.priceAliases.any(label.contains);
      final matchesBrand = brand == null ||
          brand == material.name ||
          label.contains(brand.toLowerCase());
      if (matchesMaterial && matchesBrand) {
        final price = (product['regularPrice'] as num?)?.toDouble();
        if (price != null && price > 0) return price;
      }
    }
    return null;
  }

  static Map<String, dynamic> _mockSteelConfig() => {
        'minimumTon': 1,
        'sizes': [8, 10, 12, 16, 20, 25, 32],
        'brands': [
          for (final name in const [
            'Tata Tiscon',
            'JSW Neosteel',
            'SAIL TMT',
            'Jindal Panther',
          ])
            {
              'name': name,
              'minOrderTon': 1,
              'sizes': [
                for (final mm in const [8, 10, 12, 16, 20, 25, 32])
                  {'mm': mm, 'pricePerTon': null},
              ],
            },
        ],
      };

  void _openBook(ConstructionMaterial material, String brand) {
    Navigator.pushNamed(context, '/construction/book', arguments: {
      'materialKey': material.key,
      'brand': brand,
      'unitPrice': _priceFor(material, brand: brand),
    });
  }

  Future<void> _openCategory(ConstructionMaterial material) async {
    setState(() {
      _selectedMaterial = material;
      _categoryLoading = true;
      _discountBanner = null;
    });
    try {
      final response = await ApiClient.instance.get<Map<String, dynamic>>(
        '/categories/${material.key}/pricing',
      );
      final data = response.data;
      if (!mounted || data == null) return;
      if (_selectedMaterial?.key != material.key) return;
      setState(() {
        _categoryPricing[material.key] = data;
        _discountBanner = data['banner'] is Map
            ? Map<String, dynamic>.from(data['banner'] as Map)
            : null;
        _categoryLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _categoryLoading = false);
    }
  }

  void _back() {
    if (_selectedMaterial != null) {
      setState(() => _selectedMaterial = null);
      return;
    }
    Navigator.maybePop(context);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.ivory,
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Back',
            icon: const Icon(AppIcons.chevronLeft),
            onPressed: _back,
          ),
          title: Text(_selectedMaterial?.name ?? 'Construction Material'),
          backgroundColor: AppColors.surface,
          actions: [
            IconButton(
              tooltip: 'My orders',
              icon: const Icon(AppIcons.orders),
              onPressed: () =>
                  Navigator.pushNamed(context, '/construction/orders'),
            ),
          ],
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: RefreshIndicator(
              onRefresh: () => _selectedMaterial == null
                  ? _loadProducts()
                  : _openCategory(_selectedMaterial!),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(AppSpacing.lg),
                children: [
                  if (_selectedMaterial == null)
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      decoration: BoxDecoration(
                        color: AppColors.gold,
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                        border: Border.all(color: AppColors.goldHairline),
                      ),
                      child: const Text(
                        'Book if you want after 7 days deliver with BIG discount',
                        style: TextStyle(
                          color: AppColors.emerald,
                          fontSize: 18,
                          height: 1.35,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  if (_selectedMaterial != null && _discountBanner != null)
                    _discountBannerCard(_selectedMaterial!, _discountBanner!),
                  if (_selectedMaterial != null)
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.goldSoft,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        border: Border.all(color: AppColors.goldHairline),
                      ),
                      child: Text(
                        _selectedMaterial!.key == 'steel'
                            ? 'Minimum order: ${(_steelConfig['minimumTon'] as num?)?.toString() ?? '1'} ton'
                            : 'Minimum order: ${_selectedMaterial!.minimumLabel.replaceFirst('Min ', '')}',
                        style: const TextStyle(
                          color: AppColors.emerald,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  const SizedBox(height: AppSpacing.md),
                  if (_loading ||
                      (_selectedMaterial != null && _categoryLoading))
                    const Padding(
                      padding: EdgeInsets.all(AppSpacing.xl),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_error != null)
                    AppStateView(
                      icon: AppIcons.alert,
                      title: 'Prices unavailable',
                      description: _error!,
                      actionLabel: 'Retry',
                      onAction: _loadProducts,
                      error: true,
                    ),
                  if (_selectedMaterial == null)
                    ...ConstructionMaterial.all.map(_materialCard)
                  else
                    ..._brandCards(_selectedMaterial!),
                ],
              ),
            ),
          ),
        ),
      );

  Widget _materialCard(ConstructionMaterial material) {
    final price = _priceFor(material);
    final steelMinimum = (_steelConfig['minimumTon'] as num?)?.toDouble() ?? 1;
    final minimumLabel = material.key == 'steel'
        ? 'Min ${steelMinimum.toStringAsFixed(steelMinimum.truncateToDouble() == steelMinimum ? 0 : 1)} ton'
        : material.minimumLabel;
    final priceLabel = price == null
        ? 'Price varies / ${material.unit}'
        : '₹${price.toStringAsFixed(2)} / ${material.unit}';
    return AppCard(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.md),
      onTap: () => _openCategory(material),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.goldSoft,
              border: Border.all(color: AppColors.goldHairline),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: const Icon(AppIcons.package, color: AppColors.emerald),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(material.name,
                    style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: AppSpacing.xs),
                Text(minimumLabel,
                    style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: AppSpacing.xs),
                Text(priceLabel,
                    style: const TextStyle(
                      color: AppColors.emeraldLight,
                      fontWeight: FontWeight.w700,
                    )),
              ],
            ),
          ),
          const Icon(AppIcons.chevronRight, color: AppColors.emerald),
        ],
      ),
    );
  }

  Widget _discountBannerCard(
      ConstructionMaterial material, Map<String, dynamic> banner) {
    final title = banner['title']?.toString();
    final validity = banner['validity']?.toString();
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: theme.colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border:
            Border.all(color: theme.colorScheme.error.withValues(alpha: 0.35)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (title != null)
          Text(title,
              style: TextStyle(
                  color: theme.colorScheme.onErrorContainer,
                  fontWeight: FontWeight.w800)),
        if (validity != null)
          Text(validity,
              style: TextStyle(color: theme.colorScheme.onErrorContainer)),
        if (banner['brandOfferExists'] == true)
          Text(
              'Special brand offers – some brands below have their own discount',
              style: TextStyle(
                  color: theme.colorScheme.onErrorContainer,
                  fontWeight: FontWeight.w700)),
      ]),
    );
  }

  Widget _discountedPrice(Map? brand, {required String unit}) {
    final oldPrice = (brand?['oldPrice'] as num?)?.toDouble();
    final newPrice = (brand?['newPrice'] as num?)?.toDouble();
    final tag = brand?['tag']?.toString();
    if (oldPrice != null && newPrice != null && tag != null) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('₹${oldPrice.toStringAsFixed(2)} / $unit',
            style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                decoration: TextDecoration.lineThrough)),
        Text('₹${newPrice.toStringAsFixed(2)} / $unit',
            style: const TextStyle(
                color: AppColors.emeraldLight, fontWeight: FontWeight.w800)),
        Container(
          margin: const EdgeInsets.only(top: AppSpacing.xs),
          padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm, vertical: 3),
          decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.errorContainer,
              borderRadius: BorderRadius.circular(20)),
          child: Text(tag,
              style: TextStyle(
                  color: Theme.of(context).colorScheme.onErrorContainer,
                  fontSize: 12,
                  fontWeight: FontWeight.w700)),
        ),
      ]);
    }
    if (newPrice == null) {
      return Text('Price set by admin / $unit',
          style: Theme.of(context).textTheme.bodyMedium);
    }
    return Text('₹${newPrice.toStringAsFixed(2)} / $unit',
        style: const TextStyle(
            color: AppColors.emeraldLight, fontWeight: FontWeight.w800));
  }

  List<Widget> _brandCards(ConstructionMaterial material) {
    if (material.key == 'steel') return _steelBrandCards();
    final brands =
        material.brandOptions.isEmpty ? [material.name] : material.brandOptions;
    return brands.map((brand) {
      final serverRows =
          (_categoryPricing[material.key]?['brands'] as List? ?? const [])
              .whereType<Map>();
      final matches = serverRows.where((row) => row['name'] == brand).toList();
      final serverBrand = matches.isEmpty ? null : matches.first;
      final price = (serverBrand?['newPrice'] as num?)?.toDouble();
      final priceLabel = price == null
          ? (material.key == 'cement'
              ? 'Price set by admin'
              : 'Price set by admin / ${material.unit}')
          : '₹${price.toStringAsFixed(2)} / ${material.key == 'cement' ? 'bag' : material.unit}';
      return AppCard(
        margin: const EdgeInsets.only(bottom: AppSpacing.sm),
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(brand,
                style: const TextStyle(
                    color: AppColors.emerald,
                    fontWeight: FontWeight.w800,
                    fontSize: 16)),
            const SizedBox(height: AppSpacing.xs),
            Text(material.minimumLabel),
            const SizedBox(height: AppSpacing.xs),
            if (serverBrand != null)
              _discountedPrice(serverBrand,
                  unit: material.key == 'cement' ? 'bag' : material.unit)
            else
              Text(priceLabel,
                  style: const TextStyle(
                      color: AppColors.emeraldLight,
                      fontWeight: FontWeight.w700)),
            const SizedBox(height: AppSpacing.sm),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                onPressed: () => _openBook(material, brand),
                style: FilledButton.styleFrom(
                    backgroundColor: AppColors.emerald,
                    foregroundColor: AppColors.surface),
                child: const Text('Book'),
              ),
            ),
          ],
        ),
      );
    }).toList();
  }

  List<Widget> _steelBrandCards() {
    final brands = ((_categoryPricing['steel']?['brands'] as List?) ??
            (_steelConfig['brands'] as List? ?? const []))
        .whereType<Map>()
        .toList();
    return brands.map((brand) {
      final name = brand['name']?.toString() ?? 'Steel brand';
      final minOrder = ((brand['minOrderTon'] ?? brand['minimumOrder']) as num?)
              ?.toDouble() ??
          1;
      final size12Options = (brand['sizes'] as List? ?? const [])
          .whereType<Map>()
          .where((size) => (size['mm'] as num?)?.toInt() == 12)
          .toList();
      final size12 = size12Options.isEmpty ? null : size12Options.first;
      final adminPricePerTon =
          (size12?['newPrice'] as num?)?.toDouble() ??
              (size12?['discountedPrice'] as num?)?.toDouble() ??
              (size12?['pricePerTon'] as num?)?.toDouble() ??
              (size12?['basePrice'] as num?)?.toDouble();
      final pricePerKg =
          adminPricePerTon == null ? null : adminPricePerTon / 1000;
      final pricePerTon = pricePerKg == null ? null : pricePerKg * 1000;
      return AppCard(
        margin: const EdgeInsets.only(bottom: AppSpacing.sm),
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(name,
                style: const TextStyle(
                    color: AppColors.emerald,
                    fontWeight: FontWeight.w800,
                    fontSize: 16)),
            const SizedBox(height: AppSpacing.xs),
            Text(
                'Min ${minOrder.toStringAsFixed(minOrder.truncateToDouble() == minOrder ? 0 : 1)} ton'),
            const SizedBox(height: AppSpacing.xs),
            Text(
              pricePerKg == null
                  ? '1 Kg Price (₹/kg): Price set by admin'
                  : '1 Kg Price (₹/kg): ₹${pricePerKg.toStringAsFixed(2)}',
              style: const TextStyle(
                color: AppColors.emeraldLight,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              pricePerTon == null
                  ? '1 Ton Price (₹/ton): Price set by admin'
                  : '1 Ton Price (₹/ton): ₹${pricePerTon.toStringAsFixed(2)}',
              style: const TextStyle(
                color: AppColors.emeraldLight,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (size12?['tag'] != null) ...[
              Container(
                margin: const EdgeInsets.only(top: AppSpacing.xs),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  size12!['tag'].toString(),
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onErrorContainer,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () async {
                  final orderId = await showModalBottomSheet<String>(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: Colors.transparent,
                    builder: (_) => SteelBookingSheet(
                      brand: Map<String, dynamic>.from(brand),
                    ),
                  );
                  if (!mounted || orderId == null || orderId.isEmpty) {
                    return;
                  }
                  await Navigator.pushNamed(
                    context,
                    '/construction/order-status',
                    arguments: orderId,
                  );
                },
                style: FilledButton.styleFrom(
                    backgroundColor: AppColors.emerald,
                    foregroundColor: AppColors.surface),
                child: const Text('Book'),
              ),
            ),
          ],
        ),
      );
    }).toList();
  }
}
