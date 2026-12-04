import 'package:flutter/material.dart';

import '../core/construction_order_flow_store.dart';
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
    final order = _store.order(widget.orderId) ?? const <String, dynamic>{};
    final address = _store.address(widget.orderId) ?? const <String, String>{};
    final count = _store.quantity(widget.orderId);
    final subtotal = _store.subtotal(widget.orderId);
    final total = _store.total(widget.orderId);
    final expected =
        _store.orderDate(widget.orderId).add(const Duration(days: 3));
    final date =
        '${expected.day.toString().padLeft(2, '0')}/${expected.month.toString().padLeft(2, '0')}/${expected.year}';
    return Theme(
      data: constructionOrderTheme(context),
      child: Builder(builder: (context) {
        final cs = Theme.of(context).colorScheme;
        return Scaffold(
          backgroundColor: AppColors.ivory,
          appBar: AppBar(
              title: const Text('Delivery details'),
              backgroundColor: AppColors.ivory,
              leading:
                  BackButton(onPressed: () => Navigator.maybePop(context))),
          body: Center(
              child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 620),
                  child: ListView(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      children: [
                        _section(context, 'Order items', [
                          _row('${order['brand'] ?? 'UltraTech'} cement',
                              '$count bags'),
                          _row('Price per bag', '₹220.00'),
                          const Divider(),
                          _row('Subtotal', '₹${subtotal.toStringAsFixed(2)}'),
                          _row('Group discount (3%)',
                              '−₹${_store.discount(widget.orderId).toStringAsFixed(2)}'),
                          const Divider(),
                          _row('Total paid', '₹${total.toStringAsFixed(2)}',
                              strong: true),
                        ]),
                        _section(context, 'Deliver to', [
                          Text(address['name'] ?? 'Address contact',
                              style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: cs.primary)),
                          const SizedBox(height: 4),
                          Text(
                              '${address['address'] ?? ''}, ${address['locality'] ?? ''}',
                              style: TextStyle(color: cs.onSurfaceVariant)),
                          Text(
                              '${address['city'] ?? ''}, ${address['state'] ?? ''} ${address['pincode'] ?? ''}',
                              style: TextStyle(color: cs.onSurfaceVariant)),
                          Text('Mobile: ${address['mobile'] ?? ''}',
                              style: TextStyle(color: cs.onSurfaceVariant)),
                          if ((address['landmark'] ?? '').isNotEmpty)
                            Text('Landmark: ${address['landmark']}',
                                style: TextStyle(color: cs.onSurfaceVariant)),
                          Text('Address type: ${address['type'] ?? 'Home'}',
                              style: TextStyle(color: cs.onSurfaceVariant)),
                        ]),
                        _section(context, 'Payment information', [
                          _row(
                              'Payment method',
                              _store.paymentMethod(widget.orderId) ??
                                  'Pending'),
                          if ((_store.paymentReference(widget.orderId) ?? '')
                              .isNotEmpty)
                            _row('UPI ID',
                                _store.paymentReference(widget.orderId)!),
                          _row('Payment amount', '₹${total.toStringAsFixed(2)}',
                              strong: true),
                        ]),
                        _section(context, 'Delivery', [
                          _row('Expected delivery', date),
                          _row('Delivery partner',
                              'Will be assigned before dispatch'),
                        ]),
                        _section(context, 'Tracking', [
                          _track('Order placed', true),
                          _track('Address & payment confirmed', true),
                          _track('Packed', false),
                          _track('Out for delivery', false),
                          _track('Delivered', false),
                        ]),
                      ]))),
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
                    ...children
                  ])));
  Widget _row(String label, String value, {bool strong = false}) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
            child: Text(label,
                style: TextStyle(
                    color: strong
                        ? Theme.of(context).colorScheme.primary
                        : Theme.of(context).colorScheme.onSurfaceVariant,
                    fontWeight: strong ? FontWeight.w800 : FontWeight.w500))),
        const SizedBox(width: 12),
        Flexible(
            child: Text(value,
                textAlign: TextAlign.end,
                style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: strong ? FontWeight.w800 : FontWeight.w600)))
      ]));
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
      ]));
}
