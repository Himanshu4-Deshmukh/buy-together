import 'dart:async';

import 'package:flutter/material.dart';

import 'bookings_screen.dart';
import '../core/construction_materials.dart';
import '../core/network/api_client.dart';
import '../core/utils/deadline_format.dart';
import '../Widgets/my_slot_card.dart';
import '../ui/design_system.dart';

typedef OpenSlotsFetcher = Future<List<Map<String, dynamic>>> Function();

class SlotsScreen extends StatefulWidget {
  const SlotsScreen({
    super.key,
    required this.categoryId,
    required this.categoryName,
    this.materialKey,
    this.searchQuery = '',
    this.fetchSlots,
  });

  final String categoryId;
  final String categoryName;
  final String? materialKey;
  final String searchQuery;
  final OpenSlotsFetcher? fetchSlots;

  @override
  State<SlotsScreen> createState() => _SlotsScreenState();
}

class _SlotsScreenState extends State<SlotsScreen> {
  final _city = TextEditingController(text: 'Nagpur');
  List<Map<String, dynamic>> _slots = [];
  bool _loading = true;
  String? _error;
  Timer? _clock;
  Timer? _poller;
  DateTime _loadedAt = DateTime.now();
  String _sort = 'ending';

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
      final fetch = widget.fetchSlots;
      final rows = fetch != null
          ? await fetch()
          : await ApiClient.instance.list('/slots', query: {
              if (widget.categoryId.isNotEmpty) 'categoryId': widget.categoryId,
              if (_city.text.trim().isNotEmpty) 'city': _city.text.trim(),
            });
      if (!mounted) return;
      final query = widget.searchQuery.trim().toLowerCase();
      final material = ConstructionMaterial.byKey(widget.materialKey);
      final items = rows
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .where((slot) {
        final slotText =
            '${slot['productName'] ?? ''} ${slot['brandModel'] ?? ''}'
                .toLowerCase();
        final matchesMaterial = widget.materialKey == null ||
            slot['materialKey']?.toString() == widget.materialKey ||
            (material != null &&
                slotText.contains(material.name.toLowerCase()));
        final matchesSearch = query.isEmpty ||
            '$slotText ${slot['description'] ?? ''}'
                .toLowerCase()
                .contains(query);
        return matchesMaterial && matchesSearch;
      }).toList();
      _sortItems(items);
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

  void _sortItems(List<Map<String, dynamic>> items) {
    if (_sort == 'discount') {
      items.sort((a, b) => _currentPercent(b).compareTo(_currentPercent(a)));
      return;
    }
    items.sort((a, b) {
      final aMs = (a['timeLeftMs'] as num?)?.toInt() ?? 0;
      final bMs = (b['timeLeftMs'] as num?)?.toInt() ?? 0;
      return aMs.compareTo(bMs);
    });
  }

