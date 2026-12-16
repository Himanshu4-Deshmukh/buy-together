import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/utils/deadline_format.dart';
import '../../core/network/workflow_realtime_client.dart';
import '../../ui/design_system.dart';
import 'admin_api.dart';
import 'admin_error.dart';
import 'admin_guard.dart';
import 'admin_navigation.dart';

const _vehicleBookingMilestones = [
  'Final Discount',
  'Documents Submission',
  'Token Payment',
  'Showroom Visit',
  'Down Payment',
  'Paperwork & Documentation',
  'Vehicle Delivery',
];

class AdminBookingsScreen extends StatelessWidget {
  const AdminBookingsScreen({super.key, this.api});
  final AdminApi? api;

  @override
  Widget build(BuildContext context) =>
      AdminGuard(child: _BookingList(api: api ?? defaultAdminApi));
}

class _BookingList extends StatefulWidget {
  const _BookingList({required this.api});
  final AdminApi api;

  @override
  State<_BookingList> createState() => _BookingListState();
}

class _BookingListState extends State<_BookingList> {
  StreamSubscription<Map<String, dynamic>>? _realtimeSubscription;
  final _search = TextEditingController();
  final _slotId = TextEditingController();
  bool _loading = true;
  bool _failed = false;
  String _error = 'Could not load bookings.';
  String _status = '';
  String _discountStatus = '';
  int _page = 1;
  int _pages = 1;
  List<Map<String, dynamic>> _items = [];

  @override
  void initState() {
    super.initState();
    unawaited(WorkflowRealtimeClient.instance.connect());
    _realtimeSubscription =
        WorkflowRealtimeClient.instance.events.listen((event) {
      if (event['event'] == 'property:offer-response' ||
          event['event'] == 'token-payment:updated' ||
          event['event'] == 'connection:restored') {
        _load();
      }
    });
    _load();
  }

  @override
  void dispose() {
    _realtimeSubscription?.cancel();
    _search.dispose();
    _slotId.dispose();
    super.dispose();
  }

