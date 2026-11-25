import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../core/network/api_client.dart';
import '../core/utils/deadline_format.dart';
import '../ui/design_system.dart';

typedef BookingsFetcher = Future<List<dynamic>> Function();

class BookingsScreen extends StatefulWidget {
  const BookingsScreen({super.key, this.fetchBookings, this.initialBookingId});

  final BookingsFetcher? fetchBookings;
  final String? initialBookingId;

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
      if (!mounted) return;
      setState(() {
        _items = rows
            .whereType<Map>()
            .map((row) => Map<String, dynamic>.from(row))
            .toList();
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

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.ivory,
        appBar: AppBar(
          title: const Text('My bookings'),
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
                    ? const Center(
                        child: Text(
                          'Bookings appear here when a buying period ends.',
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
    final discountText = discountVisible && discount != null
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
                  '$category · Quantity ${booking['quantityPerUser'] ?? 1}',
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
