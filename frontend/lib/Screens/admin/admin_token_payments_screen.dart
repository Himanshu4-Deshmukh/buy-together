import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../ui/design_system.dart';
import '../../core/network/workflow_realtime_client.dart';
import 'admin_api.dart';
import 'admin_error.dart';
import 'admin_guard.dart';
import 'admin_navigation.dart';

class AdminTokenPaymentsScreen extends StatelessWidget {
  const AdminTokenPaymentsScreen({super.key, this.api});
  final AdminApi? api;

  @override
  Widget build(BuildContext context) => AdminGuard(
        child: _TokenPaymentsContent(api: api ?? defaultAdminApi),
      );
}

class _TokenPaymentsContent extends StatefulWidget {
  const _TokenPaymentsContent({required this.api});
  final AdminApi api;

  @override
  State<_TokenPaymentsContent> createState() => _TokenPaymentsContentState();
}

class _TokenPaymentsContentState extends State<_TokenPaymentsContent> {
  StreamSubscription<Map<String, dynamic>>? _realtimeSubscription;
  bool _loading = true;
  String? _error;
  String _mode = '';
  List<Map<String, dynamic>> _payments = [];

  @override
  void initState() {
    super.initState();
    unawaited(WorkflowRealtimeClient.instance.connect());
    _realtimeSubscription =
        WorkflowRealtimeClient.instance.events.listen((event) {
      if (event['event'] == 'token-payment:updated' ||
          event['event'] == 'connection:restored') {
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
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final response = await widget.api.get('/admin/token-payments', query: {
        'page': 1,
        'limit': 50,
        if (_mode.isNotEmpty) 'mode': _mode,
      });
      if (!mounted) return;
      setState(() {
        _payments = (response['items'] as List? ?? const [])
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = adminErrorMessage(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Token Payments'),
          actions: [
            IconButton(
              tooltip: 'Refresh payments',
              onPressed: _load,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        bottomNavigationBar: const AdminNavigation(currentIndex: 5),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.sm,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 920),
                  child: DropdownButtonFormField<String>(
                    initialValue: _mode,
                    decoration: const InputDecoration(
                      labelText: 'Payment type',
                      prefixIcon: Icon(Icons.filter_alt_outlined),
                    ),
                    items: const [
                      DropdownMenuItem(value: '', child: Text('All payments')),
                      DropdownMenuItem(
                        value: 'SIMULATED',
                        child: Text('Demo payments'),
                      ),
                      DropdownMenuItem(
                        value: 'MANUAL',
                        child: Text('Manually confirmed'),
                      ),
                      DropdownMenuItem(
                        value: 'RAZORPAY',
                        child: Text('Razorpay payments'),
                      ),
                    ],
                    onChanged: (value) {
                      setState(() => _mode = value ?? '');
                      _load();
                    },
                  ),
                ),
              ),
            ),
            Expanded(child: _body(context)),
          ],
        ),
      );

  Widget _body(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return AdminLoadFailure(message: _error!, onRetry: _load);
    }
    if (_payments.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(AppSpacing.lg),
          child: Text('Token payments will appear here when received.'),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 920),
          child: ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(AppSpacing.lg),
            itemCount: _payments.length,
            separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.md),
            itemBuilder: (context, index) =>
                _paymentCard(context, _payments[index]),
          ),
        ),
      ),
    );
  }

  Widget _paymentCard(BuildContext context, Map<String, dynamic> payment) {
    final customer = payment['userId'] is Map
        ? Map<String, dynamic>.from(payment['userId'])
        : const <String, dynamic>{};
    final slot = payment['slotId'] is Map
        ? Map<String, dynamic>.from(payment['slotId'])
        : const <String, dynamic>{};
    final category = payment['categoryId'] is Map
        ? Map<String, dynamic>.from(payment['categoryId'])
        : const <String, dynamic>{};
    final demo = payment['tokenPaymentMode'] == 'SIMULATED';
    final paidAt = DateTime.tryParse(payment['tokenPaidAt']?.toString() ?? '');
    final paidAmount =
        payment['tokenPaidAmount'] as num? ?? slot['tokenAmount'] as num?;
    final amount = paidAmount?.toStringAsFixed(2) ?? 'Not recorded';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    customer['fullName']?.toString() ?? 'Customer',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                Chip(
                  label: Text(demo ? 'Demo' : 'Received'),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            if (customer['email'] != null) Text(customer['email'].toString()),
            if (customer['phone'] != null) Text(customer['phone'].toString()),
            const Divider(height: AppSpacing.lg),
            Text(
              slot['productName']?.toString() ??
                  payment['productName']?.toString() ??
                  'Properties booking',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            Text(
              '${category['name'] ?? 'Properties'} · ${slot['city'] ?? 'Location not set'}',
            ),
            const SizedBox(height: AppSpacing.sm),
            Text('Token amount: ₹$amount'),
            Text(
                'Payment method: ${_method(payment['tokenPaymentMethod']?.toString(), demo)}'),
            Text(
                'Receipt reference: ${payment['tokenReceiptNumber'] ?? payment['tokenPaymentReference'] ?? '—'}'),
            Text(
                'Received: ${paidAt == null ? 'Time unavailable' : DateFormat('dd MMM yyyy, hh:mm a', 'en_IN').format(paidAt.toLocal())}'),
            if (demo)
              const Padding(
                padding: EdgeInsets.only(top: AppSpacing.xs),
                child: Text(
                  'Simulated payment · no money was charged',
                  style: TextStyle(color: AppColors.captionColor),
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _method(String? value, bool demo) => switch (value) {
        'UPI' => 'UPI',
        'CARD' => 'Card',
        'BANK_TRANSFER' => 'Bank transfer',
        _ => demo ? 'Demo' : 'Manual confirmation',
      };
}
