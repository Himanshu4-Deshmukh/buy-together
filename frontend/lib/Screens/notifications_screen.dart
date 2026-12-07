import 'dart:async';

import 'package:flutter/material.dart';

import '../core/network/api_client.dart';
import '../core/network/workflow_realtime_client.dart';
import '../ui/design_system.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  StreamSubscription<Map<String, dynamic>>? _realtimeSubscription;
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String? _error;

  int get _unreadCount => _items.where((item) => item['isRead'] != true).length;

  @override
  void initState() {
    super.initState();
    unawaited(WorkflowRealtimeClient.instance.connect());
    _realtimeSubscription =
        WorkflowRealtimeClient.instance.events.listen((event) {
      if (event['event'] == 'notification:new' ||
          event['event'] == 'connection:restored') {
        _load();
      }
    });
    _load();
  }

  @override
  void dispose() {
    _realtimeSubscription?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final rows = await ApiClient.instance.list('/notifications');
      if (mounted) {
        setState(() => _items = rows
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList());
      }
    } catch (_) {
      if (mounted) {
        setState(() =>
            _error = 'Could not load notifications. Check your connection.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _read(String id) async {
    try {
      await ApiClient.instance.patch('/notifications/$id/read');
      await _load();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not mark this update as read.')),
        );
      }
    }
  }

  Future<void> _readAll() async {
    try {
      await ApiClient.instance.patch('/notifications/read-all');
      await _load();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not mark all updates as read.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.ivory,
        appBar: AppBar(
          title: const Text('Notifications'),
          actions: [
            AppButton(
              label: 'Mark all read',
              onPressed: _unreadCount == 0 || _loading ? null : _readAll,
              variant: AppButtonVariant.secondary,
              compact: true,
            ),
            const SizedBox(width: AppSpacing.md),
          ],
        ),
        bottomNavigationBar: AppBottomNavigationBar(
          currentIndex: 3,
          onTap: (index) => AppNavigation.go(context, index),
        ),
        body: _loading
            ? const AppSkeletonList(count: 5, itemHeight: 96)
            : _error != null
                ? AppStateView(
                    icon: AppIcons.alert,
                    title: 'Unable to load updates',
                    description: _error,
                    actionLabel: 'Try again',
                    onAction: _load,
                    error: true,
                  )
                : _items.isEmpty
                    ? const AppStateView(
                        icon: AppIcons.inbox,
                        title: 'You’re all caught up.',
                        description:
                            'Booking confirmations and group updates will appear here.',
                      )
                    : RefreshIndicator(
                        color: AppColors.emeraldLight,
                        onRefresh: _load,
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.lg,
                            AppSpacing.md,
                            AppSpacing.lg,
                            100,
                          ),
                          children: [
                            if (_unreadCount > 0)
                              Padding(
                                padding: const EdgeInsets.only(
                                  bottom: AppSpacing.md,
                                ),
                                child: StatusPill(
                                  label: '$_unreadCount unread',
                                  icon: AppIcons.notifications,
                                  color: AppColors.emeraldLight,
                                  backgroundColor: AppColors.goldSoft,
                                ),
                              ),
                            ..._items.map(_notificationCard),
                          ],
                        ),
                      ),
      );

  Widget _notificationCard(Map<String, dynamic> n) {
    final read = n['isRead'] == true;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: AppCard(
        onTap: () => _openNotification(n, read),
        color: read ? AppColors.surface : AppColors.goldSoft,
        borderColor: read
            ? AppColors.stone
            : AppColors.emeraldLight.withValues(alpha: 0.18),
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: read ? AppColors.ivory : AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Icon(
                read ? AppIcons.inbox : AppIcons.notifications,
                size: 20,
                color: read ? AppColors.bodyColor : AppColors.emeraldLight,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    n['title']?.toString() ?? 'Update',
                    style: TextStyle(
                      color: AppColors.headingColor,
                      fontSize: 14,
                      fontWeight: read ? FontWeight.w600 : FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    n['message']?.toString() ?? '',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          height: 1.45,
                        ),
                  ),
                ],
              ),
            ),
            if (!read)
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: AppColors.emeraldLight,
                  shape: BoxShape.circle,
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _openNotification(Map<String, dynamic> notification, bool read) {
    if (!read && notification['_id'] != null) {
      unawaited(_read(notification['_id'].toString()));
    }
    final data = notification['data'];
    final bookingId = data is Map ? data['bookingId']?.toString() : null;
    if (bookingId == null) return;
    final type = notification['type']?.toString();
    final route = type == 'TOKEN_PAYMENT_RECEIVED' ||
            (type == 'PROPERTY_OFFER_RESPONSE' &&
                data['response'] == 'ACCEPTED')
        ? '/token-payments'
        : type == 'DISCOUNT_REVEALED' || type == 'PROPERTY_OFFER_RESPONSE'
            ? '/bookings/flat_plot'
            : '/bookings';
    Navigator.pushNamed(context, route, arguments: bookingId);
  }
}
