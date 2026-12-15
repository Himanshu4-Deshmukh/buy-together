import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/network/api_client.dart';
import '../core/network/workflow_realtime_client.dart';
import '../ui/design_system.dart';

class OrderTrackingScreen extends StatefulWidget {
  const OrderTrackingScreen({super.key, required this.bookingId});

  final String bookingId;

  @override
  State<OrderTrackingScreen> createState() => _OrderTrackingScreenState();
}

class _OrderTrackingScreenState extends State<OrderTrackingScreen> {
  static const _vehicleSteps = [
    'Final Discount',
    'Documents Submission',
    'Token Payment',
    'Showroom Visit',
    'Down Payment',
    'Paperwork & Documentation',
    'Vehicle Delivery',
  ];

  Map<String, dynamic>? _booking;
  String? _error;
  StreamSubscription<Map<String, dynamic>>? _realtimeSubscription;

  @override
  void initState() {
    super.initState();
    unawaited(WorkflowRealtimeClient.instance.connect());
    _realtimeSubscription = WorkflowRealtimeClient.instance.events.listen((event) {
      final data = event['data'];
      if (event['event'] == 'connection:restored' ||
          (event['event'] == 'vehicle-booking:progress-updated' &&
              data is Map &&
              data['bookingId']?.toString() == widget.bookingId)) {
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
      final response = await ApiClient.instance.get<Map<String, dynamic>>(
        '/bookings/${widget.bookingId}',
      );
      if (mounted) {
        setState(() {
          _booking = response.data;
          _error = null;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not load booking progress.');
    }
  }

  Future<void> _openDocuments() async {
    final submitted = await Navigator.of(context).pushNamed<dynamic>(
      '/bookings/documents',
      arguments: widget.bookingId,
    );
    if (submitted != true || !mounted) return;
    await _load();
  }

  Future<void> _openTokenPayment() async {
    await Navigator.of(context).pushNamed<dynamic>(
      '/bookings/token-payment',
      arguments: widget.bookingId,
    );
    if (!mounted) return;
    await _load();
  }

  Future<void> _openReceipt() async {
    await Navigator.of(context).pushNamed<dynamic>(
      '/bookings/receipt',
      arguments: widget.bookingId,
    );
  }

  @override
  Widget build(BuildContext context) {
    final booking = _booking;
    final isVehicle = _isAutomobile(booking);
    return Scaffold(
      backgroundColor: AppColors.ivory,
      appBar: AppBar(
        title: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(isVehicle ? 'Vehicle Booking Progress Tracker' : 'Track your order'),
        ),
      ),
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
          : isVehicle
              ? _vehicleContent(booking)
              : _legacyContent(booking),
    );
  }

  bool _isAutomobile(Map<String, dynamic>? booking) {
    final category = booking?['categoryId'];
    final value = category is Map
        ? '${category['slug'] ?? ''} ${category['name'] ?? ''}'.toLowerCase()
        : '';
    return value.contains('automobile');
  }

  Widget _vehicleContent(Map<String, dynamic> booking) {
    final slot = booking['slotId'] is Map
        ? Map<String, dynamic>.from(booking['slotId'] as Map)
        : const <String, dynamic>{};
    final discountFinalized = booking['discountVisible'] == true ||
        booking['discountStatus'] == 'READY';
    final discountPercent =
        (booking['lockedDiscountPercent'] as num?)?.toDouble();
    final firstStepTitle = !discountFinalized
        ? 'Waiting for final discount'
        : discountPercent == null
            ? 'Final Discount'
            : 'Final Discount · ${discountPercent.toStringAsFixed(2)}%';
    final savedCompletedCount =
        (int.tryParse(booking['vehicleBookingStep']?.toString() ?? '') ?? 0)
            .clamp(0, _vehicleSteps.length);
    // The discount is completed by the offer workflow itself. Keep later
    // vehicle steps pending until that discount is actually finalized.
    final completedCount = !discountFinalized
        ? 0
        : savedCompletedCount.clamp(1, _vehicleSteps.length);
    final steps = [..._vehicleSteps]..[0] = firstStepTitle;
    final completedAt = booking['vehicleBookingCompletedAt'] is List
        ? List<dynamic>.from(booking['vehicleBookingCompletedAt'] as List)
        : const <dynamic>[];
    final product = booking['productName']?.toString() ?? 'Your vehicle';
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
              child: const Icon(AppIcons.car, color: AppColors.emerald),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(product, style: const TextStyle(fontWeight: FontWeight.w800)),
                  Text(
                    'Vehicle booking · ${slot['city'] ?? 'Progress updates from your showroom'}',
                    style: const TextStyle(color: AppColors.captionColor),
                  ),
                ],
              ),
            ),
          ]),
        ),
        const SizedBox(height: AppSpacing.lg),
        if (completedCount == 1) ...[
          AppButton(
            label: 'Submit documents',
            icon: AppIcons.orders,
            expanded: true,
            onPressed: _openDocuments,
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        for (var index = 0; index < steps.length; index++)
          _VehicleTimelineStep(
            title: steps[index],
            state: index < completedCount
                ? _VehicleStepState.complete
                : index == completedCount && completedCount < _vehicleSteps.length
                    ? _VehicleStepState.current
                    : _VehicleStepState.upcoming,
            completedAt: index == 0 && discountFinalized
                ? booking['discountRevealAt'] ??
                    (index < completedAt.length ? completedAt[index] : null)
                : index < completedAt.length
                    ? completedAt[index]
                    : null,
            isLast: index == steps.length - 1,
            onTap: index == 2
                ? index < completedCount
                    ? _openReceipt
                    : index == completedCount
                        ? _openTokenPayment
                        : null
                : null,
          ),
        const SizedBox(height: AppSpacing.md),
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.emeraldSoft,
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: const Text('Your tracker updates as your showroom team records each booking milestone.'),
        ),
      ],
    );
  }

  Widget _legacyContent(Map<String, dynamic> booking) {
    final slot = booking['slotId'] is Map
        ? Map<String, dynamic>.from(booking['slotId'] as Map)
        : const <String, dynamic>{};
    final status = booking['fulfillmentStatus']?.toString() ?? 'PENDING';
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
        AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(booking['productName']?.toString() ?? 'Your order', style: const TextStyle(fontWeight: FontWeight.w800)),
          Text('Group booking · ${slot['city'] ?? 'Delivery updates pending'}', style: const TextStyle(color: AppColors.captionColor)),
        ])),
        const SizedBox(height: AppSpacing.lg),
        for (var index = 0; index < states.length; index++) ...[
          _LegacyTrackingStep(
            title: states[index].$1,
            state: index < active ? _VehicleStepState.complete : index == active ? _VehicleStepState.current : _VehicleStepState.upcoming,
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
      ],
    );
  }
}

