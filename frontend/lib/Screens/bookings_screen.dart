import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../core/network/api_client.dart';
import '../core/utils/deadline_format.dart';

typedef BookingsFetcher = Future<List<dynamic>> Function();

class BookingsScreen extends StatefulWidget {
  const BookingsScreen({super.key, this.fetchBookings, this.initialBookingId});
  final BookingsFetcher? fetchBookings;
  final String? initialBookingId;
  @override
  State<BookingsScreen> createState() => _BookingsScreenState();
}

class _BookingsScreenState extends State<BookingsScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rows = widget.fetchBookings == null
          ? await ApiClient.instance.list('/bookings/me')
          : await widget.fetchBookings!();
      if (mounted) {
        setState(() {
          _items = rows
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
          if (widget.initialBookingId != null) {
            _items.sort((a, b) =>
                (b['_id']?.toString() == widget.initialBookingId ? 1 : 0) -
                (a['_id']?.toString() == widget.initialBookingId ? 1 : 0));
          }
          _loading = false;
          _error = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Sign in to see your bookings.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xffF6F7F5),
        appBar: AppBar(
          title: const Text('My bookings'),
          backgroundColor: const Color(0xffF6F7F5),
          actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(child: Text(_error!))
                : _items.isEmpty
                    ? const Center(
                        child: Text('Bookings appear here when a buying period ends.'))
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: ListView.builder(
                          padding: const EdgeInsets.all(14),
                          itemCount: _items.length,
                          itemBuilder: (_, i) {
                            final booking = _items[i];
                            final category = booking['categoryId'] is Map
                                ? booking['categoryId']['name']
                                : 'Group booking';
                            final visible =
                                booking['discountStatus'] != 'BEING_FINALISED';
                            final discount =
                                (booking['lockedDiscountPercent'] as num?)
                                    ?.toDouble();
                            final price = visible ? booking['finalPrice'] : null;
                            final revealBy = formatIstInstantDate(
                                booking['discountRevealAt']?.toString());
                            final discountSummary = visible && discount != null
                                ? 'Final discount: ${discount.toStringAsFixed(2)}%${price == null ? '' : ' · Final price ${price.toString()}'}'
                                : 'Final discount: being finalised (by $revealBy)';
                            final bookingName =
                                booking['productName']?.toString() ?? 'Booking';
                            final slot = booking['slotId'];
                            final legacyBrand = slot is Map
                                ? slot['brandModel']?.toString().trim() ?? ''
                                : '';
                            final productName = legacyBrand.isNotEmpty &&
                                    !bookingName
                                        .toLowerCase()
                                        .contains(legacyBrand.toLowerCase())
                                ? '$bookingName $legacyBrand'
                                : bookingName;
                            return Card(
                              color: Colors.white,
                              child: ListTile(
                                leading: const Icon(Icons.event_available,
                                    color: AppColors.primaryGreenColor),
                                title: Text(productName,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold)),
                                subtitle: Text(
                                    '$category · Quantity ${booking['quantityPerUser'] ?? 1}\n$discountSummary'),
                              ),
                            );
                          },
                        ),
                      ),
      );
}
