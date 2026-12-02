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
    final categorySlug = categoryData is Map ? categoryData['slug']?.toString() : null;
    final isProperty = categorySlug == 'property-buying' || category.toLowerCase().contains('property') || category.toLowerCase().contains('flat') || category.toLowerCase().contains('plot');
    final tokenPaid = booking['tokenPaidAt'] != null;
    final discountText = pendingOrder
        ? 'Order confirmed - waiting for slot to close'
        : booking['manualDiscountReveal'] == true && !discountVisible
            ? 'Waiting for the site visit and final discount'
        : discountVisible && discount != null
            ? 'Final discount: ${discount.toStringAsFixed(2)}%'
            : 'Final discount is being finalised (by $revealBy)';

    return AppCard(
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
        Text('Site visit: ${slot is Map ? (slot['siteVisitStatus'] ?? 'Waiting for request') : 'Waiting for request'}'),
        if (booking['siteVisitRequestedAt'] != null)
          const Text('Your site visit request was sent to our team.'),
        if (slot is Map && slot['siteVisitAt'] != null)
          Text('Visit scheduled: ${formatIstInstantDate(slot['siteVisitAt']?.toString())}'),
        if (booking['discountVisible'] == true) ...[
          const SizedBox(height: AppSpacing.sm),
          Text('Token amount: ₹${slot is Map ? slot['tokenAmount'] ?? 'Not set' : 'Not set'}'),
          if (!tokenPaid && booking['demoPaymentEnabled'] == true && slot is Map && (slot['tokenAmount'] as num? ?? 0) > 0)
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Demo only: no money will be charged.'),
              Align(alignment: Alignment.centerLeft, child: TextButton(
                onPressed: () => _payDemoToken(booking),
                child: const Text('Pay token (demo)'),
              )),
            ]),
          if (tokenPaid) ...[
            const Text('Token received. Seller details are now available.'),
            if (booking['tokenPaymentMode'] == 'SIMULATED')
              Card(
                color: AppColors.surface,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Row(children: [Icon(Icons.receipt_long_outlined, color: AppColors.emeraldLight), SizedBox(width: AppSpacing.sm), Text('Demo payment receipt', style: TextStyle(fontWeight: FontWeight.w800))]),
                    const SizedBox(height: AppSpacing.sm),
                    Text('Amount: ₹${slot is Map ? slot['tokenAmount'] ?? '—' : '—'}'),
                    Text('Method: ${_paymentMethodLabel(booking['tokenPaymentMethod']?.toString())}'),
                    Text('Receipt: ${booking['tokenReceiptNumber'] ?? booking['tokenPaymentReference'] ?? '—'}'),
                    Text('Paid: ${formatIstInstantDate(booking['tokenPaidAt']?.toString())}'),
                    const SizedBox(height: AppSpacing.xs),
                    const Text('Demo receipt only. No money was charged.', style: TextStyle(color: AppColors.captionColor)),
                  ]),
                ),
              ),
            if (slot is Map && (slot['sellerName'] != null || slot['sellerPhone'] != null || slot['sellerPaymentDetails'] != null))
              Text([
                if (slot['sellerName'] != null) 'Seller: ${slot['sellerName']}',
                if (slot['sellerPhone'] != null) 'Phone: ${slot['sellerPhone']}',
                if (slot['sellerPaymentDetails'] != null) 'Payment: ${slot['sellerPaymentDetails']}',
              ].join('\n')),
            Align(alignment: Alignment.centerLeft, child: TextButton(
              onPressed: () => _reportSellerPayment(booking, 'BOOKING'),
              child: Text(booking['bookingPaymentReference'] == null ? 'Report booking payment to seller' : 'Update booking payment reference'),
            )),
            if (booking['bookingPaymentReference'] != null)
              const Text('Booking payment reference sent. Our team will update your documents.'),
            if (booking['sellerReceiptUrl'] != null)
              SelectableText('Seller receipt: ${booking['sellerReceiptUrl']}'),
            if (booking['agreementDocumentUrl'] != null)
              SelectableText('Agreement: ${booking['agreementDocumentUrl']}'),
            if (booking['agreementSigned'] == true) ...[
              const Text('Agreement signed. You can pay the remaining balance directly to the seller.'),
              Align(alignment: Alignment.centerLeft, child: TextButton(
                onPressed: () => _reportSellerPayment(booking, 'FINAL'),
                child: Text(booking['finalPaymentReference'] == null ? 'Report final payment to seller' : 'Update final payment reference'),
              )),
            ],
            if (booking['dealClosed'] == true) const Text('Deal closed.'),
          ],
        ] else if (booking['siteVisitRequestedAt'] == null && slot is Map && slot['status'] == 'CLOSED')
          Align(alignment: Alignment.centerLeft, child: TextButton(
            onPressed: () => _bookingAction(booking, 'site-visit'),
            child: const Text('Request site visit'),
          )),
      ],
      ],
      ),
    );
  }

  Future<void> _bookingAction(Map<String, dynamic> booking, String action) async {
    try {
      await ApiClient.instance.post('/bookings/${booking['_id']}/$action');
      await _load();
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not update booking: $error')));
    }
  }

  Future<void> _payDemoToken(Map<String, dynamic> booking) async {
    String method = 'UPI';
    final tokenAmount = ((booking['slotId'] as Map?)?['tokenAmount'] as num?)?.toString() ?? '—';
    final selectedMethod = await showDialog<String>(context: context, builder: (dialogContext) => StatefulBuilder(
      builder: (context, setDialogState) => AlertDialog(
        title: const Text('Pay token (demo)'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Token amount: ₹$tokenAmount'),
          const SizedBox(height: AppSpacing.xs),
          const Text('Choose a demo payment method. This will not charge money.'),
          const SizedBox(height: AppSpacing.sm),
          for (final option in const [('UPI', 'UPI'), ('CARD', 'Card'), ('BANK_TRANSFER', 'Bank transfer')])
            RadioListTile<String>(contentPadding: EdgeInsets.zero, title: Text(option.$2), value: option.$1, groupValue: method, onChanged: (value) => setDialogState(() => method = value ?? 'UPI')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, method), child: const Text('Complete demo payment')),
        ],
      ),
    ));
    if (selectedMethod == null) return;
    try {
      await ApiClient.instance.post('/bookings/${booking['_id']}/simulate-token-payment', data: {'paymentMethod': selectedMethod});
      await _load();
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Demo payment could not be recorded: $error')));
    }
  }

  String _paymentMethodLabel(String? method) => switch (method) {
    'UPI' => 'UPI',
    'CARD' => 'Card',
    'BANK_TRANSFER' => 'Bank transfer',
    _ => method ?? '—',
  };

  Future<void> _reportSellerPayment(Map<String, dynamic> booking, String paymentType) async {
    final currentReference = paymentType == 'FINAL' ? booking['finalPaymentReference'] : booking['bookingPaymentReference'];
    final controller = TextEditingController(text: currentReference?.toString());
    final reference = await showDialog<String>(context: context, builder: (dialogContext) => AlertDialog(
      title: Text(paymentType == 'FINAL' ? 'Report final payment' : 'Report booking payment'),
      content: TextField(controller: controller, decoration: const InputDecoration(labelText: 'Payment reference')),
      actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(dialogContext, controller.text.trim()), child: const Text('Save'))],
    ));
    controller.dispose();
    if (reference == null || reference.length < 3) return;
    try {
      await ApiClient.instance.patch('/bookings/${booking['_id']}/seller-payment', data: {'paymentReference': reference, 'paymentType': paymentType});
      await _load();
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not save payment reference: $error')));
    }
  }
}
