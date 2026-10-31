import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../core/network/api_client.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key, this.sellerMode = false});
  final bool sellerMode;
  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  List<Map<String, dynamic>> _orders = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rows = await ApiClient.instance
          .list(widget.sellerMode ? '/orders/seller' : '/orders');
      if (mounted)
        setState(() {
          _orders = rows
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
          _error = null;
        });
    } catch (_) {
      if (mounted) setState(() => _error = 'Sign in to view your orders.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _confirm(String id) async {
    try {
      await ApiClient.instance.patch('/orders/$id/confirm');
      await _load();
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not confirm this order.')));
    }
  }

  Future<void> _advance(String id, String nextStatus) async {
    try {
      await ApiClient.instance
          .patch('/orders/$id/status', data: {'orderStatus': nextStatus});
      await _load();
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not update this order.')));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xffF6F7F5),
        appBar: AppBar(
            title: Text(widget.sellerMode ? 'Seller orders' : 'My orders'),
            backgroundColor: const Color(0xffF6F7F5)),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(_error!),
                    TextButton(
                        onPressed: () => Navigator.pushNamed(context, '/'),
                        child: const Text('Log in'))
                  ]))
                : _orders.isEmpty
                    ? const Center(
                        child: Text(
                            'Your individual group orders will appear here.'))
                    : ListView.builder(
                        padding: const EdgeInsets.all(14),
                        itemCount: _orders.length,
                        itemBuilder: (_, i) => _orderCard(_orders[i])),
      );

  Widget _orderCard(Map<String, dynamic> order) {
    final campaign = order['campaignId'] is Map
        ? Map<String, dynamic>.from(order['campaignId'] as Map)
        : <String, dynamic>{};
    final product = campaign['productId'] is Map
        ? campaign['productId']['name']
        : 'Group purchase';
    final status = order['orderStatus']?.toString() ?? 'PENDING';
    final id = order['_id'].toString();
    return Card(
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 11),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.receipt_long_outlined,
                color: AppColors.primaryGreenColor),
            const SizedBox(width: 8),
            Expanded(
                child: Text(product.toString(),
                    style: const TextStyle(fontWeight: FontWeight.bold))),
            Text(status,
                style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primaryGreenColor))
          ]),
          const SizedBox(height: 8),
          if (widget.sellerMode)
            Text(
                'Customer: ${order['userId'] is Map ? (order['userId'] as Map)['fullName'] ?? 'Customer' : 'Customer'}'),
          Text(
              '${order['quantity'] ?? 1} unit · ₹${order['unitPrice'] ?? '—'} each · Total ₹${order['totalAmount'] ?? '—'}'),
          if (!widget.sellerMode && status == 'PENDING_CONFIRMATION')
            Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                    onPressed: () => _confirm(id),
                    child: const Text('Confirm purchase'))),
          if (widget.sellerMode && status == 'CONFIRMED')
            Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                    onPressed: () => _advance(id, 'PROCESSING'),
                    child: const Text('Mark processing'))),
          if (widget.sellerMode && status == 'PROCESSING')
            Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                    onPressed: () => _advance(id, 'COMPLETED'),
                    child: const Text('Mark completed'))),
        ]),
      ),
    );
  }
}
