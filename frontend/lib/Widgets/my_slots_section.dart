import 'dart:async';

import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../core/my_slots_refresh.dart';
import '../core/network/api_client.dart';
import 'my_slot_card.dart';

typedef MySlotsFetcher = Future<Map<String, dynamic>> Function({
  String? cursor,
  int? limit,
});

const double _compactSlotCardHeight = 100;
const double _compactSlotViewportHeight = _compactSlotCardHeight + 8;

Future<Map<String, dynamic>> fetchMySlotsPage(
    {String? cursor, int? limit}) async {
  final response = await ApiClient.instance.get<dynamic>(
    '/slots/mine',
    query: {
      if (cursor != null) 'cursor': cursor,
      if (limit != null) 'limit': limit,
    },
  );
  if (response.data is Map) {
    return Map<String, dynamic>.from(response.data as Map);
  }
  throw StateError('Invalid slots response');
}

class MySlotsSection extends StatefulWidget {
  const MySlotsSection({
    super.key,
    required this.isLoggedIn,
    this.fetchSlots,
  });

  final bool isLoggedIn;
  final MySlotsFetcher? fetchSlots;

  @override
  State<MySlotsSection> createState() => _MySlotsSectionState();
}

class _MySlotsSectionState extends State<MySlotsSection> {
  List<Map<String, dynamic>> _slots = [];
  bool _loading = false;
  bool _failed = false;
  bool _requestInFlight = false;
  Timer? _minuteTimer;
  DateTime _clockNow = DateTime.now();
  Duration _serverOffset = Duration.zero;

  @override
  void initState() {
    super.initState();
    mySlotsRefreshSignal.addListener(_refreshRequested);
    if (widget.isLoggedIn) {
      _loading = true;
      _load();
      _minuteTimer = Timer.periodic(const Duration(minutes: 1), (_) {
        if (mounted) setState(() => _clockNow = DateTime.now());
      });
    }
  }

  @override
  void didUpdateWidget(covariant MySlotsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isLoggedIn && !oldWidget.isLoggedIn) {
      setState(() => _loading = true);
      _minuteTimer = Timer.periodic(const Duration(minutes: 1), (_) {
        if (mounted) setState(() => _clockNow = DateTime.now());
      });
      _load();
    } else if (!widget.isLoggedIn && oldWidget.isLoggedIn) {
      _minuteTimer?.cancel();
      setState(() {
        _slots = [];
        _loading = false;
      });
    }
  }

  void _refreshRequested() {
    if (widget.isLoggedIn) _load(quiet: _slots.isNotEmpty);
  }

  Future<void> _load({bool quiet = false}) async {
    if (!widget.isLoggedIn || _requestInFlight) return;
    _requestInFlight = true;
    if (!quiet && mounted) setState(() => _loading = true);
    try {
      final page = await (widget.fetchSlots ?? fetchMySlotsPage)(limit: 5);
      final items = (page['items'] as List? ?? const [])
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .take(5)
          .toList();
      final serverTime =
          DateTime.tryParse(page['serverTime']?.toString() ?? '');
      if (!mounted) return;
      setState(() {
        _slots = items;
        _failed = false;
        _loading = false;
        if (serverTime != null) {
          _serverOffset = serverTime.difference(DateTime.now());
        }
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _slots = [];
          _loading = false;
          _failed = true;
        });
      }
    } finally {
      _requestInFlight = false;
    }
  }

  @override
  void dispose() {
    mySlotsRefreshSignal.removeListener(_refreshRequested);
    _minuteTimer?.cancel();
    super.dispose();
  }

  Widget _skeleton({required bool compact, required double itemWidth}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
              child: Text('My slots',
                  style: TextStyle(
                      fontSize: compact ? 16 : 18,
                      fontWeight: FontWeight.w800)),
            ),
            SizedBox(
              height: compact ? _compactSlotViewportHeight : 152,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                itemCount: 2,
                separatorBuilder: (_, __) => SizedBox(width: compact ? 8 : 10),
                itemBuilder: (_, __) => SizedBox(
                  width: itemWidth,
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0xffE9EEE9),
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    if (!widget.isLoggedIn) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 600;
        final itemWidth = compact ? (constraints.maxWidth - 40) / 2 : 226.0;
        if (_loading && _slots.isEmpty) {
          return _skeleton(compact: compact, itemWidth: itemWidth);
        }
        if (_failed || _slots.isEmpty) return const SizedBox.shrink();

        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'My slots',
                        style: TextStyle(
                          fontSize: compact ? 16 : 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () =>
                          Navigator.pushNamed(context, '/slots/mine'),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: const Size(0, 32),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: const Text(
                        'See all',
                        style: TextStyle(
                          color: AppColors.primaryGreenColor,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: compact ? _compactSlotViewportHeight : 152,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  scrollDirection: Axis.horizontal,
                  itemCount: _slots.take(5).length,
                  separatorBuilder: (_, __) =>
                      SizedBox(width: compact ? 8 : 10),
                  itemBuilder: (context, index) {
                    final slot = _slots[index];
                    return Align(
                      alignment: Alignment.topCenter,
                      child: MySlotCard(
                        key: ValueKey('my-slot-${slot['_id'] ?? index}'),
                        slot: slot,
                        now: _clockNow.add(_serverOffset),
                        horizontal: !compact,
                        compact: compact,
                        cardWidth: itemWidth,
                        cardHeight: compact ? _compactSlotCardHeight : null,
                        onTap: () => openMySlot(context, slot),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