enum _VehicleStepState { complete, current, upcoming }

class _VehicleTimelineStep extends StatelessWidget {
  const _VehicleTimelineStep({required this.title, required this.state, required this.completedAt, required this.isLast, this.onTap});
  final String title;
  final _VehicleStepState state;
  final dynamic completedAt;
  final bool isLast;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final complete = state == _VehicleStepState.complete;
    final current = state == _VehicleStepState.current;
    final color = complete ? AppColors.success : current ? AppColors.emerald : AppColors.stone;
    final status = complete ? 'Completed' : current ? 'In progress' : 'Upcoming';
    final rawDate = completedAt?.toString();
    final date = DateTime.tryParse(rawDate ?? '');
    final detail = complete
        ? (date == null ? 'Completion date not recorded yet' : 'Completed ${DateFormat('d MMM yyyy').format(date.toLocal())}')
        : current
            ? 'Completion date pending'
            : 'Not completed';
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          width: 42,
          child: Column(children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: complete ? AppColors.success : current ? AppColors.emeraldSoft : AppColors.ivory,
                shape: BoxShape.circle,
                border: Border.all(color: color, width: current ? 2 : 1.5),
              ),
              child: Icon(
                complete ? Icons.check_rounded : current ? Icons.more_horiz_rounded : Icons.circle_outlined,
                size: 19,
                color: complete ? Colors.white : current ? AppColors.emerald : AppColors.captionColor,
              ),
            ),
            if (!isLast) Expanded(child: Container(width: 2, color: complete ? AppColors.success : AppColors.stone)),
          ]),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Container(
            margin: EdgeInsets.only(bottom: isLast ? 0 : AppSpacing.md),
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: current ? AppColors.surface : Colors.transparent,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: current ? Border.all(color: AppColors.goldHairline) : null,
              boxShadow: current ? AppElevation.soft : null,
            ),
            child: Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: TextStyle(fontWeight: current ? FontWeight.w800 : FontWeight.w700, color: state == _VehicleStepState.upcoming ? AppColors.captionColor : AppColors.headingColor)),
                const SizedBox(height: 2),
                Text(detail, style: const TextStyle(color: AppColors.captionColor, fontSize: 12)),
              ])),
              const SizedBox(width: AppSpacing.xs),
              Text(status, style: TextStyle(color: complete ? AppColors.success : current ? AppColors.emerald : AppColors.captionColor, fontWeight: FontWeight.w700, fontSize: 12)),
            ]),
          ),
        ),
        ]),
      ),
    );
  }
}

class _LegacyTrackingStep extends StatelessWidget {
  const _LegacyTrackingStep({required this.title, required this.state});
  final String title;
  final _VehicleStepState state;

  @override
  Widget build(BuildContext context) {
    final complete = state == _VehicleStepState.complete;
    final current = state == _VehicleStepState.current;
    return AppCard(child: Row(children: [
      Icon(complete ? Icons.check_circle_rounded : Icons.circle_outlined, color: complete ? AppColors.success : AppColors.captionColor),
      const SizedBox(width: AppSpacing.sm),
      Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w700))),
      Text(complete ? 'Done' : current ? 'In progress' : 'Pending'),
    ]));
  }
}
