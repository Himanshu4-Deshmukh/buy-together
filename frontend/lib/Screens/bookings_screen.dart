import 'dart:async';

import 'package:flutter/material.dart';

import '../core/network/api_client.dart';
import '../core/network/workflow_realtime_client.dart';
import '../core/construction_materials.dart';
import '../core/automobile_flow.dart';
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
        value.contains('propert') ||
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
  StreamSubscription<Map<String, dynamic>>? _realtimeSubscription;
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String? _error;
  String? _respondingBookingId;

  @override
  void initState() {
    super.initState();
    unawaited(WorkflowRealtimeClient.instance.connect());
    _realtimeSubscription =
        WorkflowRealtimeClient.instance.events.listen((event) {
      if (const {
        'property:offer-ready',
        'property:offer-response',
        'token-payment:updated',
        'connection:restored',
      }.contains(event['event'])) {
        _load();
      }
    });
    _load();
  }

  @override
  void dispose() {
    _realtimeSubscription?.cancel();
    super.dispose();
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
    final automobile = booking['automobile'];
    if (automobileBuyingFlowEnabled &&
        categoryFlows.containsKey('automobile') &&
        isAutomobileCategory(categoryData) &&
        automobile is Map &&
        automobile['flowKey'] == categoryFlows['automobile']) {
      return _automobileBookingCard(booking, Map<String, dynamic>.from(automobile));
    }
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
    final categorySlug =
        categoryData is Map ? categoryData['slug']?.toString() : null;
    final isProperty = categorySlug == 'property-buying' ||
        category.toLowerCase().contains('propert') ||
        category.toLowerCase().contains('flat') ||
        category.toLowerCase().contains('plot');
    final tokenPaid = booking['tokenPaidAt'] != null;
    final offerResponse = booking['offerResponse']?.toString() ?? 'PENDING';
    final discountText = pendingOrder
        ? 'Order confirmed - waiting for slot to close'
        : booking['manualDiscountReveal'] == true && !discountVisible
            ? 'Waiting for the site visit and final discount'
            : discountVisible && discount != null
                ? 'Final discount: ${discount.toStringAsFixed(2)}%'
                : 'Final discount is being finalised (by $revealBy)';

    return Semantics(
      button: true,
      label: 'View booking details for $productName',
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: () => _showBookingDetails(booking),
        child: AppCard(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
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
              if (isProperty) ...[
                const Divider(height: AppSpacing.lg),
                Text(
                    'Site visit: ${slot is Map ? (slot['siteVisitStatus'] ?? 'Waiting for request') : 'Waiting for request'}'),
                if (booking['siteVisitRequestedAt'] != null)
                  const Text('Your site visit request was sent to our team.'),
                if (slot is Map && slot['siteVisitAt'] != null)
                  Text(
                      '${slot['siteVisitStatus'] == 'COMPLETED' ? 'Visit date' : 'Scheduled for'}: ${formatIstInstantDate(slot['siteVisitAt']?.toString())}'),
                if (booking['discountVisible'] == true) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text('Your response: ${_offerResponseLabel(offerResponse)}'),
                  if (offerResponse == 'PENDING') ...[
                    const SizedBox(height: AppSpacing.xs),
                    const Text(
                        'Review the final offer and choose whether to continue.'),
                    Wrap(
                      spacing: AppSpacing.sm,
                      children: [
                        OutlinedButton(
                          onPressed: _respondingBookingId == booking['_id']
                              ? null
                              : () => _respondToOffer(booking, 'REJECTED'),
                          child: const Text('Decline offer'),
                        ),
                        FilledButton(
                          onPressed: _respondingBookingId == booking['_id']
                              ? null
                              : () => _respondToOffer(booking, 'ACCEPTED'),
                          child: Text(_respondingBookingId == booking['_id']
                              ? 'Saving…'
                              : 'Accept offer'),
                        ),
                      ],
                    ),
                  ],
                  if (offerResponse == 'ACCEPTED' || tokenPaid) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Token payment: ${tokenPaid ? 'Paid' : 'Due · ₹${slot is Map ? slot['tokenAmount'] ?? '—' : '—'}'}',
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () => Navigator.pushNamed(
                          context,
                          '/token-payments',
                          arguments: booking['_id']?.toString(),
                        ),
                        icon: Icon(tokenPaid
                            ? Icons.receipt_long_outlined
                            : Icons.payment_outlined),
                        label: Text(
                            tokenPaid ? 'View token receipt' : 'Pay token'),
                      ),
                    ),
                  ],
                ] else if (booking['siteVisitRequestedAt'] == null &&
                    slot is Map &&
                    slot['status'] == 'CLOSED')
                  Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: () => _bookingAction(booking, 'site-visit'),
                        child: const Text('Request site visit'),
                      )),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _automobileBookingCard(
    Map<String, dynamic> booking,
    Map<String, dynamic> automobile,
  ) {
    final status = automobile['status']?.toString();
    final statusIndex = automobileFlowStatuses.indexOf(status ?? '');
    final step = statusIndex < 0 ? 0 : statusIndex;
    final bookingId = booking['_id']?.toString() ?? '';
    return Semantics(
      button: true,
      label: 'View automobile booking progress for ${booking['productName']}',
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: bookingId.isEmpty
            ? null
            : () => Navigator.pushNamed(
                  context,
                  '/bookings/$bookingId/auto',
                ),
        child: AppCard(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                booking['productName']?.toString() ?? 'Automobile booking',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: AppSpacing.xs),
              const Text('Automobile · 13-step buying journey'),
              const SizedBox(height: AppSpacing.sm),
              LinearProgressIndicator(
                value: (step + 1) / automobileFlowStatuses.length,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text('Step ${step + 1} of 13 · ${automobileFlowLabels[step]}'),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: bookingId.isEmpty
                      ? null
                      : () => Navigator.pushNamed(
                            context,
                            '/bookings/$bookingId/auto',
                          ),
                  child: const Text('View progress'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showBookingDetails(Map<String, dynamic> booking) async {
    final slot = booking['slotId'] is Map
        ? Map<String, dynamic>.from(booking['slotId'] as Map)
        : const <String, dynamic>{};
    final categoryData = booking['categoryId'];
    final category = categoryData is Map
        ? categoryData['name']?.toString() ?? 'Group booking'
        : 'Group booking';
    final product = booking['productName']?.toString() ??
        slot['productName']?.toString() ??
        'Booking';
    final discountReady = booking['discountStatus'] != 'BEING_FINALISED';
    final discount = (booking['lockedDiscountPercent'] as num?)?.toDouble();
    final finalPrice = (booking['finalPrice'] as num?)?.toDouble();
    final unitPrice = (booking['productUnitPrice'] as num?)?.toDouble() ??
        (slot['unitPrice'] as num?)?.toDouble();
    final tokenAmount = (slot['tokenAmount'] as num?)?.toDouble();
    final tokenPaid = booking['tokenPaidAt'] != null;
    final deadline = formatIstInstantDate(
      booking['slotDeadline']?.toString() ?? slot['deadline']?.toString(),
    );
    final joinedAt = formatIstInstantDate(booking['createdAt']?.toString());

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      builder: (sheetContext) => SafeArea(
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.78,
          minChildSize: 0.5,
          maxChildSize: 0.94,
          builder: (_, controller) => ListView(
            controller: controller,
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              0,
              AppSpacing.lg,
              AppSpacing.xl,
            ),
            children: [
              Text('Booking details',
                  style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: AppSpacing.lg),
              _detailSection(
                title: product,
                subtitle:
                    '$category · Quantity ${booking['quantityPerUser'] ?? 1}',
                icon: Icons.shopping_bag_outlined,
              ),
              const SizedBox(height: AppSpacing.md),
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: discountReady
                      ? AppColors.emeraldSoft
                      : AppColors.goldSoft,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        discountReady
                            ? 'Final discount'
                            : 'Final discount status',
                        style: Theme.of(context).textTheme.titleSmall),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      discountReady && discount != null
                          ? '${discount.toStringAsFixed(2)}% confirmed'
                          : 'Being finalised by ${formatIstInstantDate(booking['discountRevealAt']?.toString())}',
                      style:
                          Theme.of(context).textTheme.headlineSmall?.copyWith(
                                color: AppColors.emerald,
                                fontWeight: FontWeight.w800,
                              ),
                    ),
                    if (discountReady && finalPrice != null) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                          'Final payable amount: ₹${finalPrice.toStringAsFixed(2)}'),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text('Joining details',
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: AppSpacing.sm),
              _detailRow('Group joining deadline', deadline),
              _detailRow('You joined', joinedAt),
              _detailRow('Group members', '${slot['participantCount'] ?? '—'}'),
              _detailRow('Booking ID', booking['_id']?.toString() ?? '—'),
              _detailRow('Order status',
                  booking['fulfillmentStatus']?.toString() ?? 'Pending'),
              if (unitPrice != null)
                _detailRow(
                    'Original unit price', '₹${unitPrice.toStringAsFixed(2)}'),
              const SizedBox(height: AppSpacing.lg),
              Text('Token payment',
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: AppSpacing.sm),
              if (tokenPaid)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const _BookingInfo(
                      icon: Icons.verified_rounded,
                      message: 'Token amount paid. Your booking is confirmed.',
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    FilledButton.icon(
                      onPressed: () {
                        Navigator.of(sheetContext).pop();
                        Navigator.of(context).pushNamed(
                          '/bookings/track-order',
                          arguments: booking['_id']?.toString(),
                        );
                      },
                      icon: const Icon(Icons.local_shipping_outlined),
                      label: const Text('Track your order'),
                    ),
                  ],
                )
              else if (!discountReady)
                const _BookingInfo(
                  icon: Icons.schedule_outlined,
                  message:
                      'Token payment opens once the final discount is confirmed.',
                )
              else if (tokenAmount == null || tokenAmount <= 0)
                const _BookingInfo(
                  icon: Icons.info_outline_rounded,
                  message:
                      'The token amount will appear here when it is set by our team.',
                )
              else ...[
                _detailRow(
                    'Token amount due', '₹${tokenAmount.toStringAsFixed(2)}'),
                const SizedBox(height: AppSpacing.sm),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () {
                      Navigator.of(sheetContext).pop();
                      Navigator.of(context).pushNamed(
                        '/token-payments',
                        arguments: booking['_id']?.toString(),
                      );
                    },
                    icon: const Icon(Icons.payment_outlined),
                    label: const Text('Pay token amount'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _detailSection({
    required String title,
    required String subtitle,
    required IconData icon,
  }) =>
      Row(
        children: [
          Icon(icon, color: AppColors.emerald),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(fontWeight: FontWeight.w800)),
                Text(subtitle,
                    style: const TextStyle(color: AppColors.captionColor)),
              ],
            ),
          ),
        ],
      );

  Widget _detailRow(String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
                child: Text(label,
                    style: const TextStyle(color: AppColors.captionColor))),
            const SizedBox(width: AppSpacing.md),
            Flexible(
              child: Text(value,
                  textAlign: TextAlign.end,
                  style: const TextStyle(fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      );

  Future<void> _bookingAction(
      Map<String, dynamic> booking, String action) async {
    try {
      await ApiClient.instance.post('/bookings/${booking['_id']}/$action');
      await _load();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update booking: $error')),
        );
      }
    }
  }

  String _offerResponseLabel(String value) => switch (value) {
        'ACCEPTED' => 'Accepted',
        'REJECTED' => 'Declined',
        _ => 'Awaiting your decision',
      };

  Future<void> _respondToOffer(
    Map<String, dynamic> booking,
    String response,
  ) async {
    final id = booking['_id']?.toString();
    if (id == null) return;
    setState(() => _respondingBookingId = id);
    try {
      await ApiClient.instance.post(
        '/bookings/$id/offer-response',
        data: {'response': response},
      );
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(response == 'ACCEPTED'
              ? 'Offer accepted. Token payment is ready.'
              : 'Your response has been saved.'),
        ));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Could not save your response. Please try again.')),
        );
      }
    } finally {
      if (mounted) setState(() => _respondingBookingId = null);
    }
  }
}

class _BookingInfo extends StatelessWidget {
  const _BookingInfo({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.ivory,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.stone),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: AppColors.emerald),
            const SizedBox(width: AppSpacing.sm),
            Expanded(child: Text(message)),
          ],
        ),
      );
}
