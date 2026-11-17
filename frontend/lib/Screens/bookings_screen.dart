import 'package:flutter/material.dart';
import '../app_colors.dart';
import '../core/network/api_client.dart';

class BookingsScreen extends StatefulWidget {
  const BookingsScreen({super.key});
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
      final rows = await ApiClient.instance.list('/bookings/me');
      if (mounted) {
        setState(() {
          _items = rows
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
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
            actions: [
              IconButton(onPressed: _load, icon: const Icon(Icons.refresh))
            ]),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(child: Text(_error!))
                : _items.isEmpty
                    ? const Center(
                        child: Text('Bookings appear here when a slot closes.'))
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
                              final discount =
                                  (booking['lockedDiscountPercent'] as num?)
                                          ?.toDouble() ??
                                      1.0;
                              final price = booking['finalPrice'];
                              return Card(
                                  color: Colors.white,
                                  child: ListTile(
                                    leading: const Icon(Icons.event_available,
                                        color: AppColors.primaryGreenColor),
                                    title: Text(
                                        booking['productName']?.toString() ??
                                            'Booking',
                                        style: const TextStyle(
                                            fontWeight: FontWeight.bold)),
                                    subtitle: Text(
                                        '$category · Quantity ${booking['quantityPerUser'] ?? 1}${price == null ? '' : ' · Final price ${price.toString()}'}'),
                                    trailing: Text(
                                        '${discount.toStringAsFixed(2)}% off',
                                        style: const TextStyle(
                                            color: AppColors.primaryGreenColor,
                                            fontWeight: FontWeight.bold)),
                                  ));
                            }),
                      ),
      );
}
