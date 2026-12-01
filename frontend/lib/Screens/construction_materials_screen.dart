import 'package:flutter/material.dart';

import '../core/construction_materials.dart';
import '../core/network/api_client.dart';
import '../ui/design_system.dart';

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
      if (!mounted) return;
      setState(() {
        _products = rows
            .whereType<Map>()
            .map((row) => Map<String, dynamic>.from(row))
            .toList();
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

  void _openBook(ConstructionMaterial material, String brand) {
    Navigator.pushNamed(context, '/construction/book', arguments: {
      'materialKey': material.key,
      'brand': brand,
      'unitPrice': _priceFor(material, brand: brand),
    });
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
            child: ListView(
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
                if (_selectedMaterial != null)
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.goldSoft,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(color: AppColors.goldHairline),
                    ),
                    child: Text(
                      'Minimum order: ${_selectedMaterial!.minimumLabel.replaceFirst('Min ', '')}',
                      style: const TextStyle(
                        color: AppColors.emerald,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                const SizedBox(height: AppSpacing.md),
                if (_loading)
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
      );

  Widget _materialCard(ConstructionMaterial material) {
    final price = _priceFor(material);
    final priceLabel = price == null
        ? 'Price varies / ${material.unit}'
        : '₹${price.toStringAsFixed(2)} / ${material.unit}';
    return AppCard(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.md),
      onTap: () => setState(() => _selectedMaterial = material),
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
                Text(material.minimumLabel,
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

  List<Widget> _brandCards(ConstructionMaterial material) {
    final brands =
        material.brandOptions.isEmpty ? [material.name] : material.brandOptions;
    return brands.map((brand) {
      final price = _priceFor(material, brand: brand);
      final priceLabel = price == null
          ? 'Price set by admin / ${material.unit}'
          : '₹${price.toStringAsFixed(2)} / ${material.unit}';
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
                  fontSize: 16,
                )),
            const SizedBox(height: AppSpacing.xs),
            Text(material.minimumLabel),
            const SizedBox(height: AppSpacing.xs),
            Text(priceLabel,
                style: const TextStyle(
                  color: AppColors.emeraldLight,
                  fontWeight: FontWeight.w700,
                )),
            const SizedBox(height: AppSpacing.sm),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                onPressed: () => _openBook(material, brand),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.emerald,
                  foregroundColor: AppColors.surface,
                ),
                child: const Text('Book'),
              ),
            ),
          ],
        ),
      );
    }).toList();
  }
}
