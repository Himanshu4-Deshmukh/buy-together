import 'package:flutter/material.dart';

import '../core/network/api_client.dart';
import '../core/construction_materials.dart';
import '../core/utils/deadline_format.dart';
import '../ui/design_system.dart';

typedef BookingsFetcher = Future<List<dynamic>> Function();

class BookingsScreen extends StatefulWidget {
  const BookingsScreen({
    super.key,
    this.fetchBookings,
    this.initialBookingId,
    this.categoryKey,
  });

  final BookingsFetcher? fetchBookings;
  final String? initialBookingId;

  /// One of automobile, flat_plot, electronics, or construction.
  /// Null keeps the original all-category bookings page.
  final String? categoryKey;

  static const categoryNames = <String, String>{
    'automobile': 'Automobile',
    'flat_plot': 'Flat & Plot',
    'electronics': 'Electronics',
    'construction': 'Construction',
  };

  static String? keyForCategoryName(String? name) {
    final value = name?.trim().toLowerCase();
    if (value == null || value.isEmpty) return null;
    if (value.contains('automobile')) return 'automobile';
    if (value == 'flat' ||
        value.contains('property') ||
        value.contains('plot')) {
      return 'flat_plot';
    }
    if (value.contains('electronic')) return 'electronics';
    if (value.contains('construction')) return 'construction';
    return null;
  }

  static String? routeForCategoryName(String? name) {
    final key = keyForCategoryName(name);
    return key == null ? null : '/bookings/$key';
  }

  @override
  State<BookingsScreen> createState() => _BookingsScreenState();
}

class _BookingsScreenState extends State<BookingsScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rows = widget.fetchBookings == null
          ? await ApiClient.instance.list('/bookings/me')
          : await widget.fetchBookings!();
      final items = rows
          .whereType<Map>()
          .map((row) => Map<String, dynamic>.from(row))
          .where((row) =>
              widget.categoryKey == null ||
              BookingsScreen.keyForCategoryName(_categoryName(row)) ==
                  widget.categoryKey)
          .toList();
      if (widget.categoryKey == 'construction' &&
          widget.fetchBookings == null) {
        final joined = await ApiClient.instance.list('/slots/mine', query: {
          'limit': 50,
        });
        for (final row in joined.whereType<Map>()) {
          final slot = Map<String, dynamic>.from(row);
          final categoryName = slot['categoryName']?.toString() ?? '';
          if (slot['status'] != 'OPEN' ||
              !categoryName.toLowerCase().contains('construction material')) {
            continue;
          }
          final material = ConstructionMaterial.fromSlot(slot);
          final deadline =
              DateTime.tryParse(slot['deadline']?.toString() ?? '');
          if (material == null || deadline == null) continue;
          final unitPrice = (slot['unitPrice'] as num?)?.toDouble();
          items.add({
            ...slot,
            'productName': slot['productName'] ?? material.name,
            'quantityPerUser': slot['quantityPerUser'],
            'productUnitPrice': unitPrice,
            'discountStatus': 'BEING_FINALISED',
            'isPendingOrder': true,
            'discountRevealAt':
                deadline.add(const Duration(days: 7)).toUtc().toIso8601String(),
            'categoryId': {'name': 'Construction Material'},
            'slotId': {
              'materialKey': material.key,
              'brandModel': slot['brandModel'],
              'unitPrice': unitPrice,
            },
          });
        }
      }
      if (!mounted) return;
      setState(() {
        _items = items;
        final initialId = widget.initialBookingId;
        if (initialId != null) {
          _items.sort((a, b) =>
              (b['_id']?.toString() == initialId ? 1 : 0) -
              (a['_id']?.toString() == initialId ? 1 : 0));
        }
        _loading = false;
        _error = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Sign in to see your bookings.';
      });
    }
  }

  static String? _categoryName(Map<String, dynamic> booking) {
    final category = booking['categoryId'];
    return category is Map ? category['name']?.toString() : null;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.ivory,
        appBar: AppBar(
          title: Text(
            widget.categoryKey == null
                ? 'My bookings'
                : widget.categoryKey == 'construction'
                    ? 'My orders'
                    : 'My Booking - ${BookingsScreen.categoryNames[widget.categoryKey] ?? 'Category'}',
          ),
          backgroundColor: AppColors.surface,
          actions: [
            IconButton(
              onPressed: _load,
              tooltip: 'Refresh bookings',
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: _loading
            ? const AppSkeletonList(count: 4)
            : _error != null
                ? AppStateView(
                    icon: AppIcons.alert,
                    title: 'Unable to load bookings',
                    description: _error,
                    actionLabel: 'Try again',
                    onAction: _load,
                    error: true,
                  )
                : _items.isEmpty
                    ? Center(
                        child: Text(
                          widget.categoryKey == 'construction'
                              ? 'Construction orders appear here when a buying period ends.'
                              : 'Bookings appear here when a buying period ends.',
                        ),
                      )
                    : RefreshIndicator(
                        color: AppColors.emeraldLight,
                        onRefresh: _load,
                        child: ListView.separated(
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          itemCount: _items.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: AppSpacing.sm),
                          itemBuilder: (context, index) =>
                              _bookingCard(_items[index]),
                        ),
                      ),
      );

  Widget _bookingCard(Map<String, dynamic> booking) {
    final categoryData = booking['categoryId'];
    final category = categoryData is Map
        ? categoryData['name']?.toString() ?? 'Group booking'
        : 'Group booking';
    final bookingName = booking['productName']?.toString() ?? 'Booking';
    final slot = booking['slotId'];
    final material = slot is Map
        ? ConstructionMaterial.byKey(slot['materialKey']?.toString())
        : null;
    final unitPrice = (booking['productUnitPrice'] as num?)?.toDouble();
    final brand =
        slot is Map ? slot['brandModel']?.toString().trim() ?? '' : '';
    final productName = brand.isNotEmpty &&
            !bookingName.toLowerCase().contains(brand.toLowerCase())
        ? '$bookingName $brand'
        : bookingName;
    final discountVisible = booking['discountStatus'] != 'BEING_FINALISED';
    final discount = (booking['lockedDiscountPercent'] as num?)?.toDouble();
    final price = (booking['finalPrice'] as num?)?.toDouble();
    final revealBy = formatIstInstantDate(
      booking['discountRevealAt']?.toString(),
    );
    final pendingOrder = booking['isPendingOrder'] == true;
    final discountText = pendingOrder
        ? 'Order confirmed - waiting for slot to close'
        : discountVisible && discount != null
            ? 'Final discount: ${discount.toStringAsFixed(2)}%'
            : 'Final discount is being finalised (by $revealBy)';

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.event_available,
            color: AppColors.emeraldLight,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  productName,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  '$category · Quantity ${booking['quantityPerUser'] ?? 1}${material == null ? '' : ' ${material.unit}'}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  discountText,
                  style: const TextStyle(
                    color: AppColors.emeraldLight,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (material != null && unitPrice != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Unit price: ₹${unitPrice.toStringAsFixed(2)} / ${material.unit}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Delivery date: ${formatIstInstantDate(booking['discountRevealAt']?.toString())}',
                    style: const TextStyle(
                      color: AppColors.emeraldLight,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
                if (discountVisible && price != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Final price: ₹${price.toStringAsFixed(2)}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
