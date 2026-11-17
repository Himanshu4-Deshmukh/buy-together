import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../app_colors.dart';
import '../core/network/api_client.dart';

typedef SlotFetcher = Future<Map<String, dynamic>> Function(String slotId);
typedef SlotMutation = Future<Map<String, dynamic>> Function(String slotId);
typedef SlotShare = Future<void> Function(String text);

class SlotDetailScreen extends StatefulWidget {
  const SlotDetailScreen({
    super.key,
    required this.slotId,
    this.fetchSlot,
    this.joinSlot,
    this.leaveSlot,
    this.shareText,
  });

  final String slotId;
  final SlotFetcher? fetchSlot;
  final SlotMutation? joinSlot;
  final SlotMutation? leaveSlot;
  final SlotShare? shareText;

  @override
  State<SlotDetailScreen> createState() => _SlotDetailScreenState();
}

class _SlotDetailScreenState extends State<SlotDetailScreen> {
  Map<String, dynamic>? _slot;
  bool _loading = true;
  bool _busy = false;
  String? _error;
  Duration _clockOffset = Duration.zero;
  bool _deadlineRefreshInFlight = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<Map<String, dynamic>> _fetch() async {
    if (widget.fetchSlot case final fetch?) return fetch(widget.slotId);
    final response = await ApiClient.instance
        .get<Map<String, dynamic>>('/slots/${widget.slotId}');
    return response.data ?? <String, dynamic>{};
  }

  Future<Map<String, dynamic>> _join() async {
    if (widget.joinSlot case final join?) return join(widget.slotId);
    final response = await ApiClient.instance
        .post<Map<String, dynamic>>('/slots/${widget.slotId}/join');
    return response.data ?? <String, dynamic>{};
  }

  Future<Map<String, dynamic>> _leave() async {
    if (widget.leaveSlot case final leave?) return leave(widget.slotId);
    final response = await ApiClient.instance
        .post<Map<String, dynamic>>('/slots/${widget.slotId}/leave');
    return response.data ?? <String, dynamic>{};
  }

  Future<void> _load({bool quiet = false}) async {
    if (!quiet && mounted) setState(() => _loading = true);
    try {
      final slot = await _fetch();
      final serverTime =
          DateTime.tryParse(slot['serverTime']?.toString() ?? '');
      if (!mounted) return;
      setState(() {
        _slot = slot;
        if (serverTime != null) {
          _clockOffset = serverTime.difference(DateTime.now());
        }
        _loading = false;
        _error = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        if (_slot == null) _error = 'Could not load this slot.';
      });
    }
  }

  Future<void> _refreshAfterDeadline() async {
    if (_deadlineRefreshInFlight || !mounted) return;
    _deadlineRefreshInFlight = true;
    await Future<void>.delayed(const Duration(seconds: 2));
    for (var attempt = 0; attempt < 3 && mounted; attempt++) {
      await _load(quiet: true);
      if (!mounted || _slot?['status'] != 'OPEN') break;
      if (attempt < 2) await Future<void>.delayed(const Duration(seconds: 2));
    }
    _deadlineRefreshInFlight = false;
  }

