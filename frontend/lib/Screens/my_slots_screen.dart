import 'dart:async';

import 'package:flutter/material.dart';

import '../Widgets/my_slot_card.dart';
import '../Widgets/my_slots_section.dart';
import '../core/my_slots_refresh.dart';

class MySlotsScreen extends StatefulWidget {
  const MySlotsScreen({super.key, this.fetchSlots});

  final MySlotsFetcher? fetchSlots;

  @override
  State<MySlotsScreen> createState() => _MySlotsScreenState();
}

class _MySlotsScreenState extends State<MySlotsScreen>
    with WidgetsBindingObserver {
  final List<Map<String, dynamic>> _slots = [];
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  String? _nextCursor;
  DateTime _clockNow = DateTime.now();
  Duration _serverOffset = Duration.zero;
  Timer? _minuteTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    mySlotsRefreshSignal.addListener(_onRefreshSignal);
    _minuteTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() => _clockNow = DateTime.now());
    });
    _load();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  void _onRefreshSignal() => _load();

  Future<void> _load({String? cursor, bool append = false}) async {
    if (append) {
      if (_loadingMore || _nextCursor == null) return;
      setState(() => _loadingMore = true);
    } else {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final page = await (widget.fetchSlots ?? fetchMySlotsPage)(
        limit: 10,
        cursor: cursor,
      );
      final rows = (page['items'] as List? ?? const [])
          .whereType<Map>()
          .map((row) => Map<String, dynamic>.from(row))
          .toList();
      final serverTime =
          DateTime.tryParse(page['serverTime']?.toString() ?? '');
      if (!mounted) return;
      setState(() {
        if (append) {
          _slots.addAll(rows);
        } else {
          _slots
            ..clear()
            ..addAll(rows);
        }
        _nextCursor = page['nextCursor']?.toString();
        _loading = false;
        _loadingMore = false;
        _error = null;
        if (serverTime != null) {
          _serverOffset = serverTime.difference(DateTime.now());
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
        _error = 'Could not load your slots. Pull down to try again.';
      });
    }
  }

  Widget _skeleton() => ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: 4,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (_, __) => Container(
          height: 105,
          decoration: BoxDecoration(
            color: const Color(0xffE9EEE9),
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    mySlotsRefreshSignal.removeListener(_onRefreshSignal);
    _minuteTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xffF6F7F5),
        appBar: AppBar(
          title: const Text('My slots'),
          backgroundColor: const Color(0xffF6F7F5),
        ),
        body: _loading && _slots.isEmpty
            ? _skeleton()
            : _error != null && _slots.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(_error!, textAlign: TextAlign.center),
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: () => _load(),
                    child: _slots.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: const [
                              SizedBox(height: 180),
                              Center(child: Text('You have no current slots.')),
                            ],
                          )
                        : ListView.separated(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                            itemCount:
                                _slots.length + (_nextCursor == null ? 0 : 1),
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              if (index == _slots.length) {
                                return Center(
                                  child: TextButton(
                                    onPressed: _loadingMore
                                        ? null
                                        : () => _load(
                                              cursor: _nextCursor,
                                              append: true,
                                            ),
                                    child: Text(_loadingMore
                                        ? 'Loading…'
                                        : 'Load more'),
                                  ),
                                );
                              }
                              final slot = _slots[index];
                              return MySlotCard(
                                slot: slot,
                                now: _clockNow.add(_serverOffset),
                                onTap: () => openMySlot(context, slot),
                              );
                            },
                          ),
                  ),
      );
}