  Future<void> _load({bool append = false}) async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final body = await widget.api.get(
        '/admin/bookings',
        query: {
          'page': append ? _page + 1 : 1,
          'limit': 20,
          if (_status.isNotEmpty) 'status': _status,
          if (_discountStatus.isNotEmpty) 'discountStatus': _discountStatus,
          if (_search.text.trim().isNotEmpty) 'q': _search.text.trim(),
          if (_slotId.text.trim().isNotEmpty) 'slotId': _slotId.text.trim(),
        },
      );
      final rows = (body['items'] as List? ?? const [])
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
      if (!mounted) return;
      setState(() {
        _items = append ? [..._items, ...rows] : rows;
        final pagination = body['pagination'];
        _page = append ? _page + 1 : 1;
        _pages = pagination is Map
            ? int.tryParse(pagination['pages']?.toString() ?? '') ?? 1
            : 1;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _failed = true;
        _error = adminErrorMessage(error);
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Bookings')),
        bottomNavigationBar: const AdminNavigation(currentIndex: 4),
        body: _loading && _items.isEmpty
            ? const Center(child: CircularProgressIndicator())
            : _failed && _items.isEmpty
                ? AdminLoadFailure(message: _error, onRetry: _load)
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      children: [
                        TextField(
                          controller: _search,
                          decoration: InputDecoration(
                            labelText: 'Search name, email, or product',
                            prefixIcon: const Icon(Icons.search),
                            suffixIcon: IconButton(
                              icon: const Icon(Icons.search),
                              onPressed: _load,
                            ),
                          ),
                          onSubmitted: (_) => _load(),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        TextField(
                          controller: _slotId,
                          decoration: InputDecoration(
                            labelText: 'Slot ID (optional)',
                            suffixIcon: IconButton(
                              icon: const Icon(Icons.filter_alt_outlined),
                              onPressed: _load,
                            ),
                          ),
                          onSubmitted: (_) => _load(),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        DropdownButtonFormField<String>(
                          initialValue: _status,
                          decoration: const InputDecoration(
                            labelText: 'Fulfillment status',
                          ),
                          items: const [
                            DropdownMenuItem(
                                value: '', child: Text('All statuses')),
                            DropdownMenuItem(
                                value: 'PENDING', child: Text('Pending')),
                            DropdownMenuItem(
                              value: 'CONFIRMED',
                              child: Text('Confirmed'),
                            ),
                            DropdownMenuItem(
                              value: 'PAID_TO_SELLER',
                              child: Text('Paid to seller'),
                            ),
                            DropdownMenuItem(
                              value: 'DISPATCHED',
                              child: Text('Dispatched'),
                            ),
                            DropdownMenuItem(
                              value: 'OUT_FOR_DELIVERY',
                              child: Text('Out for delivery'),
                            ),
                            DropdownMenuItem(
                              value: 'DELIVERED',
                              child: Text('Delivered'),
                            ),
                            DropdownMenuItem(
                              value: 'CANCELLED',
                              child: Text('Cancelled'),
                            ),
                          ],
                          onChanged: (value) {
                            setState(() => _status = value ?? '');
                            _load();
                          },
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        DropdownButtonFormField<String>(
                          initialValue: _discountStatus,
                          decoration: const InputDecoration(
                            labelText: 'Discount status',
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: '',
                              child: Text('All discount states'),
                            ),
                            DropdownMenuItem(
                                value: 'READY', child: Text('Ready')),
                            DropdownMenuItem(
                              value: 'BEING_FINALISED',
                              child: Text('Being finalised'),
                            ),
                          ],
                          onChanged: (value) {
                            setState(() => _discountStatus = value ?? '');
                            _load();
                          },
                        ),
                        if (_failed)
                          ListTile(
                            title: Text(_error),
                            trailing: TextButton(
                              onPressed: _load,
                              child: const Text('Retry'),
                            ),
                          ),
                        if (_items.isEmpty)
                          const Padding(
                            padding: EdgeInsets.all(AppSpacing.xxl),
                            child: Center(child: Text('No bookings found.')),
                          ),
                        for (final booking in _items)
                          Card(
                            child: ListTile(
                              title: Text(_userName(booking)),
                              subtitle: Text(
                                '${booking['productName'] ?? 'Booking'} · ${booking['fulfillmentStatus'] ?? 'PENDING'} · Offer: ${_offerResponse(booking)} · Token: ${booking['tokenPaidAt'] == null ? 'Pending' : 'Received'}',
                              ),
                              trailing: Text(
                                booking['discountStatus']?.toString() ??
                                    'BEING_FINALISED',
                              ),
                              onTap: () => Navigator.pushNamed(
                                context,
                                '/admin/bookings/detail',
                                arguments: (booking['_id'] ?? booking['id'])
                                    .toString(),
                              ),
                            ),
                          ),
                        if (_page < _pages)
                          Center(
                            child: OutlinedButton(
                              onPressed:
                                  _loading ? null : () => _load(append: true),
                              child: const Text('Load more'),
                            ),
                          ),
                      ],
                    ),
                  ),
      );
}

class AdminBookingDetailScreen extends StatelessWidget {
  const AdminBookingDetailScreen({
    super.key,
    required this.bookingId,
    this.api,
  });
  final String bookingId;
  final AdminApi? api;

  @override
  Widget build(BuildContext context) => AdminGuard(
        child:
            _BookingDetail(bookingId: bookingId, api: api ?? defaultAdminApi),
      );
}

class _BookingDetail extends StatefulWidget {
  const _BookingDetail({required this.bookingId, required this.api});
  final String bookingId;
  final AdminApi api;

  @override
  State<_BookingDetail> createState() => _BookingDetailState();
}

class _BookingDetailState extends State<_BookingDetail> {
  StreamSubscription<Map<String, dynamic>>? _realtimeSubscription;
  final _note = TextEditingController();
  final _tokenReference = TextEditingController();
  final _tokenAmount = TextEditingController();
  bool _loading = true;
  bool _saving = false;
  bool _savingTokenAmount = false;
  bool _recoveringTokenAmount = false;
  bool _savingVehicleProgress = false;
  String? _error;
  String _status = 'PENDING';
  int _vehicleBookingStep = 0;
  Map<String, dynamic> _booking = {};

  @override
  void initState() {
    super.initState();
    unawaited(WorkflowRealtimeClient.instance.connect());
    _realtimeSubscription =
        WorkflowRealtimeClient.instance.events.listen((event) {
      final data = event['data'];
      if ((event['event'] == 'property:offer-response' ||
              event['event'] == 'token-payment:updated' ||
              event['event'] == 'vehicle-booking:progress-updated') &&
          data is Map &&
          data['bookingId']?.toString() == widget.bookingId) {
        _load();
      }
    });
    _load();
  }

