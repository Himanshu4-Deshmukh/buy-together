import 'package:flutter/material.dart';

import '../core/construction_order_flow_store.dart';
import '../core/construction_order_totals.dart';
import '../core/construction_order_theme.dart';
import '../ui/design_system.dart';

class ConstructionDeliveryDetailsScreen extends StatefulWidget {
  const ConstructionDeliveryDetailsScreen({super.key, required this.orderId});
  final String orderId;

  @override
  State<ConstructionDeliveryDetailsScreen> createState() =>
      _ConstructionDeliveryDetailsScreenState();
}

class _ConstructionDeliveryDetailsScreenState
    extends State<ConstructionDeliveryDetailsScreen> {
  final _store = ConstructionOrderFlowStore.instance;

  double? _number(dynamic value) => value is num
      ? value.toDouble()
      : double.tryParse(value?.toString() ?? '');

  String _money(double? amount, {bool zeroIfNull = false}) => amount == null && !zeroIfNull
      ? '—'
      : '${String.fromCharCode(0x20B9)}${(amount ?? 0).toStringAsFixed(2)}';

  @override
  void initState() {
    super.initState();
    _store.addListener(_changed);
  }

  @override
  void dispose() {
    _store.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final order = _store.order(widget.orderId);
    if (order == null || order.isEmpty) {
      return Theme(
        data: constructionOrderTheme(context),
        child: Scaffold(
          backgroundColor: AppColors.ivory,
          appBar: AppBar(title: const Text('Delivery details')),
          body: const Center(child: Text('Saved order details unavailable.')),
        ),
      );
    }

    final categoryKey = order['materialKey']?.toString();
    final config = ConstructionOrderDisplayConfig.byCategory[categoryKey];
    final productName = (order['productName'] ?? order['brand'])?.toString();
    final savedQuantity = _number(order['displayQuantity']) ??
        ((_number(order['quantity']) ?? 0) *
            (_number(order['unitsPerOrder']) ?? 1) *
            (config?.quantityScale ?? 1));
    final savedUnit = order['displayUnit']?.toString() ??
        config?.unit ??
        order['unit']?.toString() ??
        '';
    final savedUnitPrice = _number(order['displayUnitPrice']) ??
        ((_number(order['baseUnitPrice']) ?? _number(order['unitPrice'])) == null
            ? null
            : (_number(order['baseUnitPrice']) ?? _number(order['unitPrice']))! *
                (config?.priceScale ?? 1));
    final discountUsed = order['discountUsed'];
    final recordedPromotionPercent = discountUsed is Map
        ? _number(discountUsed['percentOff'])
        : null;
    final discountPercent = _number(order['discountPercent']) ??
        recordedPromotionPercent ??
        _number(order['finalDiscountPercent']) ??
        0;
    final totals = savedUnitPrice == null
        ? null
        : calculateConstructionOrderTotals(
            quantity: savedQuantity,
            unitPrice: savedUnitPrice,
            discountPercent: discountPercent,
          );
    final itemLabel = (productName ?? '').trim();
    final itemTitle = itemLabel.isEmpty
        ? 'Saved item details unavailable'
        : config == null || itemLabel.toLowerCase().contains(config.label.toLowerCase())
            ? itemLabel
            : '$itemLabel ${config.label.toLowerCase()}';
    final address = order['deliveryDetails'] is Map
        ? Map<String, dynamic>.from(order['deliveryDetails'] as Map)
        : const <String, dynamic>{};
    final createdAt = DateTime.tryParse(order['createdAt']?.toString() ?? '');
    final expected = createdAt?.add(const Duration(days: 3));
    final date = expected == null
        ? '—'
        : '${expected.day.toString().padLeft(2, '0')}/${expected.month.toString().padLeft(2, '0')}/${expected.year}';
    final paymentStatus = order['paymentStatus']?.toString() ?? 'unpaid';
    final paymentAmount = _number(order['paidAmount']) ??
        _number(order['bookingTotal']) ??
        totals?.total;
    final discountAmount = totals?.discountAmount;
    final discountText = discountAmount == null || discountAmount == 0
        ? _money(discountAmount, zeroIfNull: discountPercent == 0)
        : '-${_money(discountAmount)}';
    final status = order['status']?.toString().toUpperCase() ?? '';
    final packed = ['PACKED', 'OUT_FOR_DELIVERY', 'DELIVERED'].contains(status);
    final outForDelivery = ['OUT_FOR_DELIVERY', 'DELIVERED'].contains(status);
    final delivered = status == 'DELIVERED';

    return Theme(
      data: constructionOrderTheme(context),
      child: Builder(builder: (context) {
        final cs = Theme.of(context).colorScheme;
        return Scaffold(
          backgroundColor: AppColors.ivory,
          appBar: AppBar(
            title: const Text('Delivery details'),
            backgroundColor: AppColors.ivory,
            leading: BackButton(onPressed: () => Navigator.maybePop(context)),
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                children: [
                  _section(context, 'Order items', [
                    _row(
                      'Item',
                      [
                        itemTitle,
                        if (order['sizeMm'] != null) '${order['sizeMm']} mm',
                      ].join(' · '),
                    ),
                    _row('Quantity', '${savedQuantity.toStringAsFixed(savedQuantity % 1 == 0 ? 0 : 2)}${savedUnit.isEmpty ? '' : ' $savedUnit'}'),
                    _row(
                      'Price per ${savedUnit.isEmpty ? 'unit' : savedUnit}',
                      savedUnitPrice == null ? '—' : _money(savedUnitPrice),
                    ),
                    const Divider(),
                    _row('Subtotal', _money(totals?.subtotal)),
                    _row(
                      'Discount (${discountPercent.toStringAsFixed(2)}%)',
                      discountText,
                    ),
                    const Divider(),
                    _row('Total paid', _money(paymentAmount ?? totals?.total),
                        strong: true),
                  ]),
                  _section(context, 'Deliver to', [
                    Text(
                      (address['name'] ?? order['fullName'] ?? '').toString(),
                      style: TextStyle(
                          fontWeight: FontWeight.w800, color: cs.primary),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      [address['address'], address['locality']]
                          .where((value) => value != null && '$value'.isNotEmpty)
                          .join(', '),
                      style: TextStyle(color: cs.onSurfaceVariant),
                    ),
                    Text(
                      [address['city'], address['state'], address['pincode']]
                          .where((value) => value != null && '$value'.isNotEmpty)
                          .join(', '),
                      style: TextStyle(color: cs.onSurfaceVariant),
                    ),
                    Text(
                      'Mobile: ${address['mobile'] ?? order['mobile'] ?? ''}',
                      style: TextStyle(color: cs.onSurfaceVariant),
                    ),
                    if ((address['landmark'] ?? '').toString().isNotEmpty)
                      Text('Landmark: ${address['landmark']}',
                          style: TextStyle(color: cs.onSurfaceVariant)),
                    if (address['type'] != null)
                      Text('Address type: ${address['type']}',
                          style: TextStyle(color: cs.onSurfaceVariant)),
                  ]),
                  _section(context, 'Payment information', [
                    _row('Payment status', paymentStatus),
                    if ((order['paymentId'] ?? '').toString().isNotEmpty)
                      _row('Payment reference', order['paymentId'].toString()),
                    _row('Payment amount', _money(paymentAmount), strong: true),
                  ]),
                  _section(context, 'Delivery', [
                    _row('Expected delivery', date),
                    _row('Delivery partner', 'Will be assigned before dispatch'),
                  ]),
                  _section(context, 'Tracking', [
                    _track('Order placed', createdAt != null),
                    _track('Address & payment confirmed',
                        address.isNotEmpty && paymentStatus.toLowerCase() == 'paid'),
                    _track('Packed', packed),
                    _track('Out for delivery', outForDelivery),
                    _track('Delivered', delivered),
                  ]),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _section(BuildContext context, String title, List<Widget> children) =>
      Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.md),
        child: AppCard(
          color: AppColors.sand,
          borderColor: AppColors.stone,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: Theme.of(context).colorScheme.primary)),
              const SizedBox(height: AppSpacing.md),
              ...children,
            ],
          ),
        ),
      );

  Widget _row(String label, String value, {bool strong = false}) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
              child: Text(label,
                  style: TextStyle(
                      color: strong
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                      fontWeight:
                          strong ? FontWeight.w800 : FontWeight.w500))),
          const SizedBox(width: 12),
          Flexible(
              child: Text(value,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight:
                          strong ? FontWeight.w800 : FontWeight.w600)))
        ]),
      );

  Widget _track(String title, bool done) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(children: [
          Icon(done ? Icons.check_circle : Icons.radio_button_unchecked,
              size: 20,
              color: done
                  ? Theme.of(context).colorScheme.primary
                  : Theme.of(context).colorScheme.onSurfaceVariant),
          const SizedBox(width: 10),
          Text(title,
              style: TextStyle(
                  color: done
                      ? Theme.of(context).colorScheme.primary
                      : Theme.of(context).colorScheme.onSurfaceVariant,
                  fontWeight: done ? FontWeight.w700 : FontWeight.w500))
        ]),
      );
}
