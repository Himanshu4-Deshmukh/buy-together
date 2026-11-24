import 'dart:async';
import 'package:flutter/material.dart';
import '../app_colors.dart';
import '../core/network/api_client.dart';
import '../core/utils/deadline_format.dart';
import '../Widgets/my_slot_card.dart';

typedef OpenSlotsFetcher = Future<List<dynamic>> Function();

class SlotsScreen extends StatefulWidget {
  const SlotsScreen(
      {super.key,
      required this.categoryId,
      required this.categoryName,
      this.searchQuery = '',
      this.fetchSlots});
  final String categoryId;
  final String categoryName;
  final String searchQuery;
  final OpenSlotsFetcher? fetchSlots;
  @override
  State<SlotsScreen> createState() => _SlotsScreenState();
}

class _SlotsScreenState extends State<SlotsScreen> {
  final _city = TextEditingController();
  List<Map<String, dynamic>> _slots = [];
  bool _loading = true;
  String? _error;
  Timer? _clock;
  Timer? _poller;
  DateTime _loadedAt = DateTime.now();
  @override
  void initState() {
    super.initState();
    _load();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
    _poller = Timer.periodic(const Duration(seconds: 15), (_) => _load());
  }

  @override
  void dispose() {
    _clock?.cancel();
    _poller?.cancel();
    _city.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final rows = widget.fetchSlots != null ? await widget.fetchSlots!() : await ApiClient.instance.list('/slots', query: {
        if (widget.categoryId.isNotEmpty) 'categoryId': widget.categoryId,
        if (_city.text.trim().isNotEmpty) 'city': _city.text.trim()
      });
      if (!mounted) return;
      final query = widget.searchQuery.trim().toLowerCase();
      final items = rows
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .where((slot) =>
              query.isEmpty ||
              '${slot['productName'] ?? ''} ${slot['brandModel'] ?? ''} ${slot['description'] ?? ''}'
                  .toLowerCase()
                  .contains(query))
          .toList();
      setState(() {
        _slots = items;
        _loadedAt = DateTime.now();
        _loading = false;
        _error = null;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Could not load slots.';
        });
      }
    }
  }

  String _remaining(dynamic value) {
    final ms = ((value as num?)?.toInt() ?? 0) -
        DateTime.now().difference(_loadedAt).inMilliseconds;
    if (ms <= 0) return 'Closing';
    final duration = Duration(milliseconds: ms);
    final days = duration.inDays;
    final hours = duration.inHours % 24;
    final minutes = duration.inMinutes % 60;
    final seconds = duration.inSeconds % 60;
    return days > 0
        ? '${days}d ${hours}h left'
        : '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')} left';
  }

  double _currentPercent(Map<String, dynamic> slot) {
    return (slot['currentDiscountPercent'] as num?)?.toDouble() ?? 1.0;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xffF6F7F5),
        appBar: AppBar(
            title: Text(widget.categoryName),
            backgroundColor: const Color(0xffF6F7F5),
            actions: [
              IconButton(
                  onPressed: () => Navigator.pushNamed(context, '/bookings'),
                  icon: const Icon(Icons.event_available_outlined))
            ]),
        floatingActionButton: widget.categoryId.isEmpty
            ? null
            : FloatingActionButton.extended(
                backgroundColor: AppColors.primaryGreenColor,
                foregroundColor: Colors.white,
                onPressed: () => Navigator.pushNamed(context, '/slots/create',
                        arguments: {
                          'categoryId': widget.categoryId,
                          'categoryName': widget.categoryName
                        }),
                icon: const Icon(Icons.add),
                label: const Text('Create slot')),
        body: Column(children: [
          Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: TextField(
                  controller: _city,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _load(),
                  decoration: InputDecoration(
                      hintText: 'Filter by city',
                      prefixIcon: const Icon(Icons.location_city),
                      suffixIcon: IconButton(
                          onPressed: _load, icon: const Icon(Icons.search)),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none)))),
          Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                      ? Center(
                          child: TextButton(
                              onPressed: _load, child: Text('$_error Retry')))
                      : RefreshIndicator(
                          onRefresh: _load,
                          child: _slots.isEmpty
                              ? ListView(children: const [
                                  SizedBox(height: 160),
                                  Center(
                                      child: Text(
                                          'No open slots in this category yet.'))
                                ])
                              : ListView.builder(
                                  padding:
                                      const EdgeInsets.fromLTRB(16, 4, 16, 90),
                                  itemCount: _slots.length,
                                  itemBuilder: (_, index) {
                                    final slot = _slots[index];
                                    final discount = _currentPercent(slot);
                                    final name =
                                        slot['productName']?.toString() ??
                                            'Group booking';
                                    final brand =
                                        slot['brandModel']?.toString().trim() ??
                                            '';
                                    final productName = brand.isNotEmpty &&
                                            !name
                                                .toLowerCase()
                                                .contains(brand.toLowerCase())
                                        ? '$name $brand'
                                        : name;
                                    final joinDate = formatBuyingPeriodEndDate(
                                        lastJoinDate:
                                            slot['lastJoinDate']?.toString(),
                                        endTimestamp:
                                            slot['deadline']?.toString());
                                    return Card(
                                        color: Colors.white,
                                        margin:
                                            const EdgeInsets.only(bottom: 12),
                                        child: ListTile(
                                            isThreeLine: true,
                                            contentPadding:
                                                const EdgeInsets.all(14),
                                            title: Row(children: [
                                              Expanded(child: Text('$productName - Ends $joinDate', style: const TextStyle(fontWeight: FontWeight.bold))),
                                              if (slot['isMember'] == true) const JoinedBadge(),
                                            ]),
                                            subtitle: Padding(
                                                padding: const EdgeInsets.only(
                                                    top: 8),
                                                child: Text(
                                                    '${slot['brandModel'] ?? 'Any brand'} · ${slot['city'] ?? ''}\n${slot['participantCount'] ?? 0} participants · ${_remaining(slot['timeLeftMs'])}')),
                                            trailing: Text(
                                                '${discount.toStringAsFixed(2)}%\ntoday',
                                                textAlign: TextAlign.center,
                                                style: const TextStyle(
                                                    color: AppColors
                                                        .primaryGreenColor,
                                                    fontWeight: FontWeight.w800)),
                                            onTap: () => Navigator.pushNamed(context, '/slots/detail', arguments: slot['_id'].toString()).then((_) => _load())));
                                  }))),
        ]),
      );
}