  Future<void> _performAction({required bool join}) async {
    setState(() => _busy = true);
    try {
      final result = join ? await _join() : await _leave();
      final updated = result['slot'];
      if (updated is Map && mounted) {
        setState(() => _slot = Map<String, dynamic>.from(updated));
      }
      if (join && mounted) {
        final congratulation = result['congratulation'];
        await showModalBottomSheet<void>(
          context: context,
          showDragHandle: true,
          builder: (context) => SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Congratulations!',
                      style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 12),
                  Text(congratulation is Map
                      ? congratulation['message']?.toString() ??
                          'You joined this slot.'
                      : 'You joined this slot.'),
                ],
              ),
            ),
          ),
        );
        await _load(quiet: true);
      }
    } on DioException catch (error) {
      if (mounted) {
        final body = error.response?.data;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(body is Map
              ? body['message']?.toString() ?? 'Action failed.'
              : 'Please log in and try again.'),
        ));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Action failed. Please try again.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmLeave() async {
    final shouldLeave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Leave this slot?'),
        content: const Text('You will not receive a booking if you leave.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep my place'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Leave slot'),
          ),
        ],
      ),
    );
    if (shouldLeave == true && mounted) {
      await _performAction(join: false);
    }
  }

  DateTime? _deadline(Map<String, dynamic> slot) =>
      DateTime.tryParse(slot['deadline']?.toString() ?? '');

  double _elapsedProgress(Map<String, dynamic> slot) {
    final createdAt = DateTime.tryParse(slot['createdAt']?.toString() ?? '');
    final deadline = _deadline(slot);
    if (createdAt == null || deadline == null) return 0;
    final lifetime = deadline.difference(createdAt).inMilliseconds;
    if (lifetime <= 0) return 1;
    final now = DateTime.now().add(_clockOffset);
    return (now.difference(createdAt).inMilliseconds / lifetime)
        .clamp(0.0, 1.0)
        .toDouble();
  }

  double _currentDiscount(Map<String, dynamic> slot) =>
      (slot['currentDiscountPercent'] as num?)?.toDouble() ??
      (slot['baseDiscountPercent'] as num?)?.toDouble() ??
      1.0;

  double _finalDiscount(Map<String, dynamic> slot) =>
      (slot['finalDiscountPercent'] as num?)?.toDouble() ?? 1.5;

  String _formatDeadline(DateTime? deadline) => deadline == null
      ? 'Unavailable'
      : DateFormat('d MMM, h:mm a').format(deadline.toLocal());

  Future<void> _share(Map<String, dynamic> slot) async {
    final title =
        slot['linkedProductName']?.toString().trim().isNotEmpty == true
            ? slot['linkedProductName'].toString()
            : slot['productName']?.toString() ?? 'group booking';
    final text = 'Join my slot for $title on BuyTogether. Discount grows up to '
        '${_finalDiscount(slot).toStringAsFixed(2)}% by '
        '${_formatDeadline(_deadline(slot))}. Slot ID: ${widget.slotId}';
    if (widget.shareText case final share?) {
      await share(text);
    } else {
      await SharePlus.instance.share(ShareParams(text: text));
    }
  }

  Future<void> _openBooking() async {
    await Navigator.pushNamed(context, '/bookings');
  }

  Widget _buildHeroCard(Map<String, dynamic> slot) {
    final current = _currentDiscount(slot);
    final finalDiscount = _finalDiscount(slot);
    final deadline = _deadline(slot);
    return Card(
      color: AppColors.primaryGreenColor,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Text('${current.toStringAsFixed(2)}% now',
                      style:
                          Theme.of(context).textTheme.headlineSmall?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              )),
                ),
                Text('${finalDiscount.toStringAsFixed(2)}% at deadline',
                    textAlign: TextAlign.right,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        )),
              ],
            ),
            const SizedBox(height: 18),
            LinearProgressIndicator(
              value: _elapsedProgress(slot),
              minHeight: 9,
              borderRadius: BorderRadius.circular(8),
              color: Colors.white,
              backgroundColor: Colors.white.withValues(alpha: .28),
            ),
            const SizedBox(height: 10),
            const Text('Discount grows a little every day',
                style: TextStyle(color: Colors.white)),
            const SizedBox(height: 12),
            Text('Final discount at deadline: ${_formatDeadline(deadline)}',
                style: const TextStyle(color: Colors.white)),
            const SizedBox(height: 8),
            SlotCountdown(
              key: ValueKey('${slot['deadline']}:${slot['serverTime']}'),
              deadline: deadline,
              clockOffset: _clockOffset,
              onReachedZero: _refreshAfterDeadline,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGroupSection(Map<String, dynamic> slot) {
    final count = (slot['participantCount'] as num?)?.toInt() ?? 0;
    final minimum = (slot['minParticipants'] as num?)?.toInt() ?? 1;
    final stock = (slot['stockQuantity'] as num?)?.toInt();
    final quantity = (slot['quantityPerUser'] as num?)?.toInt() ?? 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Group', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 6),
        Text('$count joined', style: Theme.of(context).textTheme.bodyMedium),
        if (stock != null && stock < count) ...[
          const SizedBox(height: 6),
          const Text('Limited stock, first come first served'),
        ],
        if (minimum > 1) ...[
          const SizedBox(height: 14),
          Text('Minimum $minimum needed: ${count.clamp(0, minimum)}/$minimum'),
          const SizedBox(height: 6),
          LinearProgressIndicator(
            value: (count / minimum).clamp(0.0, 1.0).toDouble(),
            minHeight: 7,
          ),
          const SizedBox(height: 6),
          const Text(
            'If the minimum is not reached, this slot is cancelled and no booking is made.',
          ),
        ],
        if (quantity > 1) ...[
          const SizedBox(height: 8),
          Text('Quantity per user: $quantity'),
        ],
      ],
    );
  }

  Widget _buildActions(Map<String, dynamic> slot) {
    final status = slot['status']?.toString();
    final isMember = slot['isMember'] == true;
    final deadline = _deadline(slot);
    final beforeDeadline =
        deadline == null || deadline.isAfter(DateTime.now().add(_clockOffset));
    if (status == 'CANCELLED') return const SizedBox.shrink();
    if (status == 'CLOSED' && slot['myBookingId'] != null) {
      return SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: _busy ? null : _openBooking,
          child: const Text('View my booking'),
        ),
      );
    }
    if (status == 'CLOSED') {
      return const SizedBox(
        width: double.infinity,
        child: FilledButton(onPressed: null, child: Text('Slot closed')),
      );
    }
    if (status != 'OPEN' || !beforeDeadline) {
      return const SizedBox(
        width: double.infinity,
        child: FilledButton(onPressed: null, child: Text('Closing…')),
      );
    }
    if (isMember) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: null,
              child: const Text("You're in ✓"),
            ),
          ),
          TextButton(
            onPressed: _busy ? null : _confirmLeave,
            child: const Text('Leave slot'),
          ),
        ],
      );
    }
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: _busy ? null : () => _performAction(join: true),
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primaryGreenColor,
          padding: const EdgeInsets.symmetric(vertical: 14),
        ),
        child: _busy
            ? const SizedBox.square(
                dimension: 22,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: Colors.white),
              )
            : const Text('Join slot'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final slot = _slot;
    final productDescription =
        slot?['linkedProductDescription']?.toString().trim();
    final title =
        slot?['linkedProductName']?.toString().trim().isNotEmpty == true
            ? slot!['linkedProductName'].toString()
            : slot?['productName']?.toString() ?? '';
    final category = slot?['categoryId'];
    final categoryName =
        category is Map ? category['name']?.toString().trim() : null;
    return Scaffold(
      backgroundColor: const Color(0xffF6F7F5),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: IconButton(
          tooltip: '',
          onPressed: () => Navigator.maybePop(context),
          icon: const BackButtonIcon(),
        ),
        title: const Text('Slot details'),
        backgroundColor: const Color(0xffF6F7F5),
        actions: [
          IconButton(
            tooltip: 'Share slot',
            onPressed: slot == null ? null : () => _share(slot),
            icon: const Icon(Icons.share_outlined),
          ),
        ],
      ),
      body: _loading && slot == null
          ? const Center(child: CircularProgressIndicator())
          : slot == null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_error ?? 'Could not load this slot.'),
                      const SizedBox(height: 8),
                      TextButton(onPressed: _load, child: const Text('Retry')),
                    ],
                  ),
                )
              : SizedBox.expand(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 600),
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                        children: [
                          if (slot['status'] == 'CANCELLED')
                            Container(
                              margin: const EdgeInsets.only(bottom: 16),
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: Colors.grey.shade300,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                'This slot was cancelled${slot['cancelReason'] == null ? '.' : ': ${slot['cancelReason']}'}',
                              ),
                            ),
                          Text(title,
                              style: Theme.of(context).textTheme.headlineSmall),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              if (categoryName != null &&
                                  categoryName.isNotEmpty)
                                Chip(label: Text(categoryName)),
                              if (slot['city']?.toString().isNotEmpty == true)
                                Chip(label: Text(slot['city'].toString())),
                            ],
                          ),
                          const SizedBox(height: 12),
                          _buildHeroCard(slot),
                          if (slot['isMember'] == true &&
                              slot['status'] == 'OPEN')
                            Card(
                              color: Colors.white,
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Text(
                                  'Your discount: ${_currentDiscount(slot).toStringAsFixed(2)}% now, ${_finalDiscount(slot).toStringAsFixed(2)}% at the deadline',
                                ),
                              ),
                            ),
                          const SizedBox(height: 12),
                          _buildGroupSection(slot),
                          if (productDescription != null &&
                              productDescription.isNotEmpty) ...[
                            const SizedBox(height: 20),
                            Text('About',
                                style: Theme.of(context).textTheme.titleMedium),
                            const SizedBox(height: 6),
                            Text(productDescription),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
      bottomNavigationBar: slot == null
          ? null
          : SafeArea(
              top: false,
              child: Align(
                alignment: Alignment.center,
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 600),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                    child: _buildActions(slot),
                  ),
                ),
              ),
            ),
    );
  }
}

