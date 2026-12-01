import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../core/network/api_client.dart';
import '../../ui/design_system.dart';
import 'access_screen.dart';
import '../../Services/Providers/auth.provider.dart';

class AdminConstructionOrdersScreen extends StatefulWidget {
  const AdminConstructionOrdersScreen({super.key});

  @override
  State<AdminConstructionOrdersScreen> createState() =>
      _AdminConstructionOrdersScreenState();
}

class _AdminConstructionOrdersScreenState
    extends State<AdminConstructionOrdersScreen> {
  final Map<String, TextEditingController> _discounts = {};
  final Map<String, TextEditingController> _unitPrices = {};
  List<Map<String, dynamic>> _groups = [];
  bool _loading = true;
  bool _isAdmin = false;
  String? _error;
  final Set<String> _busyGroups = {};
  final Set<String> _busyOrders = {};
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _isAdmin = AuthProvider.of(context).isAdmin;
    if (_isAdmin) _load();
  }

  @override
  void dispose() {
    for (final controller in _discounts.values) {
      controller.dispose();
    }
    for (final controller in _unitPrices.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await ApiClient.instance.list('/admin/construction-orders');
      final groups = rows
          .whereType<Map>()
          .map((row) => Map<String, dynamic>.from(row))
          .toList();
      for (final group in groups) {
        final key = group['groupKey']?.toString() ?? '';
        _discounts.putIfAbsent(
          key,
          () => TextEditingController(
            text: group['finalDiscountPercent']?.toString() ?? '5',
          ),
        );
        _unitPrices.putIfAbsent(
          key,
          () => TextEditingController(
            text: group['unitPrice']?.toString() ?? '',
          ),
        );
      }
      if (!mounted) return;
      setState(() {
        _groups = groups;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not load construction orders.';
      });
    }
  }

  Future<void> _setDiscount(Map<String, dynamic> group) async {
    final key = group['groupKey']?.toString() ?? '';
    final discount = double.tryParse(_discounts[key]?.text.trim() ?? '');
    final price = double.tryParse(_unitPrices[key]?.text.trim() ?? '');
    if (discount == null || discount <= 0 || discount > 100) {
      setState(() => _error = 'Enter a discount between 0.01 and 100%.');
      return;
    }
    if (group['unitPrice'] == null && (price == null || price <= 0)) {
      setState(() => _error = 'Enter the price per unit for this group.');
      return;
    }
    setState(() {
      _error = null;
      _busyGroups.add(key);
    });
    try {
      await ApiClient.instance.patch<Map<String, dynamic>>(
        '/admin/construction-orders/groups/${Uri.encodeComponent(key)}/discount',
        data: {
          'discountPercent': discount,
          if (group['unitPrice'] == null) 'unitPrice': price,
        },
      );
      await _load();
    } on DioException catch (error) {
      final body = error.response?.data;
      if (mounted) {
        setState(() => _error = body is Map
            ? body['message']?.toString() ?? 'Could not set the discount.'
            : 'Could not set the discount.');
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not set the discount.');
    } finally {
      if (mounted) setState(() => _busyGroups.remove(key));
    }
  }

  Future<void> _sendDelivery(Map<String, dynamic> order) async {
    final id = order['_id']?.toString() ?? '';
    setState(() => _busyOrders.add(id));
    try {
      await ApiClient.instance.patch<Map<String, dynamic>>(
        '/admin/construction-orders/$id/send-delivery',
      );
      await _load();
    } on DioException catch (error) {
      final body = error.response?.data;
      if (mounted) {
        setState(() => _error = body is Map
            ? body['message']?.toString() ?? 'Could not dispatch order.'
            : 'Could not dispatch order.');
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not dispatch order.');
    } finally {
      if (mounted) setState(() => _busyOrders.remove(id));
    }
  }

  InputDecoration _decoration(String label) => InputDecoration(
        labelText: label,
        filled: true,
        fillColor: AppColors.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.stone),
        ),
      );

  @override
  Widget build(BuildContext context) {
    if (!_isAdmin) return const AccessDeniedScreen();
    return Scaffold(
      backgroundColor: AppColors.ivory,
      appBar: AppBar(
        title: const Text('Construction orders'),
        backgroundColor: AppColors.surface,
        actions: [
          IconButton(
              onPressed: _load,
              tooltip: 'Refresh orders',
              icon: const Icon(AppIcons.refresh)),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null && _groups.isEmpty
              ? AppStateView(
                  icon: AppIcons.alert,
                  title: 'Orders unavailable',
                  description: _error!,
                  actionLabel: 'Retry',
                  onAction: _load,
                  error: true,
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    children: [
                      if (_error != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.md),
                          child: Text(_error!,
                              style: TextStyle(
                                  color: Theme.of(context).colorScheme.error)),
                        ),
                      if (_groups.isEmpty)
                        const Text('No construction orders yet.'),
                      ..._groups.map(_groupCard),
                    ],
                  ),
                ),
    );
  }

  Widget _groupCard(Map<String, dynamic> group) {
    final key = group['groupKey']?.toString() ?? '';
    final orders = (group['orders'] as List? ?? const [])
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList();
    final hasBuildingOrders =
        orders.any((order) => order['status'] == 'GROUP_BUILDING');
    final unitPrice = (group['unitPrice'] as num?)?.toDouble();
    return AppCard(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(group['categoryName']?.toString() ?? 'Construction Material',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: AppColors.emerald,
                    fontWeight: FontWeight.w800,
                  )),
          const SizedBox(height: AppSpacing.xs),
          Text('${group['brand'] ?? 'Material'} group',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: AppColors.headingColor,
                  )),
          Text(
              '${orders.length} orders · price per ${group['priceUnit'] ?? group['unit'] ?? 'unit'}'),
          if (hasBuildingOrders) ...[
            const SizedBox(height: AppSpacing.md),
            if (unitPrice == null)
              TextFormField(
                controller: _unitPrices[key],
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: _decoration(
                    'Set price per ${group['priceUnit'] ?? 'unit'}'),
              ),
            if (unitPrice == null) const SizedBox(height: AppSpacing.sm),
            TextFormField(
              controller: _discounts[key],
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: _decoration('Discount %'),
            ),
            const SizedBox(height: AppSpacing.sm),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _busyGroups.contains(key)
                    ? null
                    : () => _setDiscount(group),
                style:
                    FilledButton.styleFrom(backgroundColor: AppColors.emerald),
                child: _busyGroups.contains(key)
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text('Set final discount'),
              ),
            ),
          ],
          const Divider(height: AppSpacing.xl),
          ...orders.map(_orderRow),
        ],
      ),
    );
  }

  Widget _orderRow(Map<String, dynamic> order) {
    final id = order['_id']?.toString() ?? '';
    final delivery = order['deliveryDetails'];
    final canSend =
        order['status'] == 'DELIVERY_DETAILS_GIVEN' && delivery is Map;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
              '${order['fullName'] ?? 'Customer'} · ${order['quantity'] ?? 0} ${order['unit'] ?? ''}',
              style: const TextStyle(fontWeight: FontWeight.w700)),
          Text('Mobile: ${order['mobile'] ?? ''} · ${order['status'] ?? ''}',
              style: Theme.of(context).textTheme.bodySmall),
          if (delivery is Map) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
                '${delivery['siteAddress'] ?? ''}, ${delivery['city'] ?? ''} ${delivery['pincode'] ?? ''}',
                style: Theme.of(context).textTheme.bodySmall),
          ],
          if (canSend) ...[
            const SizedBox(height: AppSpacing.xs),
            OutlinedButton(
              onPressed:
                  _busyOrders.contains(id) ? null : () => _sendDelivery(order),
              child: _busyOrders.contains(id)
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Send delivery'),
            ),
          ],
        ],
      ),
    );
  }
}