  @override
  void dispose() {
    _realtimeSubscription?.cancel();
    _note.dispose();
    _tokenReference.dispose();
    _tokenAmount.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final booking = await widget.api.get(
        '/admin/bookings/${widget.bookingId}',
      );
      if (!mounted) return;
      setState(() {
        _booking = booking;
        _status = booking['fulfillmentStatus']?.toString() ?? 'PENDING';
        _vehicleBookingStep = int.tryParse(booking['vehicleBookingStep']?.toString() ?? '') ?? 0;
        _note.text = booking['adminNote']?.toString() ?? '';
        _tokenReference.text =
            booking['tokenPaymentReference']?.toString() ?? '';
        final slot = booking['slotId'];
        final slotTokenAmount =
            slot is Map ? slot['tokenAmount'] : null;
        _tokenAmount.text =
            (booking['tokenAmount'] ??
                    booking['tokenPaymentAmount'] ??
                    slotTokenAmount)
                ?.toString() ??
            '';
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = adminErrorMessage(error);
        _loading = false;
      });
    }
  }

  Future<void> _save() async {
    if (_status == 'CANCELLED' && _note.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('A note is required when cancelling a booking.'),
        ),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.api.patch(
        '/admin/bookings/${widget.bookingId}',
        data: {
          'fulfillmentStatus': _status,
          'adminNote': _note.text.trim(),
          if (_isProperty) 'tokenPaymentReference': _tokenReference.text.trim(),
        },
      );
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Booking updated.')));
      }
      await _load();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(adminErrorMessage(error))));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _saveVehicleProgress() async {
    setState(() => _savingVehicleProgress = true);
    try {
      await widget.api.patch(
        '/admin/bookings/${widget.bookingId}',
        data: {'vehicleBookingStep': _vehicleBookingStep},
      );
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Booking progress updated.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(adminErrorMessage(error))),
        );
      }
    } finally {
      if (mounted) setState(() => _savingVehicleProgress = false);
    }
  }

  Future<void> _saveTokenAmount() async {
    final amount = double.tryParse(_tokenAmount.text.trim());
    if (amount == null || !amount.isFinite || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Enter a token amount greater than zero.')),
      );
      return;
    }
    setState(() => _savingTokenAmount = true);
    try {
      await widget.api.patch(
        '/admin/bookings/${widget.bookingId}/token-amount',
        data: {'tokenAmount': amount},
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Token amount saved.')),
        );
      }
      await _load();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(adminErrorMessage(error))),
        );
      }
    } finally {
      if (mounted) setState(() => _savingTokenAmount = false);
    }
  }

  Future<void> _recoverTokenAmount() async {
    setState(() => _recoveringTokenAmount = true);
    try {
      await widget.api.post(
        '/admin/bookings/${widget.bookingId}/token-amount/recover',
      );
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Token amount recovered from payment.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(adminErrorMessage(error))),
        );
      }
    } finally {
      if (mounted) setState(() => _recoveringTokenAmount = false);
    }
  }

  bool get _isProperty {
    final category = _booking['categoryId'];
    final name =
        category is Map ? category['name']?.toString().toLowerCase() : '';
    return (name?.contains('propert') ?? false) ||
        (name?.contains('flat') ?? false) ||
        (name?.contains('plot') ?? false);
  }

  bool get _isAutomobile {
    final category = _booking['categoryId'];
    final name = category is Map
        ? '${category['slug'] ?? ''} ${category['name'] ?? ''}'.toLowerCase()
        : '';
    return name.contains('automobile');
  }

  @override
  Widget build(BuildContext context) {
    final user = _booking['userId'] is Map
        ? Map<String, dynamic>.from(_booking['userId'])
        : const <String, dynamic>{};
    final slot = _booking['slotId'] is Map
        ? Map<String, dynamic>.from(_booking['slotId'])
        : const <String, dynamic>{};
    final tokenAmountLocked = _booking['tokenPaidAt'] != null ||
        _booking['tokenPaymentOrderId'] != null;
    final tokenOrderId = _booking['tokenPaymentOrderId']?.toString();
    final canRecoverTokenAmount = _booking['tokenAmount'] == null &&
        ((tokenOrderId != null &&
                tokenOrderId.isNotEmpty &&
                tokenOrderId != 'TOKEN_ORDER_CREATING') ||
            (_booking['tokenPaymentId']?.toString().isNotEmpty ?? false));
    return Scaffold(
      appBar: AppBar(title: const Text('Booking details')),
      bottomNavigationBar: const AdminNavigation(currentIndex: 4),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? AdminLoadFailure(message: _error!, onRetry: _load)
              : ListView(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  children: [
                    Text(
                      user['fullName']?.toString() ?? 'Unknown user',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    Text(user['email']?.toString() ?? ''),
                    if (user['phone'] != null) Text(user['phone'].toString()),
                    const SizedBox(height: AppSpacing.md),
                    Text('Product: ${_booking['productName'] ?? 'Unknown'}'),
                    Text(
                      'Slot: ${slot['productName'] ?? 'Unknown'} - ${slot['city'] ?? ''}',
                    ),
                    Text(
                      'Discount: ${_booking['discountStatus'] ?? 'BEING_FINALISED'}',
                    ),
                    if (_booking['discountVisible'] == true)
                      Text(
                        'Final discount: ${_booking['lockedDiscountPercent']}% - Final price: ${_booking['finalPrice'] ?? 'Not set'}',
                      ),
                    if (_isProperty) ...[
                      const SizedBox(height: AppSpacing.md),
                      Text('Token payment',
                          style: Theme.of(context).textTheme.titleMedium),
                      Text(
                          'Token: ${_booking['tokenPaidAt'] == null ? 'Not confirmed' : 'Received'}'),
                      TextField(
                          controller: _tokenReference,
                          enabled: !_saving,
                          decoration: const InputDecoration(
                              labelText:
                                  'Token reference (enter after receipt)')),
                    ],
                    if (_isAutomobile) ...[
                      if (_booking['agreementSigned'] == true)
                        const Padding(
                          padding: EdgeInsets.only(bottom: AppSpacing.md),
                          child: AppCard(
                            child: Row(children: [
                              Icon(Icons.description_outlined, color: AppColors.success),
                              SizedBox(width: AppSpacing.sm),
                              Expanded(child: Text('Signed purchase agreement uploaded')),
                            ]),
                          ),
                        ),
                      if (_booking['finalPaymentReceivedAt'] != null) ...[
                        AppCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Down payment received', style: Theme.of(context).textTheme.titleMedium),
                              const SizedBox(height: AppSpacing.xs),
                              Text('Receipt: ${_booking['finalPaymentReceiptNumber'] ?? 'Not available'}'),
                              Text('Transaction: ${_booking['finalPaymentId'] ?? 'Not available'}'),
                              Text('Method: ${_booking['finalPaymentMethod'] ?? 'Not available'}'),
                              Text('Amount: ₹${_booking['finalPaymentAmount'] ?? 'Not available'}'),
                              Text('Paid: ${_booking['finalPaymentReceivedAt']}'),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      AppCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text('Token amount',
                                style: Theme.of(context).textTheme.titleMedium),
                            const SizedBox(height: AppSpacing.sm),
                            TextField(
                              controller: _tokenAmount,
                              enabled: !_savingTokenAmount &&
                                  !tokenAmountLocked,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              decoration: const InputDecoration(
                                labelText: 'Amount',
                                prefixText: '₹ ',
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            FilledButton.icon(
                              onPressed: _savingTokenAmount
                                  ? null
                                  : _saveTokenAmount,
                              icon: _savingTokenAmount
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2),
                                    )
                                  : const Icon(Icons.save_outlined),
                              label: const Text('Save token amount'),
                            ),
                            if (tokenAmountLocked)
                              const Padding(
                                padding: EdgeInsets.only(top: AppSpacing.xs),
                                child: Text(
                                  'Amount is fixed after an order or payment. Save confirms the existing amount.',
                                  style: TextStyle(color: AppColors.captionColor),
                                ),
                              ),
                            if (tokenAmountLocked && canRecoverTokenAmount)
                              OutlinedButton.icon(
                                onPressed: _recoveringTokenAmount
                                    ? null
                                    : _recoverTokenAmount,
                                icon: _recoveringTokenAmount
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2),
                                      )
                                    : const Icon(Icons.sync),
                                label: const Text('Recover amount from order'),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      AppCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text('Booking Progress',
                                style: Theme.of(context).textTheme.titleMedium),
                            const SizedBox(height: AppSpacing.xs),
                            const Text(
                              'Choose the current milestone. Previous milestones are saved with their completion dates.',
                              style: TextStyle(color: AppColors.captionColor),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            DropdownButtonFormField<int>(
                              initialValue: _vehicleBookingStep,
                              decoration: const InputDecoration(
                                labelText: 'Current milestone',
                              ),
                              items: [
                                for (var index = 0;
                                    index < _vehicleBookingMilestones.length;
                                    index++)
                                  DropdownMenuItem(
                                    value: index,
                                    child: Text(_vehicleBookingMilestones[index]),
                                  ),
                                const DropdownMenuItem(
                                  value: 7,
                                  child: Text('All milestones complete'),
                                ),
                              ],
                              onChanged: _savingVehicleProgress
                                  ? null
                                  : (value) => setState(
                                      () => _vehicleBookingStep = value ?? 0,
                                    ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            for (var index = 0;
                                index < _vehicleBookingMilestones.length;
                                index++)
                              _VehicleMilestoneStatus(
                                title: _vehicleBookingMilestones[index],
                                completed: index < _vehicleBookingStep,
                                current: index == _vehicleBookingStep &&
                                    _vehicleBookingStep <
                                        _vehicleBookingMilestones.length,
                                completedAt: _booking['vehicleBookingCompletedAt']
                                        is List &&
                                    index <
                                        (_booking['vehicleBookingCompletedAt']
                                                as List)
                                            .length
                                    ? (_booking['vehicleBookingCompletedAt']
                                        as List)[index]
                                    : null,
                              ),
                            const SizedBox(height: AppSpacing.md),
                            FilledButton.icon(
                              onPressed: _savingVehicleProgress
                                  ? null
                                  : _saveVehicleProgress,
                              icon: _savingVehicleProgress
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2),
                                    )
                                  : const Icon(Icons.save_outlined),
                              label: Text(_savingVehicleProgress
                                  ? 'Updating…'
                                  : 'Save / Update Booking Progress'),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.lg),
                    DropdownButtonFormField<String>(
                      initialValue: _status,
                      decoration: const InputDecoration(
                        labelText: 'Fulfillment status',
                      ),
                      items: const [
                        DropdownMenuItem(
                            value: 'PENDING', child: Text('Pending')),
                        DropdownMenuItem(
                          value: 'CONFIRMED',
                          child: Text('Confirmed'),
                        ),
                        DropdownMenuItem(
                          value: 'PAID_TO_SELLER',
                          child: Text('Paid to seller'),
                        ),
                        DropdownMenuItem(
                          value: 'DISPATCHED',
                          child: Text('Dispatched'),
                        ),
                        DropdownMenuItem(
                          value: 'OUT_FOR_DELIVERY',
                          child: Text('Out for delivery'),
                        ),
                        DropdownMenuItem(
                          value: 'DELIVERED',
                          child: Text('Delivered'),
                        ),
                        DropdownMenuItem(
                          value: 'CANCELLED',
                          child: Text('Cancelled'),
                        ),
                      ],
                      onChanged: _saving
                          ? null
                          : (value) =>
                              setState(() => _status = value ?? 'PENDING'),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    TextField(
                      controller: _note,
                      maxLength: 300,
                      maxLines: 4,
                      enabled: !_saving,
                      decoration:
                          const InputDecoration(labelText: 'Admin note'),
                    ),
                    FilledButton(
                      onPressed: _saving ? null : _save,
                      child: _saving
                          ? const CircularProgressIndicator()
                          : const Text('Save'),
                    ),
                  ],
                ),
    );
  }
}

class _VehicleMilestoneStatus extends StatelessWidget {
  const _VehicleMilestoneStatus({
    required this.title,
    required this.completed,
    required this.current,
    required this.completedAt,
  });

  final String title;
  final bool completed;
  final bool current;
  final dynamic completedAt;

  @override
  Widget build(BuildContext context) {
    final rawDate = completedAt?.toString();
    final String status;
    if (completed) {
      status = DateTime.tryParse(rawDate ?? '') == null
          ? 'Completed · Date not recorded yet; save progress to add it'
          : 'Completed · ${formatIstInstantDate(rawDate)}';
    } else if (current) {
      status = 'In progress · Completion date pending';
    } else {
      status = 'Upcoming · Not completed';
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        children: [
          Icon(
            completed
                ? Icons.check_circle_rounded
                : current
                    ? Icons.radio_button_checked_rounded
                    : Icons.circle_outlined,
            size: 20,
            color: completed
                ? AppColors.success
                : current
                    ? AppColors.emerald
                    : AppColors.captionColor,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(
                  status,
                  style: const TextStyle(
                    color: AppColors.captionColor,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String _userName(Map<String, dynamic> booking) {
  final user = booking['userId'];
  return user is Map
      ? user['fullName']?.toString() ?? 'Unknown user'
      : 'Unknown user';
}

String _offerResponse(Map<String, dynamic> booking) =>
    switch (booking['offerResponse']) {
      'ACCEPTED' => 'Accepted',
      'REJECTED' => 'Declined',
      _ =>
        booking['discountVisible'] == true ? 'Awaiting user' : 'Not revealed',
    };
