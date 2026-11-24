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
import '../ui/design_system.dart';

class SlotsScreen extends StatefulWidget {
  const SlotsScreen({
    super.key,
    required this.categoryId,
    required this.categoryName,
    this.searchQuery = '',
  });

  final String categoryId;
  final String categoryName;
  final String searchQuery;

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
                  'Results for “${widget.searchQuery}”',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                ),
            ],
          ),
          actions: [
            AppIconButton(
              icon: AppIcons.orders,
              tooltip: 'My bookings',
              onPressed: () => Navigator.pushNamed(context, '/bookings'),
            ),
            const SizedBox(width: AppSpacing.sm),
          ],
        ),
        floatingActionButton: widget.categoryId.isEmpty
            ? null
            : FloatingActionButton.extended(
                onPressed: () => Navigator.pushNamed(context, '/slots/create',
                    arguments: {
                      'categoryId': widget.categoryId,
                      'categoryName': widget.categoryName
                    }),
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

  Widget _slotCard(Map<String, dynamic> slot, double discount) {
    final finalPercent =
        (slot['finalDiscountPercent'] as num?)?.toDouble() ?? 1.5;
    final participants = (slot['participantCount'] as num?)?.toInt() ?? 0;
    final remaining = _remaining(slot['timeLeftMs']);
    final closing = remaining == 'Closing';
    return AppCard(
      onTap: () => Navigator.pushNamed(context, '/slots/detail',
              arguments: slot['_id'].toString())
          .then((_) => _load()),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.goldSoft,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: const Icon(
                  AppIcons.package,
                  size: 23,
                  color: AppColors.goldDeep,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      slot['productName']?.toString() ?? 'Group booking',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      '${slot['brandModel'] ?? 'Any brand'} · ${slot['city'] ?? 'Any city'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${discount.toStringAsFixed(2)}%',
                    style: const TextStyle(
                      color: AppColors.goldDeep,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const Text(
                    'OFF NOW',
                    style: TextStyle(
                      color: AppColors.bodyColor,
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.7,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          AppProgress(
            value: finalPercent <= 0
                ? 1
                : (discount / finalPercent).clamp(0.0, 1.0),
            color: closing ? AppColors.warning : AppColors.emerald,
            backgroundColor: AppColors.ivory,
            label: 'Discount growth',
            trailing: '${finalPercent.toStringAsFixed(2)}% max',
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Icon(
                closing ? AppIcons.warning : AppIcons.clock,
                size: 14,
                color: closing ? AppColors.warning : AppColors.bodyColor,
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(
                remaining,
                style: TextStyle(
                  color: closing ? AppColors.warning : AppColors.bodyColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              const Icon(
                AppIcons.groups,
                size: 14,
                color: AppColors.bodyColor,
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(
                '$participants joined',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(width: AppSpacing.sm),
              const Icon(
                AppIcons.chevronRight,
                size: 16,
                color: AppColors.bodyColor,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: AppMotion.fast,
      child: Material(
        color: selected ? AppColors.emerald : AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.pill),
              border: Border.all(
                color: selected ? AppColors.emerald : AppColors.stone,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 14,
                  color: selected ? AppColors.ivory : AppColors.bodyColor,
                ),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    color: selected ? AppColors.ivory : AppColors.bodyColor,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
