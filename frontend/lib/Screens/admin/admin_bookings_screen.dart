import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/network/workflow_realtime_client.dart';
import '../../ui/design_system.dart';
import 'admin_api.dart';
import 'admin_error.dart';
import 'admin_guard.dart';
import 'admin_navigation.dart';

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
  bool _loading = true;
  bool _saving = false;
  String? _error;
  String _status = 'PENDING';
  Map<String, dynamic> _booking = {};

  @override
  void initState() {
    super.initState();
    unawaited(WorkflowRealtimeClient.instance.connect());
    _realtimeSubscription =
        WorkflowRealtimeClient.instance.events.listen((event) {
      final data = event['data'];
      if ((event['event'] == 'property:offer-response' ||
              event['event'] == 'token-payment:updated') &&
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
        _note.text = booking['adminNote']?.toString() ?? '';
        _tokenReference.text =
            booking['tokenPaymentReference']?.toString() ?? '';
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

  bool get _isProperty {
    final category = _booking['categoryId'];
    final name =
        category is Map ? category['name']?.toString().toLowerCase() : '';
    return (name?.contains('propert') ?? false) ||
        (name?.contains('flat') ?? false) ||
        (name?.contains('plot') ?? false);
  }

  @override
  Widget build(BuildContext context) {
    final user = _booking['userId'] is Map
        ? Map<String, dynamic>.from(_booking['userId'])
        : const <String, dynamic>{};
    final slot = _booking['slotId'] is Map
        ? Map<String, dynamic>.from(_booking['slotId'])
        : const <String, dynamic>{};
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