  void _changeSort(String value) {
    setState(() => _sort = value);
    final items = List<Map<String, dynamic>>.from(_slots);
    _sortItems(items);
    setState(() => _slots = items);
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
        backgroundColor: AppColors.ivory,
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.categoryName),
              if (widget.searchQuery.isNotEmpty)
                Text(
                  'Results for "${widget.searchQuery}"',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                ),
            ],
          ),
          actions: [
            AppIconButton(
              icon: AppIcons.orders,
              tooltip: widget.materialKey == null ? 'My bookings' : 'My orders',
              onPressed: () => Navigator.pushNamed(
                context,
                widget.materialKey == null
                    ? BookingsScreen.routeForCategoryName(
                            widget.categoryName) ??
                        '/bookings'
                    : '/construction/orders',
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
          ],
        ),
        floatingActionButton: widget.categoryId.isEmpty
            ? null
            : FloatingActionButton.extended(
                onPressed: () => Navigator.pushNamed(
                  context,
                  '/slots/create',
                  arguments: {
                    'categoryId': widget.categoryId,
                    'categoryName': widget.categoryName,
                    'materialKey': widget.materialKey,
                  },
                ),
                icon: const Icon(AppIcons.plus),
                label: const Text('Create slot'),
              ),
        bottomNavigationBar: AppBottomNavigationBar(
          currentIndex: 1,
          onTap: (index) => AppNavigation.go(context, index),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.sm,
                    AppSpacing.lg,
                    AppSpacing.md,
                  ),
                  child: TextField(
                    controller: _city,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _load(),
                    decoration: InputDecoration(
                      hintText: 'Filter by city',
                      prefixIcon: const Icon(AppIcons.mapPin, size: 19),
                      suffixIcon: IconButton(
                        onPressed: _load,
                        tooltip: 'Apply city filter',
                        icon: const Icon(AppIcons.search, size: 19),
                      ),
                      filled: true,
                      fillColor: AppColors.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    0,
                    AppSpacing.lg,
                    AppSpacing.sm,
                  ),
                  child: Row(
                    children: [
                      Text('Sort by',
                          style: Theme.of(context).textTheme.bodySmall),
                      const SizedBox(width: AppSpacing.sm),
                      ChoiceChip(
                        label: const Text('Ending soon'),
                        selected: _sort == 'ending',
                        onSelected: (_) => _changeSort('ending'),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      ChoiceChip(
                        label: const Text('Discount'),
                        selected: _sort == 'discount',
                        onSelected: (_) => _changeSort('discount'),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _load,
                    child: ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 90),
                      itemCount: _loading || _error != null || _slots.isEmpty
                          ? 1
                          : _slots.length,
                      itemBuilder: (context, index) {
                        if (_loading) {
                          return const Padding(
                            padding: EdgeInsets.only(top: 120),
                            child: Center(child: CircularProgressIndicator()),
                          );
                        }
                        if (_error != null) {
                          return Padding(
                            padding: const EdgeInsets.only(top: 120),
                            child: Center(
                              child: TextButton(
                                onPressed: _load,
                                child: Text('$_error Try again'),
                              ),
                            ),
                          );
                        }
                        if (_slots.isEmpty) {
                          return const Padding(
                            padding: EdgeInsets.only(top: 120),
                            child: Center(
                              child: Text(
                                'No open slots in this category yet.',
                              ),
                            ),
                          );
                        }
                        final slot = _slots[index];
                        final discount = _currentPercent(slot);
                        return _slotCard(slot, discount);
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
  Widget _slotCard(Map<String, dynamic> slot, double discount) {
    final participants = (slot['participantCount'] as num?)?.toInt() ?? 0;
    final remaining = _remaining(slot['timeLeftMs']);
    final product = slot['productName']?.toString() ?? 'Group booking';
    final brand = slot['brandModel']?.toString().trim() ?? '';
    final productName =
        brand.isNotEmpty && !product.toLowerCase().contains(brand.toLowerCase())
            ? '$product $brand'
            : product;
    final material = ConstructionMaterial.fromSlot(slot);
    final unitPrice = (slot['unitPrice'] as num?)?.toDouble();
    final unitPriceLabel = material == null || unitPrice == null
        ? null
        : '₹${unitPrice.toStringAsFixed(2)} / ${material.unit}';
    final joinDate = formatBuyingPeriodEndDate(
      lastJoinDate: slot['lastJoinDate']?.toString(),
      endTimestamp: slot['deadline']?.toString(),
    );
    return Card(
      color: AppColors.surface,
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: ListTile(
        isThreeLine: true,
        contentPadding: const EdgeInsets.all(AppSpacing.md),
        title: Row(
          children: [
            Expanded(
              child: Text(
                '$productName · Ends $joinDate',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            if (slot['isMember'] == true) const JoinedBadge(),
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: AppSpacing.sm),
          child: Text(
            '${slot['brandModel'] ?? 'Any brand'} · ${slot['city'] ?? ''}\n'
            '$participants participants · $remaining'
            '${material == null ? '' : '\nQuantity ${slot['quantityPerUser'] ?? material.minimumQuantity} ${material.unit}'}',
          ),
        ),
        trailing: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              '${discount.toStringAsFixed(2)}%\ntoday',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.primaryGreenColor,
                fontWeight: FontWeight.w800,
              ),
            ),
            if (unitPriceLabel != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                unitPriceLabel,
                style: const TextStyle(
                  color: AppColors.emerald,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ],
        ),
        onTap: () => Navigator.pushNamed(
          context,
          '/slots/detail',
          arguments: slot['_id'].toString(),
        ).then((_) => _load()),
      ),
    );
  }
}
