import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/network/api_client.dart';
import '../core/utils/price_format.dart';
import '../models/property_ad.dart';
import '../ui/design_system.dart';

class PropertiesSection extends StatelessWidget {
  const PropertiesSection({super.key, required this.properties});

  final List<PropertyAd> properties;

  @override
  Widget build(BuildContext context) {
    if (properties.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 2, 18, 12),
            child: Row(
              children: [
                const Flexible(
                  child: Text(
                    'Featured properties',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.headingColor,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    border: Border.all(color: AppColors.stone),
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: const Text(
                    'Sponsored',
                    style: TextStyle(
                      color: AppColors.bodyColor,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: _tileHeight(context),
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              itemCount: properties.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (context, index) => _PropertyTile(
                property: properties[index],
                onTap: () => _showPropertyDetails(context, properties[index]),
              ),
            ),
          ),
        ],
      ),
    );
  }

  double _tileHeight(BuildContext context) =>
      (100 * MediaQuery.textScalerOf(context).scale(1))
          .clamp(100, 220)
          .toDouble();

  Future<void> _showPropertyDetails(
    BuildContext context,
    PropertyAd property,
  ) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
    ),
    builder: (context) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: _PropertyImage(
                  property: property,
                  placeholderIconSize: 40,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              property.title,
              style: const TextStyle(
                color: AppColors.headingColor,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            _locality(property),
            const SizedBox(height: AppSpacing.sm),
            Text(
              '${formatPriceInr(property.priceInr)} · ${_formatArea(property.areaSqFt)} sq ft',
              style: const TextStyle(
                color: AppColors.emerald,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              property.description,
              style: const TextStyle(
                color: AppColors.bodyColor,
                fontSize: 14,
                height: 1.45,
              ),
            ),
            if (property.isSample) ...[
              const SizedBox(height: AppSpacing.md),
              const Text(
                'Sample listing',
                style: TextStyle(
                  color: AppColors.captionColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            OutlinedButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
          ],
        ),
      ),
    ),
  );
}

class _PropertyTile extends StatelessWidget {
  const _PropertyTile({required this.property, required this.onTap});

  final PropertyAd property;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label =
        '${property.title}, ${property.locality}, ${_spokenPrice(property.priceInr)}';

    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            width: 268,
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.stone),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  child: SizedBox(
                    width: 84,
                    height: 84,
                    child: _PropertyImage(property: property),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        property.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.headingColor,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      _locality(property),
                      Text(
                        property.shortDescription,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.bodyColor,
                          fontSize: 11,
                          height: 1.2,
                        ),
                      ),
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              formatPriceInr(property.priceInr),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.emerald,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const Text(
                            ' · ',
                            style: TextStyle(
                              color: AppColors.captionColor,
                              fontSize: 11,
                            ),
                          ),
                          Flexible(
                            child: Text(
                              '${_formatArea(property.areaSqFt)} sq ft',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.captionColor,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PropertyImage extends StatelessWidget {
  const _PropertyImage({required this.property, this.placeholderIconSize = 28});

  final PropertyAd property;
  final double placeholderIconSize;

  @override
  Widget build(BuildContext context) {
    final imageUrl = property.imageUrl;
    if (imageUrl != null && imageUrl.isNotEmpty) {
      final uri = Uri.parse(apiBaseUrl).resolve(imageUrl);
      return Image.network(
        uri.toString(),
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _placeholder(),
      );
    }
    final asset = property.imageAsset;
    if (asset == null || asset.isEmpty) return _placeholder();
    return Image.asset(
      asset,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => _placeholder(),
    );
  }

  Widget _placeholder() => Container(
    color: AppColors.ivory,
    alignment: Alignment.center,
    child: Icon(
      property.type == 'flat' ? Icons.apartment_outlined : Icons.map_outlined,
      size: placeholderIconSize,
      color: AppColors.captionColor,
    ),
  );
}

Widget _locality(PropertyAd property) => Row(
  children: [
    const Icon(AppIcons.mapPin, size: 12, color: AppColors.captionColor),
    const SizedBox(width: AppSpacing.xs),
    Expanded(
      child: Text(
        property.locality,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: AppColors.captionColor, fontSize: 10),
      ),
    ),
  ],
);

String _formatArea(int area) =>
    NumberFormat.decimalPattern('en_IN').format(area);

String _spokenPrice(int price) {
  if (price >= 10000000) {
    return '${_spokenAmount(price / 10000000)} crore rupees';
  }
  if (price >= 100000) {
    return '${_spokenAmount(price / 100000)} lakh rupees';
  }
  return '$price rupees';
}

String _spokenAmount(double amount) =>
    amount.toStringAsFixed(amount.truncateToDouble() == amount ? 0 : 1);
