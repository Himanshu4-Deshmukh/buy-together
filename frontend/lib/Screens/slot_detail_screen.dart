import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import 'bookings_screen.dart';
import '../core/network/api_client.dart';
import '../core/construction_materials.dart';
import '../core/my_slots_refresh.dart';
import '../core/automobile_flow.dart';
import '../core/utils/deadline_format.dart';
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
  bool _periodRefreshInFlight = false;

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

  Future<void> _refreshAfterBuyingPeriod() async {
    if (_periodRefreshInFlight || !mounted) return;
    _periodRefreshInFlight = true;
    await Future<void>.delayed(const Duration(seconds: 2));
    for (var attempt = 0; attempt < 3 && mounted; attempt++) {
      await _load(quiet: true);
      if (!mounted || _slot?['status'] != 'OPEN') break;
      if (attempt < 2) await Future<void>.delayed(const Duration(seconds: 2));
    }
    _periodRefreshInFlight = false;
  }

  Future<void> _performAction({required bool join}) async {
    setState(() => _busy = true);
    try {
      final result = join ? await _join() : await _leave();
      notifyMySlotsChanged();
      final updated = result['slot'];
      if (updated is Map && mounted) {
        setState(() => _slot = Map<String, dynamic>.from(updated));
      }
      if (join && mounted) {
        final updatedCategory = updated is Map ? updated['categoryId'] : null;
        final updatedCategoryName =
            updatedCategory is Map ? updatedCategory['name']?.toString() : null;
        final ordersRoute =
            BookingsScreen.routeForCategoryName(updatedCategoryName);
        final isConstructionOrder = ordersRoute == '/bookings/construction';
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
            actionLabel:
                isConstructionOrder ? 'View my orders' : 'View my groups',
            onAction: () {
              Navigator.pop(context);
              Navigator.pushNamed(
                context,
                isConstructionOrder ? ordersRoute! : '/groups',
              );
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

  DateTime? _endAt(Map<String, dynamic> slot) =>
      DateTime.tryParse(slot['deadline']?.toString() ?? '');

  double _elapsedProgress(Map<String, dynamic> slot) {
    final createdAt = DateTime.tryParse(slot['createdAt']?.toString() ?? '');
    final endAt = _endAt(slot);
    if (createdAt == null || endAt == null) return 0;
    final lifetime = endAt.difference(createdAt).inMilliseconds;
    if (lifetime <= 0) return 1;
    final now = DateTime.now().add(_clockOffset);
    return (now.difference(createdAt).inMilliseconds / lifetime)
        .clamp(0.0, 1.0)
        .toDouble();
  }

  double _currentDiscount(Map<String, dynamic> slot) =>
      (slot['currentDiscountPercent'] as num?)?.toDouble() ?? 1.0;

  double? _finalDiscount(Map<String, dynamic> slot) =>
      (slot['finalDiscountPercent'] as num?)?.toDouble();

  String _formatPeriodEndDate(Map<String, dynamic> slot) =>
      formatBuyingPeriodEndDate(
        lastJoinDate: slot['lastJoinDate']?.toString(),
        endTimestamp: slot['deadline']?.toString(),
      );

  int _revealDelayDays(Map<String, dynamic> slot) =>
      (slot['discountRevealDelayDays'] as num?)?.toInt() ?? 7;

  Widget _buyingPeriodInfo(Map<String, dynamic> slot) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xff2D9842),
          borderRadius: BorderRadius.circular(15),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 2),
              child: Icon(
                Icons.auto_awesome_rounded,
                color: Colors.white,
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Final discount update',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'After the buying period ends, your final discount will appear in My Bookings within ${_revealDelayDays(slot)} days.',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      height: 1.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _closedPeriodInfo(Map<String, dynamic> slot) {
    final revealed = slot['discountStatus'] == 'READY';
    final message = revealed
        ? 'Your final discount is available in My Bookings.'
        : 'Buying period ended. Your final discount will appear in My Bookings by ${formatIstInstantDate(slot['discountRevealAt']?.toString())}.';
    return Card(
      color: const Color(0xffF0F8F1),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xffCDE6D1)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Text(
          message,
          style: const TextStyle(color: Color(0xff26372A), height: 1.45),
        ),
      ),
    );
  }

  String _displayTitle(Map<String, dynamic> slot) {
    final linked = slot['linkedProductName']?.toString().trim() ?? '';
    final name = linked.isNotEmpty
        ? linked
        : slot['productName']?.toString() ?? 'group booking';
    final brand = slot['brandModel']?.toString().trim() ?? '';
    return brand.isNotEmpty && !name.toLowerCase().contains(brand.toLowerCase())
        ? '$name $brand'
        : name;
  }

  Future<void> _share(Map<String, dynamic> slot) async {
    final title = _displayTitle(slot);
    final link = Uri(
      scheme: 'buytogether',
      host: 'slots',
      pathSegments: [widget.slotId],
    );
    final text = 'Join my slot for $title on BuyTogether\n$link';
    if (widget.shareText case final share?) {
      await share(text);
    } else {
      await SharePlus.instance.share(ShareParams(text: text));
    }
  }

  Future<void> _openBooking() async {
    final category = _slot?['categoryId'];
    final categoryName = category is Map ? category['name']?.toString() : null;
    final bookingId = _slot?['myBookingId']?.toString();
    if (automobileBuyingFlowEnabled &&
        _slot?['automobileFlowEnabled'] == true &&
        isAutomobileCategory(category) &&
        bookingId != null &&
        bookingId.isNotEmpty) {
      await Navigator.pushNamed(context, '/bookings/$bookingId/auto');
      return;
    }
    final route =
        BookingsScreen.routeForCategoryName(categoryName) ?? '/bookings';
    await Navigator.pushNamed(context, route,
        arguments: bookingId);
  }

  Widget _automobileNextSteps(Map<String, dynamic> slot) {
    final closed = slot['status'] == 'CLOSED';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'What happens next',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.xs),
            const Text(
              'Once the buying period ends, follow your plan, vehicle, finance, paperwork and delivery updates in one place.',
            ),
            if (closed) ...[
              const SizedBox(height: AppSpacing.md),
              for (var index = 0; index < automobileFlowLabels.length; index++)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    radius: 13,
                    child: Text('${index + 1}'),
                  ),
                  title: Text(automobileFlowLabels[index]),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _joinOrConfirm(Map<String, dynamic> slot) async {
    final category = slot['categoryId'];
    final categoryName = category is Map ? category['name']?.toString() : '';
    final material = ConstructionMaterial.fromSlot(slot);
    if (categoryName?.toLowerCase().contains('construction material') != true ||
        material == null) {
      await _performAction(join: true);
      return;
    }
    final quantity =
        (slot['quantityPerUser'] as num?)?.toInt() ?? material.minimumQuantity;
    final unitPrice = (slot['unitPrice'] as num?)?.toDouble();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Confirm order'),
        content: Text(
          'Join this ${material.name.toLowerCase()} slot for $quantity ${material.unit}${unitPrice == null ? '' : ' at ₹${unitPrice.toStringAsFixed(2)} per ${material.unit}'}? Delivery is 7 days after the slot closes.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Confirm order'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) await _performAction(join: true);
  }

  Widget _buildHeroCard(Map<String, dynamic> slot) {
    final current = _currentDiscount(slot);
    final endAt = _endAt(slot);
    return Card(
      color: AppColors.primaryGreenColor,
      elevation: 4,
      shadowColor: Colors.black.withValues(alpha: 0.18),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  '${current.toStringAsFixed(2)}%',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 48,
                    height: 1,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1.5,
                  ),
                ),
                const SizedBox(width: 14),
                const Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Your discount today',
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        height: 1.15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Grows every day',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Text(
                  formatIstInstantDate(slot['createdAt']?.toString()),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final progress = _elapsedProgress(slot);
                      return SizedBox(
                        height: 20,
                        child: Stack(
                          alignment: Alignment.centerLeft,
                          children: [
                            Container(
                              height: 8,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.32),
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            FractionallySizedBox(
                              widthFactor: progress,
                              child: Container(
                                height: 8,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                            ),
                            Positioned(
                              left: (constraints.maxWidth - 18) * progress,
                              child: Container(
                                width: 18,
                                height: 18,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color:
                                          Colors.black.withValues(alpha: 0.2),
                                      blurRadius: 4,
                                      offset: const Offset(0, 1),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  _formatPeriodEndDate(slot),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.access_time_rounded,
                    color: Colors.white, size: 21),
                const SizedBox(width: 9),
                SlotCountdown(
                  key: ValueKey('${slot['deadline']}:${slot['serverTime']}'),
                  deadline: endAt,
                  clockOffset: _clockOffset,
                  onReachedZero: _refreshAfterBuyingPeriod,
                ),
              ],
            ),
            const SizedBox(height: 14),
            _buyingPeriodInfo(slot),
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
        Text(
          'Group',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: const Color(0xff202820),
                fontWeight: FontWeight.w700,
              ),
        ),
        const SizedBox(height: 6),
        Text(
          '$count joined',
          style: Theme.of(context)
              .textTheme
              .bodyMedium
              ?.copyWith(color: const Color(0xff59635B)),
        ),
        if (stock != null && stock < count) ...[
          const SizedBox(height: 6),
          const Text(
            'Limited stock, first come first served',
            style: TextStyle(color: Color(0xff59635B)),
          ),
        ],
        if (minimum > 1) ...[
          const SizedBox(height: AppSpacing.lg),
          AppProgress(
            value: (count / minimum).clamp(0.0, 1.0).toDouble(),
            target: 1,
            color: AppColors.emerald,
            backgroundColor: AppColors.stone,
            label:
                'Minimum $minimum needed: ${count.clamp(0, minimum)}/$minimum',
            trailing: '${((count / minimum).clamp(0.0, 1.0) * 100).round()}%',
          ),
          const SizedBox(height: AppSpacing.md),
          _inlineNotice(
            icon: AppIcons.info,
            color: AppColors.bodyColor,
            background: AppColors.ivory,
            text:
                'If the minimum is not reached, this slot is cancelled and no booking is made.',
          ),
        ],
        if (stock != null && stock < count) ...[
          const SizedBox(height: AppSpacing.md),
          _inlineNotice(
            icon: AppIcons.warning,
            color: AppColors.warning,
            background: AppColors.warningSoft,
            text: 'Limited stock, first come first served',
          ),
        ],
        if (quantity > 1) ...[
          const SizedBox(height: AppSpacing.md),
          _inlineNotice(
            icon: AppIcons.package,
            color: AppColors.emeraldLight,
            background: AppColors.goldSoft,
            text: 'Quantity per user: $quantity',
          ),
        ],
      ],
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
    final endAt = _endAt(slot);
    final beforeEnd =
        endAt == null || endAt.isAfter(DateTime.now().add(_clockOffset));
    if (status == 'CANCELLED') return const SizedBox.shrink();
    if (status == 'CLOSED') {
      return SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: _busy ? null : _openBooking,
          child: const Text('View my booking'),
        ),
      );
    }
    if (status != 'OPEN' || !beforeEnd) {
      return const SizedBox(
        width: double.infinity,
        child:
            FilledButton(onPressed: null, child: Text('Buying period ended')),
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
      onPressed: _busy ? null : () => _joinOrConfirm(slot),
      loading: _busy,
      expanded: true,
      variant: AppButtonVariant.premium,
    );
  }

  @override
  Widget build(BuildContext context) {
    final slot = _slot;
    final productDescription =
        slot?['linkedProductDescription']?.toString().trim();
    final title = slot == null ? '' : _displayTitle(slot);
    final category = slot?['categoryId'];
    final categoryName =
        category is Map ? category['name']?.toString().trim() : null;
    final status = slot?['status']?.toString();
    final showAutomobileFlow = automobileBuyingFlowEnabled &&
        slot?['automobileFlowEnabled'] == true &&
        isAutomobileCategory(category);
    return Scaffold(
      backgroundColor: Colors.white,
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
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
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
          ? const AppLoadingState(message: 'Opening your slot')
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
                      constraints: const BoxConstraints(maxWidth: 1000),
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
                                  color: AppColors.error.withValues(
                                    alpha: 0.18,
                                  ),
                                ),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    AppIcons.warning,
                                    color: AppColors.error,
                                    size: 19,
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  Expanded(
                                    child: Text(
                                      'This slot was cancelled${slot['cancelReason'] == null ? '.' : ': ${slot['cancelReason']}'}',
                                      style: const TextStyle(
                                        color: AppColors.error,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          buildProductPanel(title, categoryName),
                          const SizedBox(height: AppSpacing.md),
                          Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.sm,
                            children: [
                              if (status != null)
                                StatusPill(
                                  label: status.toLowerCase(),
                                  color: switch (status) {
                                    'OPEN' => AppColors.success,
                                    'CLOSED' => AppColors.emeraldLight,
                                    _ => AppColors.error,
                                  },
                                  backgroundColor: switch (status) {
                                    'OPEN' => AppColors.successSoft,
                                    'CLOSED' => AppColors.goldSoft,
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
                                  color: AppColors.emerald,
                                  backgroundColor: AppColors.emeraldSoft,
                                ),
                              if (slot['city']?.toString().isNotEmpty == true)
                                StatusPill(
                                  label: slot['city'].toString(),
                                  icon: AppIcons.mapPin,
                                  color: AppColors.bodyColor,
                                  backgroundColor: AppColors.ivory,
                                ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          _buildHeroCard(slot),
                          if (status == 'CLOSED') ...[
                            const SizedBox(height: AppSpacing.md),
                            _closedPeriodInfo(slot),
                          ],
                          if (showAutomobileFlow) ...[
                            const SizedBox(height: AppSpacing.md),
                            _automobileNextSteps(slot),
                          ],
                          if (slot['isMember'] == true &&
                              slot['status'] == 'OPEN') ...[
                            const SizedBox(height: AppSpacing.md),
                            _inlineNotice(
                              icon: AppIcons.percent,
                              color: AppColors.success,
                              background: AppColors.successSoft,
                              text: _finalDiscount(slot) == null
                                  ? 'Your discount is ${_currentDiscount(slot).toStringAsFixed(2)}% now and grows each day until the deadline.'
                                  : 'Your discount: ${_currentDiscount(slot).toStringAsFixed(2)}% now, ${_finalDiscount(slot)!.toStringAsFixed(2)}% at the deadline',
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
                                    color: AppColors.bodyColor,
                                    height: 1.55,
                                  ),
                            ),
                          ],
                          const SizedBox(height: AppSpacing.xl),
                          _inlineNotice(
                            icon: AppIcons.shieldCheck,
                            color: AppColors.emeraldLight,
                            background: AppColors.goldSoft,
                            text:
                                'Verified group slot · A booking is created automatically when the slot closes.',
                          ),
                          const SizedBox(height: AppSpacing.xl),
                          buildInfoTabs(slot, productDescription),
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
                  constraints: const BoxConstraints(maxWidth: 1000),
                  child: Container(
                    decoration: const BoxDecoration(
                      color: AppColors.surface,
                      border: Border(
                        top: BorderSide(color: AppColors.stone),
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

extension _SlotProductPanel on _SlotDetailScreenState {
  Widget buildProductPanel(String title, String? categoryName) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 700;
        final visual = Container(
          height: wide ? 240 : 180,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppColors.ivory, AppColors.sand],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: AppColors.stone),
          ),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.goldHairline),
                  ),
                  child: const Icon(
                    AppIcons.package,
                    size: 30,
                    color: AppColors.emerald,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                const Text(
                  'PRODUCT PREVIEW',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1,
                    color: AppColors.captionColor,
                  ),
                ),
              ],
            ),
          ),
        );
        final caption = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'GROUP BUYING SLOT',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
                color: AppColors.goldDeep,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              title,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            if (categoryName != null && categoryName.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                categoryName,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ],
        );
        return wide
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: visual),
                  const SizedBox(width: AppSpacing.xxl),
                  Expanded(child: caption),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  visual,
                  const SizedBox(height: AppSpacing.lg),
                  caption,
                ],
              );
      },
    );
  }
}

