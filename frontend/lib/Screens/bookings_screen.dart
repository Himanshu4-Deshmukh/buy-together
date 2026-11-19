import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../core/network/api_client.dart';
import '../ui/design_system.dart';

class BookingsScreen extends StatefulWidget {
  const BookingsScreen({super.key});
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
      final rows = await ApiClient.instance.list('/bookings/me');
      if (mounted) {
        setState(() {
          _items = rows
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
          _loading = false;
          _error = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Sign in to see your bookings.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.canvasColor,
        appBar: AppBar(
          title: const Text('My orders'),
          actions: [
            AppIconButton(
              icon: AppIcons.refresh,
              tooltip: 'Refresh orders',
              onPressed: _load,
            ),
            const SizedBox(width: AppSpacing.sm),
          ],
        ),
        bottomNavigationBar: AppBottomNavigationBar(
          currentIndex: 2,
          onTap: (index) => AppNavigation.go(context, index),
        ),
        body: _loading
            ? const AppSkeletonList(count: 4)
            : _error != null
                ? AppStateView(
                    icon: AppIcons.alert,
                    title: 'Unable to load orders',
                    description: _error,
                    actionLabel: 'Try again',
                    onAction: _load,
                    error: true,
                  )
                : _items.isEmpty
                    ? const AppStateView(
                        icon: AppIcons.orders,
                        title: 'No orders yet',
                        description:
                            'Bookings appear here automatically when a slot closes.',
                      )
                    : RefreshIndicator(
                        color: AppColors.royalBlueColor,
                        onRefresh: _load,
                        child: ListView.separated(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.lg,
                            AppSpacing.md,
                            AppSpacing.lg,
                            100,
                          ),
                          itemCount: _items.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: AppSpacing.md),
                          itemBuilder: (_, i) {
                            final booking = _items[i];
                            final category = booking['categoryId'] is Map
                                ? booking['categoryId']['name']
                                : 'Group booking';
                            final discount =
                                (booking['lockedDiscountPercent'] as num?)
                                        ?.toDouble() ??
                                    1.0;
                            final price = booking['finalPrice'];
                            return _orderCard(
                              productName:
                                  booking['productName']?.toString() ??
                                      'Booking',
                              category: category?.toString() ?? 'Group booking',
                              quantity: booking['quantityPerUser'] ?? 1,
                              price: price,
                              discount: discount,
                            );
                          },
                        ),
                      ),
      );

  Widget _orderCard({
    required String productName,
    required String category,
    required dynamic quantity,
    required dynamic price,
    required double discount,
  }) =>
      AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.successSoft,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: const Icon(
                    AppIcons.checkCircle,
                    color: AppColors.successColor,
                    size: 22,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        productName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        '$category · Quantity $quantity',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                if (price != null)
                  Text(
                    '₹${price.toString()}',
                    style: const TextStyle(
                      color: AppColors.navyColor,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: AppColors.tealSoft,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
              child: Text(
                '${discount.toStringAsFixed(2)}% off locked',
                style: const TextStyle(
                  color: AppColors.tealAccent,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      );
}
