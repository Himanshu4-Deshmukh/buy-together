import 'package:flutter/material.dart';

import '../core/network/api_client.dart';
import '../ui/design_system.dart';

class OrderTrackingScreen extends StatefulWidget {
  const OrderTrackingScreen({super.key, required this.bookingId});

  final String bookingId;

  @override
  State<OrderTrackingScreen> createState() => _OrderTrackingScreenState();
}

class _OrderTrackingScreenState extends State<OrderTrackingScreen> {
  Map<String, dynamic>? _booking;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final response = await ApiClient.instance.get<Map<String, dynamic>>(
        '/bookings/${widget.bookingId}',
      );
      if (mounted) setState(() => _booking = response.data);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not load order tracking.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final booking = _booking;
    return Scaffold(
      backgroundColor: AppColors.ivory,
      appBar: AppBar(title: const Text('Track your order')),
      body: booking == null
          ? _error == null
              ? const Center(child: CircularProgressIndicator())
              : AppStateView(
                  icon: AppIcons.alert,
                  title: 'Tracking unavailable',
                  description: _error!,
                  actionLabel: 'Try again',
                  onAction: _load,
                  error: true,
                )
          : _content(context, booking),
    );
  }

  Widget _content(BuildContext context, Map<String, dynamic> booking) {
    final slot = booking['slotId'] is Map
        ? Map<String, dynamic>.from(booking['slotId'] as Map)
        : const <String, dynamic>{};
    final status = booking['fulfillmentStatus']?.toString() ?? 'PENDING';
    final product = booking['productName']?.toString() ?? 'Your order';
    const states = [
      ('Order confirmed', 'CONFIRMED'),
      ('Paid to seller', 'PAID_TO_SELLER'),
      ('Dispatched', 'DISPATCHED'),
      ('Out for delivery', 'OUT_FOR_DELIVERY'),
      ('Delivered', 'DELIVERED'),
    ];
    final active = switch (status) {
      'DELIVERED' => 4,
      'OUT_FOR_DELIVERY' => 3,
      'DISPATCHED' => 2,
      'PAID_TO_SELLER' => 1,
      'CONFIRMED' => 0,
      _ => -1,
    };
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        AppCard(
          child: Row(children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppColors.emeraldSoft,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: const Icon(Icons.inventory_2_outlined,
                  color: AppColors.emerald),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(product,
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                  Text(
                      'Group booking · ${slot['city'] ?? 'Delivery updates pending'}',
                      style: const TextStyle(color: AppColors.captionColor)),
                ],
              ),
            ),
          ]),
        ),
        const SizedBox(height: AppSpacing.lg),
        for (var index = 0; index < states.length; index++) ...[
          _TrackingStep(
            title: states[index].$1,
            state: index < active
                ? _TrackingState.done
                : index == active
                    ? _TrackingState.current
                    : _TrackingState.pending,
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        const SizedBox(height: AppSpacing.md),
        const _TrackingNotice(),
      ],
    );
  }
}

enum _TrackingState { done, current, pending }

class _TrackingStep extends StatelessWidget {
  const _TrackingStep({required this.title, required this.state});
  final String title;
  final _TrackingState state;

  @override
  Widget build(BuildContext context) {
    final done = state == _TrackingState.done;
    final current = state == _TrackingState.current;
    final label = done
        ? 'Done'
        : current
            ? 'In progress'
            : 'Pending';
    return AppCard(
      child: Row(children: [
        Icon(done ? Icons.check_circle_rounded : Icons.circle_outlined,
            color: done ? AppColors.success : AppColors.captionColor),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
            child: Text(title,
                style: const TextStyle(fontWeight: FontWeight.w700))),
        Container(
          padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm, vertical: 3),
          decoration: BoxDecoration(
            color: done
                ? AppColors.successSoft
                : current
                    ? AppColors.goldSoft
                    : AppColors.ivory,
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
          child: Text(label),
        ),
      ]),
    );
  }
}

class _TrackingNotice extends StatelessWidget {
  const _TrackingNotice();
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.emeraldSoft,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: const Text('You will get an alert in Updates at every step.'),
      );
}
