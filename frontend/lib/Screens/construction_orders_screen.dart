import 'package:flutter/material.dart';

import '../core/construction_materials.dart';
import '../core/network/api_client.dart';
import '../ui/design_system.dart';

class ConstructionOrdersScreen extends StatefulWidget {
  const ConstructionOrdersScreen({super.key});

  @override
  State<ConstructionOrdersScreen> createState() =>
      _ConstructionOrdersScreenState();
}

class _ConstructionOrdersScreenState extends State<ConstructionOrdersScreen> {
  List<Map<String, dynamic>> _orders = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await ApiClient.instance.list('/construction-orders/me');
      if (!mounted) return;
      setState(() {
        _orders = rows
            .whereType<Map>()
            .map((row) => Map<String, dynamic>.from(row))
            .toList();
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not load your construction orders.';
      });
    }
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'GROUP_BUILDING':
        return 'Group building';
      case 'FINAL_PRICE_READY':
        return 'Final price ready';
      case 'PRICE_ACCEPTED':
        return 'Price accepted';
      case 'DELIVERY_DETAILS_GIVEN':
        return 'Delivery details saved';
      case 'OUT_FOR_DELIVERY':
        return 'Out for delivery';
      case 'DELIVERED':
        return 'Delivered';
      default:
        return status;
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.ivory,
        appBar: AppBar(
          title: const Text('My orders'),
          backgroundColor: AppColors.surface,
          actions: [
            IconButton(
              tooltip: 'Refresh orders',
              onPressed: _load,
              icon: const Icon(AppIcons.refresh),
            ),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? AppStateView(
                    icon: AppIcons.alert,
                    title: 'Orders unavailable',
                    description: _error!,
                    actionLabel: 'Try again',
                    onAction: _load,
                    error: true,
                  )
                : _orders.isEmpty
                    ? const Center(
                        child:
                            Text('Your construction orders will appear here.'))
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: ListView.separated(
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          itemCount: _orders.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: AppSpacing.sm),
                          itemBuilder: (context, index) {
                            final order = _orders[index];
                            final material = ConstructionMaterial.byKey(
                                order['materialKey']?.toString());
                            return AppCard(
                              onTap: () => Navigator.pushNamed(
                                context,
                                '/construction/order-status',
                                arguments: order['_id']?.toString(),
                              ).then((_) => _load()),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(order['brand']?.toString() ?? 'Material',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.emerald)),
                                  const SizedBox(height: AppSpacing.xs),
                                  Text(
                                    '${order['quantity'] ?? 0} ${order['unit'] ?? ''} · ${material?.name ?? 'Construction Material'}',
                                  ),
                                  const SizedBox(height: AppSpacing.sm),
                                  StatusPill(
                                    label: _statusLabel(
                                        order['status']?.toString() ?? ''),
                                    color: AppColors.emerald,
                                    backgroundColor: AppColors.emeraldSoft,
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
      );
}