class SlotCountdown extends StatefulWidget {
  const SlotCountdown({
    super.key,
    required this.deadline,
    required this.clockOffset,
    required this.onReachedZero,
    this.now,
  });

  final DateTime? deadline;
  final Duration clockOffset;
  final VoidCallback onReachedZero;
  final DateTime Function()? now;

  static String formatRemaining(Duration remaining) {
    if (remaining <= Duration.zero) return 'Closing…';
    final seconds = remaining.inSeconds;
    final days = seconds ~/ Duration.secondsPerDay;
    final hours = (seconds ~/ Duration.secondsPerHour) % 24;
    final minutes = (seconds ~/ Duration.secondsPerMinute) % 60;
    final secs = seconds % 60;
    final prefix = days > 0 ? '${days}d ' : '';
    return '$prefix${hours}h ${minutes}m ${secs.toString().padLeft(2, '0')}s left';
  }

  @override
  State<SlotCountdown> createState() => _SlotCountdownState();
}

class _SlotCountdownState extends State<SlotCountdown> {
  Timer? _timer;
  bool _notified = false;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  @override
  void didUpdateWidget(covariant SlotCountdown oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.deadline != widget.deadline ||
        oldWidget.clockOffset != widget.clockOffset) {
      _notified = false;
      _startTimer();
    }
  }

  Duration _remaining() {
    final deadline = widget.deadline;
    if (deadline == null) return Duration.zero;
    return deadline.difference(
        (widget.now?.call() ?? DateTime.now()).add(widget.clockOffset));
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    if (_remaining() <= Duration.zero) {
      scheduleMicrotask(_tick);
    }
  }

  void _tick() {
    if (!mounted) return;
    if (_remaining() <= Duration.zero) {
      _timer?.cancel();
      setState(() {});
      if (!_notified) {
        _notified = true;
        widget.onReachedZero();
      }
      return;
    }
    setState(() {});
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Text(
        SlotCountdown.formatRemaining(_remaining()),
        key: const ValueKey('slot-countdown'),
        style:
            const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
      );
}