extension _SlotInfoTabs on _SlotDetailScreenState {
  Widget buildInfoTabs(Map<String, dynamic> slot, String? description) {
    final count = (slot['participantCount'] as num?)?.toInt() ?? 0;
    return DefaultTabController(
      length: 3,
      child: AppCard(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: TabBar(
                tabs: [
                  Tab(text: 'Details'),
                  Tab(text: 'Participants'),
                  Tab(text: 'FAQ'),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            SizedBox(
              height: 210,
              child: TabBarView(
                children: [
                  SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                    ),
                    child: Text(
                      description?.isNotEmpty == true
                          ? description!
                          : 'Details for this group slot will appear here.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                  SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: const BoxDecoration(
                            color: AppColors.goldSoft,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            AppIcons.groups,
                            color: AppColors.emerald,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Text(
                            '$count ${count == 1 ? 'person has' : 'people have'} joined this slot so far.',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                    ),
                    child: Column(
                      children: [
                        _faq('How does the discount grow?',
                            'The discount increases gradually while the slot is open, up to the final target at the deadline.'),
                        _faq('When is a booking created?',
                            'A booking is created automatically when the slot closes successfully.'),
                        _faq('What if the minimum is not reached?',
                            'The slot is cancelled and no booking is made.'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _faq(String question, String answer) => ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: Text(
          question,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: AppColors.headingColor,
          ),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Text(
              answer,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    height: 1.5,
                  ),
            ),
          ),
        ],
      );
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
    if (remaining <= Duration.zero) return 'Buying period ended';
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
          const Icon(AppIcons.clock, size: 15, color: AppColors.gold),
          const SizedBox(width: AppSpacing.sm),
          Text(
            SlotCountdown.formatRemaining(_remaining()),
            key: const ValueKey('slot-countdown'),
            style: const TextStyle(
              color: AppColors.ivory,
              fontWeight: FontWeight.w700,
              fontSize: 12.5,
            ),
          ),
        ],
      );
}
