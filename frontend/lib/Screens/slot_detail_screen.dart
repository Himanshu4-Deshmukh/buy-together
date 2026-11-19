import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../app_colors.dart';
import '../core/network/api_client.dart';
import '../ui/design_system.dart';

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
          backgroundColor: AppColors.surface,
          builder: (context) => SuccessSheet(
            title: 'Congratulations!',
            message: congratulation is Map
                ? congratulation['message']?.toString() ??
                    'You joined this slot.'
                : 'You joined this slot.',
            actionLabel: 'View my groups',
            onAction: () {
              Navigator.pop(context);
              Navigator.pushNamed(context, '/groups');
            },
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
          AppButton(
            label: 'Leave slot',
            compact: true,
            variant: AppButtonVariant.danger,
            onPressed: () => Navigator.pop(context, true),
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
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.xl),
        gradient: const LinearGradient(
          colors: [AppColors.navyColor, AppColors.royalBlueColor],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.royalBlueColor.withValues(alpha: 0.2),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'CURRENT DISCOUNT',
                      style: TextStyle(
                        color: Color(0xFFDCE6FF),
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      '${current.toStringAsFixed(2)}% now',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 28,
                        height: 1.1,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.7,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Text(
                    'FINAL TARGET',
                    style: TextStyle(
                      color: Color(0xFFDCE6FF),
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    '${finalDiscount.toStringAsFixed(2)}%',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: _elapsedProgress(slot)),
              duration: AppMotion.normal,
              curve: AppMotion.curve,
              builder: (context, value, _) => LinearProgressIndicator(
                value: value,
                minHeight: 9,
                color: AppColors.tealAccent,
                backgroundColor: Colors.white.withValues(alpha: 0.24),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          const Text(
            'Discount grows a little every day',
            style: TextStyle(color: Color(0xFFDCE6FF), fontSize: 12),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Final discount at deadline: ${_formatDeadline(deadline)}',
            style: const TextStyle(color: Colors.white, fontSize: 12.5),
          ),
          const SizedBox(height: AppSpacing.sm),
          SlotCountdown(
            key: ValueKey('${slot['deadline']}:${slot['serverTime']}'),
            deadline: deadline,
            clockOffset: _clockOffset,
            onReachedZero: _refreshAfterDeadline,
          ),
        ],
      ),
    );
  }

  Widget _buildGroupSection(Map<String, dynamic> slot) {
    final count = (slot['participantCount'] as num?)?.toInt() ?? 0;
    final minimum = (slot['minParticipants'] as num?)?.toInt() ?? 1;
    final stock = (slot['stockQuantity'] as num?)?.toInt();
    final quantity = (slot['quantityPerUser'] as num?)?.toInt() ?? 1;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                'Group',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textColor,
                ),
              ),
              const Spacer(),
              StatusPill(
                label: '$count joined',
                icon: AppIcons.groups,
                color: AppColors.royalBlueColor,
                backgroundColor: AppColors.royalSoft,
                compact: true,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            slot['status'] == 'OPEN'
                ? '${count + 1} people are saving together on this slot.'
                : '$count people were part of this slot.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppColors.mutedTextColor,
                ),
          ),
          if (stock != null && stock < count) ...[
            const SizedBox(height: AppSpacing.md),
            _inlineNotice(
              icon: AppIcons.warning,
              color: AppColors.warningColor,
              background: AppColors.warningSoft,
              text: 'Limited stock, first come first served',
            ),
          ],
          if (minimum > 1) ...[
            const SizedBox(height: AppSpacing.lg),
            AppProgress(
              value: (count / minimum).clamp(0.0, 1.0).toDouble(),
              color: AppColors.tealAccent,
              backgroundColor: AppColors.canvasColor,
              label: 'Minimum $minimum needed: ${count.clamp(0, minimum)}/$minimum',
              trailing: '${((count / minimum).clamp(0.0, 1.0) * 100).round()}%',
            ),
            const SizedBox(height: AppSpacing.md),
            _inlineNotice(
              icon: AppIcons.info,
              color: AppColors.mutedTextColor,
              background: AppColors.canvasColor,
              text:
                  'If the minimum is not reached, this slot is cancelled and no booking is made.',
            ),
          ],
          if (quantity > 1) ...[
            const SizedBox(height: AppSpacing.md),
            _inlineNotice(
              icon: AppIcons.package,
              color: AppColors.royalBlueColor,
              background: AppColors.royalSoft,
              text: 'Quantity per user: $quantity',
            ),
          ],
        ],
      ),
    );
  }

  Widget _inlineNotice({
    required IconData icon,
    required Color color,
    required Color background,
    required String text,
  }) =>
      Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                text,
                style: TextStyle(color: color, fontSize: 12, height: 1.4),
              ),
            ),
          ],
        ),
      );

  Widget _buildActions(Map<String, dynamic> slot) {
    final status = slot['status']?.toString();
    final isMember = slot['isMember'] == true;
    final deadline = _deadline(slot);
    final beforeDeadline =
        deadline == null || deadline.isAfter(DateTime.now().add(_clockOffset));
    if (status == 'CANCELLED') return const SizedBox.shrink();
    if (status == 'CLOSED' && slot['myBookingId'] != null) {
      return AppButton(
        label: 'View my booking',
        icon: AppIcons.orders,
        onPressed: _busy ? null : _openBooking,
        expanded: true,
      );
    }
    if (status == 'CLOSED') {
      return AppButton(
        label: 'Slot closed',
        onPressed: null,
        expanded: true,
        variant: AppButtonVariant.secondary,
      );
    }
    if (status != 'OPEN' || !beforeDeadline) {
      return AppButton(
        label: 'Closing…',
        onPressed: null,
        expanded: true,
        variant: AppButtonVariant.secondary,
      );
    }
    if (isMember) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppButton(
            label: "You're in ✓",
            icon: AppIcons.checkCircle,
            onPressed: null,
            expanded: true,
          ),
          TextButton(
            onPressed: _busy ? null : _confirmLeave,
            child: const Text('Leave slot'),
          ),
        ],
      );
    }
    return AppButton(
      label: 'Join slot',
      icon: AppIcons.groups,
      onPressed: _busy ? null : () => _performAction(join: true),
      loading: _busy,
      expanded: true,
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
    final status = slot?['status']?.toString();
    return Scaffold(
      backgroundColor: AppColors.canvasColor,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: Padding(
          padding: const EdgeInsets.only(left: AppSpacing.md),
          child: AppIconButton(
            icon: AppIcons.chevronLeft,
            tooltip: 'Back',
            onPressed: () => Navigator.maybePop(context),
          ),
        ),
        title: const Text('Slot details'),
        actions: [
          AppIconButton(
            icon: AppIcons.share,
            tooltip: 'Share slot',
            onPressed: slot == null ? null : () => _share(slot),
          ),
          const SizedBox(width: AppSpacing.sm),
        ],
      ),
      body: _loading && slot == null
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.royalBlueColor),
            )
          : slot == null
              ? AppStateView(
                  icon: AppIcons.alert,
                  title: _error ?? 'Could not load this slot.',
                  description: 'Check your connection and try again.',
                  actionLabel: 'Retry',
                  onAction: () => _load(),
                  error: true,
                )
              : SizedBox.expand(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 720),
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.lg,
                          AppSpacing.md,
                          AppSpacing.lg,
                          AppSpacing.xl,
                        ),
                        children: [
                          if (slot['status'] == 'CANCELLED')
                            Container(
                              margin: const EdgeInsets.only(
                                bottom: AppSpacing.lg,
                              ),
                              padding: const EdgeInsets.all(AppSpacing.lg),
                              decoration: BoxDecoration(
                                color: AppColors.errorSoft,
                                borderRadius:
                                    BorderRadius.circular(AppRadius.lg),
                                border: Border.all(
                                  color: AppColors.errorColor.withValues(
                                    alpha: 0.18,
                                  ),
                                ),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    AppIcons.warning,
                                    color: AppColors.errorColor,
                                    size: 19,
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  Expanded(
                                    child: Text(
                                      'This slot was cancelled${slot['cancelReason'] == null ? '.' : ': ${slot['cancelReason']}'}',
                                      style: const TextStyle(
                                        color: AppColors.errorColor,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          Text(
                            title,
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.sm,
                            children: [
                              if (status != null)
                                StatusPill(
                                  label: status.toLowerCase(),
                                  color: switch (status) {
                                    'OPEN' => AppColors.successColor,
                                    'CLOSED' => AppColors.royalBlueColor,
                                    _ => AppColors.errorColor,
                                  },
                                  backgroundColor: switch (status) {
                                    'OPEN' => AppColors.successSoft,
                                    'CLOSED' => AppColors.royalSoft,
                                    _ => AppColors.errorSoft,
                                  },
                                  icon: status == 'OPEN'
                                      ? AppIcons.checkCircle
                                      : AppIcons.info,
                                ),
                              if (categoryName != null &&
                                  categoryName.isNotEmpty)
                                StatusPill(
                                  label: categoryName,
                                  color: AppColors.navyColor,
                                  backgroundColor: AppColors.navySoft,
                                ),
                              if (slot['city']?.toString().isNotEmpty == true)
                                StatusPill(
                                  label: slot['city'].toString(),
                                  icon: AppIcons.mapPin,
                                  color: AppColors.mutedTextColor,
                                  backgroundColor: AppColors.canvasColor,
                                ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          _buildHeroCard(slot),
                          if (slot['isMember'] == true &&
                              slot['status'] == 'OPEN') ...[
                            const SizedBox(height: AppSpacing.md),
                            _inlineNotice(
                              icon: AppIcons.percent,
                              color: AppColors.tealAccent,
                              background: AppColors.tealSoft,
                              text:
                                  'Your discount: ${_currentDiscount(slot).toStringAsFixed(2)}% now, ${_finalDiscount(slot).toStringAsFixed(2)}% at the deadline',
                            ),
                          ],
                          const SizedBox(height: AppSpacing.lg),
                          _buildGroupSection(slot),
                          if (productDescription != null &&
                              productDescription.isNotEmpty) ...[
                            const SizedBox(height: AppSpacing.xl),
                            Text(
                              'About',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              productDescription,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(
                                    color: AppColors.mutedTextColor,
                                    height: 1.55,
                                  ),
                            ),
                          ],
                          const SizedBox(height: AppSpacing.xl),
                          _inlineNotice(
                            icon: AppIcons.shieldCheck,
                            color: AppColors.royalBlueColor,
                            background: AppColors.royalSoft,
                            text:
                                'Verified group slot · A booking is created automatically when the slot closes.',
                          ),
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
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Container(
                    decoration: const BoxDecoration(
                      color: AppColors.surface,
                      border: Border(
                        top: BorderSide(color: AppColors.borderColor),
                      ),
                    ),
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.md,
                      AppSpacing.lg,
                      AppSpacing.md,
                    ),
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
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.schedule, size: 15, color: Colors.white),
          const SizedBox(width: AppSpacing.sm),
          Text(
            SlotCountdown.formatRemaining(_remaining()),
            key: const ValueKey('slot-countdown'),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 12.5,
            ),
          ),
        ],
      );
}
