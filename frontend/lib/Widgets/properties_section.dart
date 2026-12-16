import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/network/api_client.dart';
import '../models/property_ad.dart';
import '../ui/design_system.dart';

class PropertiesSection extends StatelessWidget {
  const PropertiesSection({
    super.key,
    required this.properties,
    this.propertyCategoryId,
  });

  final List<PropertyAd> properties;
  final String? propertyCategoryId;

  @override
  Widget build(BuildContext context) {
    if (properties.isEmpty) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 600;
        final tileHeight =
            compact ? AppDimensions.homeFeatureCardHeight : 100.0;
        final tileWidth = compact
            ? (constraints.maxWidth < 360 ? constraints.maxWidth - 119 : 241.0)
            : 268.0;
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                child: Row(
                  children: [
                    const Flexible(
                      child: Text(
                        'Featured Properties',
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
                height: tileHeight,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics(),
                  ),
                  padding: EdgeInsets.fromLTRB(
                    compact ? 8 : 16,
                    0,
                    16,
                    0,
                  ),
                  itemCount: properties.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (context, index) => _PropertyTile(
                    property: properties[index],
                    width: tileWidth,
                    height: tileHeight,
                    onTap: () =>
                        _showPropertyDetails(context, properties[index]),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _showPropertyDetails(
    BuildContext pageContext,
    PropertyAd property,
  ) =>
      showModalBottomSheet<void>(
        context: pageContext,
        isScrollControlled: true,
        backgroundColor: AppColors.surface,
        shape: const RoundedRectangleBorder(
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
        ),
        builder: (sheetContext) => SafeArea(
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
                  'Area: ${_formatArea(property.areaSqFt)} sq ft',
                  style: const TextStyle(
                    color: AppColors.captionColor,
                    fontSize: 14,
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
                FilledButton(
                  onPressed: () => _createPropertySlot(
                    pageContext,
                    sheetContext,
                    property,
                  ),
                  child: const Text('Create slot for this listing'),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
            ),
          ),
        ),
      );

  Future<void> _createPropertySlot(
    BuildContext pageContext,
    BuildContext sheetContext,
    PropertyAd property,
  ) async {
    String? categoryId = propertyCategoryId;
    if (categoryId == null || categoryId.isEmpty) {
      try {
        final response = await ApiClient.instance.get<List<dynamic>>(
          '/categories',
        );
        for (final row in response.data ?? const []) {
          if (row is Map &&
              row['slug']?.toString().toLowerCase() == 'property-buying' &&
              row['kind']?.toString().toUpperCase() != 'LISTING') {
            categoryId = (row['_id'] ?? row['id'])?.toString();
            break;
          }
        }
      } catch (_) {
        categoryId = null;
      }
    }

    if (!pageContext.mounted || !sheetContext.mounted) return;

    if (categoryId == null || categoryId.isEmpty) {
      ScaffoldMessenger.of(pageContext).showSnackBar(
        const SnackBar(
            content: Text('Properties are not available for group slots yet.')),
      );
      return;
    }

    final navigator = Navigator.of(pageContext);
    final city = property.city.trim().isNotEmpty
        ? property.city.trim()
        : property.locality.split(',').last.trim();
    final title = property.title.trim();
    final productName = title.split(RegExp(r'\s+')).length > 1
        ? title
        : '$title ${city.isEmpty ? 'Properties' : city}';
    final details = [
      property.locality,
      'Area: ${NumberFormat.decimalPattern('en_IN').format(property.areaSqFt)} sq ft',
      property.shortDescription,
    ].where((part) => part.trim().isNotEmpty).join('. ');

    Navigator.of(sheetContext).pop();
    navigator.pushNamed(
      '/slots/create',
      arguments: {
        'categoryId': categoryId,
        'categoryName': 'Properties',
        'productName': productName,
        'description':
            details.length > 300 ? details.substring(0, 300) : details,
        'city': city,
        'openCreatedSlot': true,
        'propertySummary': {
          'title': property.title,
          'locality': property.locality,
          'area': '${_formatArea(property.areaSqFt)} sq ft',
          'imageUrl': property.imageUrl,
        },
      },
    );
  }
}

class _PropertyTile extends StatelessWidget {
  const _PropertyTile({
    required this.property,
    required this.width,
    required this.height,
    required this.onTap,
  });

  final PropertyAd property;
  final double width;
  final double height;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = '${property.title}, ${property.locality}';

    return Semantics(
      key: ValueKey('featured-property-${property.id}'),
      button: true,
      label: label,
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            width: width,
            height: height,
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
                    key: ValueKey('featured-property-image-${property.id}'),
                    width: 84,
                    height: 84,
                    child: _PropertyImage(
                      property: property,
                      fit: BoxFit.cover,
                    ),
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
                      Text(
                        '${_formatArea(property.areaSqFt)} sq ft',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.captionColor,
                          fontSize: 11,
                        ),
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
  const _PropertyImage({
    required this.property,
    this.placeholderIconSize = 28,
    this.fit = BoxFit.cover,
  });

  final PropertyAd property;
  final double placeholderIconSize;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final imageUrl = property.imageUrl;
    if (imageUrl != null && imageUrl.isNotEmpty) {
      final uri = Uri.parse(apiBaseUrl).resolve(imageUrl);
return Image.network(
      uri.toString(),
      fit: fit,
      cacheWidth: (84 * MediaQuery.of(context).devicePixelRatio).toInt(),
      cacheHeight: (84 * MediaQuery.of(context).devicePixelRatio).toInt(),
      loadingBuilder: (context, image, loadingProgress) {
        if (loadingProgress == null) return image;
        return Container(
          width: 84,
          height: 84,
          decoration: BoxDecoration(
            color: AppColors.ivory,
            borderRadius: BorderRadius.circular(AppRadius.sm),
          ),
          child: const Center(
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: AppColors.emerald,
            ),
          ),
        );
      },
      errorBuilder: (_, __, ___) => _placeholder(),
    );
    }
    final asset = property.imageAsset;
    if (asset == null || asset.isEmpty) return _placeholder();
    return Image.asset(
      asset,
      fit: fit,
      errorBuilder: (_, __, ___) => _placeholder(),
    );
  }

  Widget _placeholder() => Container(
        color: AppColors.ivory,
        alignment: Alignment.center,
        child: Icon(
          property.type == 'flat'
              ? Icons.apartment_outlined
              : Icons.map_outlined,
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
