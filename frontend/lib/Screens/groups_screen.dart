import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../core/network/api_client.dart';
import '../ui/design_system.dart';

class GroupsScreen extends StatefulWidget {
  const GroupsScreen({super.key});

  @override
  State<GroupsScreen> createState() => _GroupsScreenState();
}

class _GroupsScreenState extends State<GroupsScreen> {
  List<Map<String, dynamic>> _groups = [];
  List<Map<String, dynamic>> _orders = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final response = await ApiClient.instance
          .get<Map<String, dynamic>>('/users/me/slots');
      final data = response.data ?? <String, dynamic>{};
      final rawGroups = data['slots'];
      final rawOrders = data['bookings'];
      if (!mounted) return;
      setState(() {
        _groups = rawGroups is List
            ? rawGroups
                .whereType<Map>()
                .map((e) => Map<String, dynamic>.from(e))
                .toList()
            : <Map<String, dynamic>>[];
        _orders = rawOrders is List
            ? rawOrders
                .whereType<Map>()
                .map((e) => Map<String, dynamic>.from(e))
                .toList()
            : <Map<String, dynamic>>[];
        _loading = false;
        _error = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Sign in to see your groups and orders.';
      });
    }
  }

  Map<String, dynamic> _slotOf(Map<String, dynamic> membership) =>
      membership['slotId'] is Map
          ? Map<String, dynamic>.from(membership['slotId'] as Map)
          : <String, dynamic>{};

  String _remainingText(Map<String, dynamic> slot) {
    final deadline = DateTime.tryParse(slot['deadline']?.toString() ?? '');
    if (deadline == null) return 'Deadline unavailable';
    final remaining = deadline.difference(DateTime.now());
    if (remaining.isNegative) return 'Closed';
    if (remaining.inDays > 0) return '${remaining.inDays}d ${remaining.inHours % 24}h left';
    return '${remaining.inHours.toString().padLeft(2, '0')}:${(remaining.inMinutes % 60).toString().padLeft(2, '0')} left';
  }

  double _discountProgress(Map<String, dynamic> slot) {
    final current =
        (slot['lockedDiscountPercent'] as num?)?.toDouble() ?? 1.0;
    final finalPercent =
        (slot['finalDiscountPercent'] as num?)?.toDouble() ?? 1.5;
    return finalPercent <= 0 ? 1 : (current / finalPercent).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: AppColors.canvasColor,
        appBar: AppBar(
          title: const Text('My groups'),
          actions: [
            AppIconButton(
              icon: AppIcons.refresh,
              tooltip: 'Refresh groups',
              onPressed: _load,
            ),
            const SizedBox(width: AppSpacing.sm),
          ],
          bottom: const TabBar(
            indicatorColor: AppColors.royalBlueColor,
            indicatorWeight: 3,
            labelColor: AppColors.navyColor,
            unselectedLabelColor: AppColors.mutedTextColor,
            labelStyle: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            unselectedLabelStyle: TextStyle(fontSize: 13),
            tabs: [
              Tab(text: 'Active groups'),
              Tab(text: 'Orders'),
            ],
          ),
        ),
        body: _loading
            ? const AppSkeletonList(count: 4)
            : _error != null
                ? AppStateView(
                    icon: AppIcons.alert,
                    title: 'Unable to load your groups',
                    description: _error,
                    actionLabel: 'Try again',
                    onAction: _load,
                    error: true,
                  )
                : TabBarView(
                    children: [
                      RefreshIndicator(
                        onRefresh: _load,
                        child: _groups.isEmpty
                            ? ListView(
                                children: const [
                                  SizedBox(height: 120),
                                  AppStateView(
                                    icon: AppIcons.groups,
                                    title: 'No groups yet',
                                    description:
                                        'Join a slot from Explore and it will appear here.',
                                  ),
                                ],
                              )
                            : ListView.separated(
                                padding: const EdgeInsets.fromLTRB(
                                  AppSpacing.lg,
                                  AppSpacing.lg,
                                  AppSpacing.lg,
                                  100,
                                ),
                                itemCount: _groups.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: AppSpacing.md),
                                itemBuilder: (context, index) =>
                                    _groupCard(_groups[index]),
                              ),
                      ),
                      RefreshIndicator(
                        onRefresh: _load,
                        child: _orders.isEmpty
                            ? ListView(
                                children: const [
                                  SizedBox(height: 120),
                                  AppStateView(
                                    icon: AppIcons.orders,
                                    title: 'No orders yet',
                                    description:
                                        'Confirmed bookings are created when a slot closes.',
                                  ),
                                ],
                              )
                            : ListView.separated(
                                padding: const EdgeInsets.fromLTRB(
                                  AppSpacing.lg,
                                  AppSpacing.lg,
                                  AppSpacing.lg,
                                  100,
                                ),
                                itemCount: _orders.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: AppSpacing.md),
                                itemBuilder: (context, index) =>
                                    _orderCard(_orders[index]),
                              ),
                      ),
                    ],
                  ),
        bottomNavigationBar: AppBottomNavigationBar(
          currentIndex: 2,
          onTap: (index) => AppNavigation.go(context, index),
        ),
      ),
    );
  }

  Widget _groupCard(Map<String, dynamic> membership) {
    final slot = _slotOf(membership);
    final status = slot['status']?.toString() ?? 'OPEN';
    final participants = (slot['participantCount'] as num?)?.toInt() ?? 0;
    final minimum = (slot['minParticipants'] as num?)?.toInt() ?? 1;
    final isOpen = status == 'OPEN';
    final statusColor = switch (status) {
      'OPEN' => AppColors.successColor,
      'CLOSED' => AppColors.royalBlueColor,
      _ => AppColors.errorColor,
    };

    return AppCard(
      onTap: () => Navigator.of(context).pushNamed(
        '/slots/detail',
        arguments: slot['_id']?.toString() ?? '',
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.royalSoft,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: const Icon(
                  AppIcons.groups,
                  size: 21,
                  color: AppColors.royalBlueColor,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      slot['productName']?.toString() ?? 'Buying group',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      '${slot['city'] ?? 'Any city'} · ${slot['quantityPerUser'] ?? 1} per person',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              StatusPill(
                label: status.toLowerCase(),
                color: statusColor,
                backgroundColor: statusColor.withValues(alpha: 0.1),
                compact: true,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              const Icon(AppIcons.clock, size: 15, color: AppColors.mutedTextColor),
              const SizedBox(width: 6),
              Text(
                _remainingText(slot),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.mutedTextColor,
                ),
              ),
              const Spacer(),
              Text(
                '$participants joined',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.navyColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          AppProgress(
            value: isOpen && minimum > 1
                ? (participants / minimum).clamp(0.0, 1.0)
                : _discountProgress(slot),
            color: isOpen ? AppColors.tealAccent : AppColors.royalBlueColor,
            label: isOpen && minimum > 1
                ? 'Minimum $minimum participants'
                : 'Discount progress',
            trailing: isOpen && minimum > 1
                ? '$participants/$minimum'
                : '${(slot['lockedDiscountPercent'] ?? slot['finalDiscountPercent'] ?? 1).toString()}%',
          ),
        ],
      ),
    );
  }

  Widget _orderCard(Map<String, dynamic> booking) {
    final discount =
        (booking['lockedDiscountPercent'] as num?)?.toDouble() ?? 1.0;
    final price = booking['finalPrice'];
    return AppCard(
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.successSoft,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: const Icon(
              AppIcons.checkCircle,
              color: AppColors.successColor,
              size: 22,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  booking['productName']?.toString() ?? 'Booking',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Qty ${booking['quantityPerUser'] ?? 1} · ${discount.toStringAsFixed(2)}% off',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          if (price != null)
            Text(
              '₹${price.toString()}',
              style: const TextStyle(
                color: AppColors.navyColor,
                fontWeight: FontWeight.w800,
                fontSize: 15,
              ),
            ),
        ],
      ),
    );
  }
}
