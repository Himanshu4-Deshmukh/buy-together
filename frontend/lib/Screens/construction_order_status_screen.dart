import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../core/construction_materials.dart';
import '../core/network/api_client.dart';
import '../ui/design_system.dart';

class ConstructionOrderStatusScreen extends StatefulWidget {
  const ConstructionOrderStatusScreen({
    super.key,
    required this.orderId,
    this.fetchOrder,
  });

  final String orderId;
  final Future<Map<String, dynamic>> Function(String id)? fetchOrder;

  @override
  State<ConstructionOrderStatusScreen> createState() =>
      _ConstructionOrderStatusScreenState();
}

class _ConstructionOrderStatusScreenState
    extends State<ConstructionOrderStatusScreen> {
  Map<String, dynamic>? _order;
  bool _loading = true;
  bool _busy = false;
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
      final order = widget.fetchOrder != null
          ? await widget.fetchOrder!(widget.orderId)
          : (await ApiClient.instance.get<Map<String, dynamic>>(
                  '/construction-orders/${widget.orderId}'))
              .data;
      if (order == null) throw StateError('Missing order');
      if (!mounted) return;
      setState(() {
        _order = order;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not load this order.';
      });
    }
  }

  Future<void> _acceptPrice() async {
    await _mutate(() => ApiClient.instance.patch<Map<String, dynamic>>(
          '/construction-orders/${widget.orderId}/accept-final-price',
        ));
  }

  Future<void> _confirmReceived() async {
    await _mutate(() => ApiClient.instance.patch<Map<String, dynamic>>(
          '/construction-orders/${widget.orderId}/confirm-received',
        ));
  }

  Future<void> _mutate(Future<dynamic> Function() request) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await request();
      await _load();
    } on DioException catch (error) {
      final body = error.response?.data;
      if (mounted) {
        setState(() => _error = body is Map
            ? body['message']?.toString() ?? 'Could not update order.'
            : 'Could not update order. Try again.');
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not update order. Try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _badge(String label, {required bool done, required bool active}) {
    final color = done || active ? AppColors.emerald : AppColors.bodyColor;
    final background = done
        ? AppColors.emeraldSoft
        : active
            ? AppColors.goldSoft
            : AppColors.ivory;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(
            color: done || active ? AppColors.goldHairline : AppColors.stone),
      ),
      child: Text(label,
          style: TextStyle(
              color: color, fontSize: 11, fontWeight: FontWeight.w800)),
    );
  }

  Widget _statusRow(String title, String badge, bool done, bool active) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Row(
          children: [
            Expanded(
              child: Text(title,
                  style: const TextStyle(
                      color: AppColors.headingColor,
                      fontWeight: FontWeight.w700)),
            ),
            _badge(badge, done: done, active: active),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final order = _order;
    final status = order?['status']?.toString() ?? '';
    final material =
        ConstructionMaterial.byKey(order?['materialKey']?.toString());
    final placed = order != null;
    final groupReady = status != 'GROUP_BUILDING' && status.isNotEmpty;
    final priceReady = <String>{
      'FINAL_PRICE_READY',
      'PRICE_ACCEPTED',
      'DELIVERY_DETAILS_GIVEN',
      'OUT_FOR_DELIVERY',
      'DELIVERED',
    }.contains(status);
    final addressGiven = <String>{
      'DELIVERY_DETAILS_GIVEN',
      'OUT_FOR_DELIVERY',
      'DELIVERED',
    }.contains(status);
    final delivered = status == 'DELIVERED';

    return Scaffold(
      backgroundColor: AppColors.ivory,
      appBar: AppBar(
        title: const Text('Order status'),
        backgroundColor: AppColors.surface,
        actions: [
          IconButton(
            tooltip: 'Refresh order',
            onPressed: _loading ? null : _load,
            icon: const Icon(AppIcons.refresh),
          ),
        ],
      ),
      body: _loading && order == null
          ? const Center(child: CircularProgressIndicator())
          : _error != null && order == null
              ? Center(
                  child: AppStateView(
                    icon: AppIcons.alert,
                    title: 'Order unavailable',
                    description: _error!,
                    actionLabel: 'Try again',
                    onAction: _load,
                    error: true,
                  ),
                )
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 620),
                    child: ListView(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      children: [
                        const Icon(AppIcons.checkCircle,
                            size: 58, color: AppColors.emeraldLight),
                        const SizedBox(height: AppSpacing.sm),
                        const Text('Order placed',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppColors.emerald,
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                            )),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'You joined the ${material?.name ?? 'Construction Material'} group',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        AppCard(
                          color: AppColors.surface,
                          child: Text(
                            '${order?['brand'] ?? 'Material'} · ${order?['quantity'] ?? ''} ${order?['unit'] ?? ''}',
                            style: const TextStyle(
                                color: AppColors.headingColor,
                                fontWeight: FontWeight.w800),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        AppCard(
                          child: Column(
                            children: [
                              _statusRow('Order placed', 'Done', placed, false),
                              const Divider(height: 1),
                              _statusRow(
                                'Group building',
                                groupReady ? 'Done' : 'In progress',
                                groupReady,
                                !groupReady,
                              ),
                              const Divider(height: 1),
                              _statusRow(
                                'Final discount',
                                priceReady ? 'Done' : 'Pending',
                                priceReady,
                                false,
                              ),
                              const Divider(height: 1),
                              _statusRow(
                                'Delivery',
                                delivered
                                    ? 'Done'
                                    : status == 'OUT_FOR_DELIVERY'
                                        ? 'In progress'
                                        : addressGiven
                                            ? 'Pending'
                                            : 'Pending',
                                delivered,
                                status == 'OUT_FOR_DELIVERY',
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        AppCard(
                          color: AppColors.goldSoft,
                          borderColor: AppColors.goldHairline,
                          child: const Text(
                            'We will notify you as soon as the final discount is ready.',
                            style: TextStyle(
                                color: AppColors.emerald, height: 1.4),
                          ),
                        ),
                        if (_error != null) ...[
                          const SizedBox(height: AppSpacing.md),
                          Text(_error!,
                              style: TextStyle(
                                  color: Theme.of(context).colorScheme.error)),
                        ],
                        if (priceReady) ...[
                          const SizedBox(height: AppSpacing.lg),
                          AppCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Final price',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.emerald)),
                                const SizedBox(height: AppSpacing.sm),
                                Text(
                                  '${(order?['finalDiscountPercent'] as num?)?.toStringAsFixed(2) ?? '0.00'}% discount',
                                  style: Theme.of(context).textTheme.bodyMedium,
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                Text(
                                  '₹${((order?['finalPrice'] as num?)?.toDouble() ?? 0).toStringAsFixed(2)} total',
                                  style: const TextStyle(
                                      fontSize: 20,
                                      color: AppColors.headingColor,
                                      fontWeight: FontWeight.w800),
                                ),
                                if (status == 'FINAL_PRICE_READY') ...[
                                  const SizedBox(height: AppSpacing.md),
                                  SizedBox(
                                    width: double.infinity,
                                    child: FilledButton(
                                      onPressed: _busy ? null : _acceptPrice,
                                      style: FilledButton.styleFrom(
                                          backgroundColor: AppColors.emerald),
                                      child: _busy
                                          ? const CircularProgressIndicator(
                                              color: Colors.white)
                                          : const Text('Accept final price'),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                        if (status == 'PRICE_ACCEPTED') ...[
                          const SizedBox(height: AppSpacing.md),
                          FilledButton(
                            onPressed: () async {
                              await Navigator.pushNamed(
                                context,
                                '/construction/delivery-details',
                                arguments: widget.orderId,
                              );
                              if (mounted) _load();
                            },
                            style: FilledButton.styleFrom(
                                backgroundColor: AppColors.emerald),
                            child: const Text('Give delivery address'),
                          ),
                        ],
                        if (status == 'DELIVERY_DETAILS_GIVEN')
                          const Padding(
                            padding: EdgeInsets.only(top: AppSpacing.md),
                            child: Text(
                                'Delivery details saved. We will notify you when the order is dispatched.'),
                          ),
                        if (status == 'OUT_FOR_DELIVERY') ...[
                          const SizedBox(height: AppSpacing.md),
                          FilledButton(
                            onPressed: _busy ? null : _confirmReceived,
                            style: FilledButton.styleFrom(
                                backgroundColor: AppColors.emerald),
                            child: _busy
                                ? const CircularProgressIndicator(
                                    color: Colors.white)
                                : const Text('Confirm delivery received'),
                          ),
                        ],
                        if (status == 'DELIVERED')
                          const Padding(
                            padding: EdgeInsets.only(top: AppSpacing.md),
                            child: Text('Delivery received. Thank you.'),
                          ),
                      ],
                    ),
                  ),
                ),
    );
  }
}
