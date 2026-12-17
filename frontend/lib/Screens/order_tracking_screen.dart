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
  // Keep each milestone's workflow index stable while showing paperwork
  // before down payment in the customer tracker.
  static const _vehicleSteps = [
    (workflowIndex: 0, title: 'Final Discount'),
    (workflowIndex: 1, title: 'Documents Submission'),
    (workflowIndex: 2, title: 'Token Payment'),
    (workflowIndex: 3, title: 'Showroom Visit'),
    (workflowIndex: 5, title: 'Paperwork & Documentation'),
    (workflowIndex: 4, title: 'Down Payment'),
    (workflowIndex: 6, title: 'Vehicle Delivery'),
  ];

  Map<String, dynamic>? _booking;
  String? _error;
  DateTime? _showroomVisitAt;
  bool _savingVisit = false;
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

  Future<void> _openDownPayment() async {
    await Navigator.of(context).pushNamed<dynamic>(
      '/bookings/down-payment',
      arguments: widget.bookingId,
    );
    if (!mounted) return;
    await _load();
  }

  Future<void> _openDownPaymentReceipt() async {
    await Navigator.of(context).pushNamed<dynamic>(
      '/bookings/down-payment/receipt',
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

  Future<void> _selectShowroomVisit() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 365)),
      initialDate: _showroomVisitAt ?? now.add(const Duration(days: 1)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: _showroomVisitAt == null
          ? const TimeOfDay(hour: 10, minute: 0)
          : TimeOfDay.fromDateTime(_showroomVisitAt!),
    );
    if (time == null || !mounted) return;
    setState(() {
      _showroomVisitAt = DateTime(
        date.year, date.month, date.day, time.hour, time.minute,
      );
    });
  }

  Future<void> _confirmShowroomVisit() async {
    final visitAt = _showroomVisitAt;
    if (visitAt == null || _savingVisit) return;
    setState(() => _savingVisit = true);
    try {
      await ApiClient.instance.post<dynamic>(
        '/bookings/${widget.bookingId}/showroom-visit',
        data: {'visitAt': visitAt.toUtc().toIso8601String()},
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Showroom visit confirmed.')),
      );
      await _load();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not confirm your visit. Please try again.')),
        );
      }
    } finally {
      if (mounted) setState(() => _savingVisit = false);
    }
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
    final steps = [..._vehicleSteps];
    final completedAt = booking['vehicleBookingCompletedAt'] is List
        ? List<dynamic>.from(booking['vehicleBookingCompletedAt'] as List)
        : const <dynamic>[];
    final product = booking['productName']?.toString() ?? 'Your vehicle';
    final savedVisitAt = DateTime.tryParse(booking['showroomVisitAt']?.toString() ?? '');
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
        for (var index = 0; index < steps.length; index++) ...[
          _VehicleTimelineStep(
            title: steps[index].workflowIndex == 0
                ? firstStepTitle
                : steps[index].title,
            state: steps[index].workflowIndex < completedCount
                ? _VehicleStepState.complete
                : steps[index].workflowIndex == completedCount &&
                        completedCount < _vehicleSteps.length
                    ? _VehicleStepState.current
                    : _VehicleStepState.upcoming,
            completedAt: steps[index].workflowIndex == 0 && discountFinalized
                ? booking['discountRevealAt'] ??
                    (steps[index].workflowIndex < completedAt.length
                        ? completedAt[steps[index].workflowIndex]
                        : null)
                : steps[index].workflowIndex < completedAt.length
                    ? completedAt[steps[index].workflowIndex]
                    : null,
            isLast: index == steps.length - 1,
            onTap: steps[index].workflowIndex == 2
                ? steps[index].workflowIndex < completedCount
                    ? _openReceipt
                    : steps[index].workflowIndex == completedCount
                        ? _openTokenPayment
                        : null
                : steps[index].workflowIndex == 4 &&
                        steps[index].workflowIndex < completedCount &&
                        booking['finalPaymentReceivedAt'] != null
                    ? _openDownPaymentReceipt
                    : steps[index].workflowIndex == 4 &&
                            steps[index].workflowIndex == completedCount
                        ? _openDownPayment
                    : null,
          ),
          if (index == 3 && completedCount == 3) ...[
            const SizedBox(height: AppSpacing.sm),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Choose your visit date and time', style: TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: AppSpacing.sm),
                  OutlinedButton.icon(
                    onPressed: _savingVisit ? null : _selectShowroomVisit,
                    icon: const Icon(Icons.calendar_month_outlined),
                    label: Text((_showroomVisitAt ?? savedVisitAt) == null
                        ? 'Select date and time'
                        : DateFormat('d MMM yyyy, h:mm a').format((_showroomVisitAt ?? savedVisitAt)!.toLocal())),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppButton(
                    label: 'Confirm Visit',
                    icon: Icons.check_rounded,
                    expanded: true,
                    loading: _savingVisit,
                    onPressed: (_showroomVisitAt ?? savedVisitAt) == null ? null : () {
                      if (_showroomVisitAt == null && savedVisitAt != null) {
                        setState(() => _showroomVisitAt = savedVisitAt);
                      }
                      _confirmShowroomVisit();
                    },
                  ),
                ],
              ),
            ),
          ],
        ],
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
