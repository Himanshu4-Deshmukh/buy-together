import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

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
  bool _requiresLogin = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final response =
          await ApiClient.instance.get<Map<String, dynamic>>('/users/me/slots');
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
        _requiresLogin = false;
      });
    } on DioException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _requiresLogin = error.response?.statusCode == 401;
        _error = _requiresLogin
            ? 'Your session has expired. Log in again to see your groups and orders.'
            : 'Could not load your groups and orders. Check your connection and try again.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _requiresLogin = false;
        _error = 'Could not load your groups and orders. Try again.';
      });
    }
  }

  Map<String, dynamic> _slotOf(Map<String, dynamic> record) {
    final nestedSlot = record['slotId'];
    final slot = nestedSlot is Map
        ? Map<String, dynamic>.from(nestedSlot)
        : Map<String, dynamic>.from(record);
    final id = slot['_id'] ?? slot['id'] ?? nestedSlot;
    if (id != null) slot['_id'] = id.toString();
    return slot;
  }

  String _remainingText(Map<String, dynamic> slot) {
    final deadline = DateTime.tryParse(slot['deadline']?.toString() ?? '');
    if (deadline == null) return 'Deadline unavailable';
    final remaining = deadline.difference(DateTime.now());
    if (remaining.isNegative) return 'Closed';
    if (remaining.inDays > 0) {
      return '${remaining.inDays}d ${remaining.inHours % 24}h left';
    }
    return '${remaining.inHours.toString().padLeft(2, '0')}:${(remaining.inMinutes % 60).toString().padLeft(2, '0')} left';
  }

  double _discountProgress(Map<String, dynamic> slot) {
    if (slot['status'] != 'OPEN') {
      return slot['discountStatus'] == 'READY' ? 1 : 0;
    }
    final start = DateTime.tryParse(slot['createdAt']?.toString() ?? '');
    final deadline = DateTime.tryParse(slot['deadline']?.toString() ?? '');
    if (start == null || deadline == null) return 0;
    final duration = deadline.difference(start).inMilliseconds;
    if (duration <= 0) return 1;
    return DateTime.now().difference(start).inMilliseconds.clamp(0, duration) /
        duration;
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: AppColors.ivory,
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
            indicatorColor: AppColors.goldDeep,
            indicatorWeight: 3,
            labelColor: AppColors.emerald,
            unselectedLabelColor: AppColors.bodyColor,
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
                    actionLabel: _requiresLogin ? 'Log in' : 'Try again',
                    onAction: _requiresLogin
                        ? () => Navigator.pushNamed(context, '/login')
                        : _load,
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
    final isOpen = status == 'OPEN';
    final statusColor = switch (status) {
      'OPEN' => AppColors.success,
      'CLOSED' => AppColors.emeraldLight,
      _ => AppColors.error,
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
                  color: AppColors.goldSoft,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: const Icon(
                  AppIcons.groups,
                  size: 21,
                  color: AppColors.emeraldLight,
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
              const Icon(AppIcons.clock, size: 15, color: AppColors.bodyColor),
              const SizedBox(width: 6),
              Text(
                _remainingText(slot),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.bodyColor,
                ),
              ),
              const Spacer(),
              Text(
                '$participants joined',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.emerald,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          AppProgress(
            value: _discountProgress(slot),
            color: isOpen ? AppColors.success : AppColors.emeraldLight,
            label: isOpen ? 'Buying period' : 'Final discount',
            trailing: isOpen
                ? '${((slot['currentDiscountPercent'] as num?)?.toDouble() ?? 0).toStringAsFixed(2)}% today'
                : slot['discountStatus'] == 'READY'
                    ? 'Ready'
                    : 'Being finalised',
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
              color: AppColors.success,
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
                color: AppColors.emerald,
                fontWeight: FontWeight.w800,
                fontSize: 15,
              ),
            ),
        ],
      ),
    );
  }
}
