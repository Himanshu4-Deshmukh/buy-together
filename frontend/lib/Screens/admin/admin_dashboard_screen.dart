import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/network/api_client.dart';
import '../../core/network/workflow_realtime_client.dart';
import '../../ui/design_system.dart';
import 'admin_error.dart';
import 'admin_navigation.dart';
import 'admin_guard.dart';

class AdminDashboardScreen extends StatelessWidget {
  const AdminDashboardScreen({super.key, this.fetchDashboard});

  final Future<Map<String, dynamic>> Function()? fetchDashboard;

  @override
  Widget build(BuildContext context) =>
      AdminGuard(child: _AdminDashboardContent(fetchDashboard: fetchDashboard));
}

class _AdminDashboardContent extends StatefulWidget {
  const _AdminDashboardContent({this.fetchDashboard});
  final Future<Map<String, dynamic>> Function()? fetchDashboard;

  @override
  State<_AdminDashboardContent> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<_AdminDashboardContent> {
  StreamSubscription<Map<String, dynamic>>? _realtimeSubscription;
  bool _loading = true;
  bool _failed = false;
  String _error = 'Could not load the dashboard.';
  Map<String, dynamic>? _stats;

  @override
  void initState() {
    super.initState();
    unawaited(WorkflowRealtimeClient.instance.connect());
    _realtimeSubscription =
        WorkflowRealtimeClient.instance.events.listen((event) {
      if (event['event'] == 'property:discount-revealed' && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Final offer revealed to slot members.')),
        );
      }
    });
    _loadStats();
  }

  @override
  void dispose() {
    _realtimeSubscription?.cancel();
    super.dispose();
  }

  Future<void> _loadStats() async {
    try {
      final stats = widget.fetchDashboard != null
          ? await widget.fetchDashboard!()
          : (await ApiClient.instance.get<Map<String, dynamic>>(
              '/admin/dashboard',
            ))
              .data;
      if (!mounted) return;
      setState(() {
        _stats = stats;
        _failed = stats == null;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _failed = true;
        _error = adminErrorMessage(error);
        _loading = false;
      });
    }
  }

  Future<void> _retry() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    await _loadStats();
  }

  int? _count(String key) {
    final source = _stats;
    if (source == null) return null;
    final totals = source['totals'];
    final value = (totals is Map ? totals[key] : null) ?? source[key];
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '');
  }

  @override
  Widget build(BuildContext context) {
    final cards = <_StatCard>[];
    void add(
      String label,
      String key,
      IconData icon,
      String route, {
      String? subtitle,
    }) {
      final count = _count(key);
      if (count != null) {
        cards.add(
          _StatCard(
            label: label,
            value: count.toString(),
            icon: icon,
            route: route,
            subtitle: subtitle,
          ),
        );
      }
    }

    add('Users', 'users', Icons.people_outline, '/admin/users');
    final openSlots = _count('openSlots');
    final awaitingReveal = _count('closedSlotsAwaitingReveal');
    final slotSummary = [
      if (openSlots != null) '$openSlots open',
      if (awaitingReveal != null) '$awaitingReveal awaiting reveal',
    ].join(' · ');
    add(
      'Slots',
      'slots',
      Icons.groups_outlined,
      '/admin/slots',
      subtitle: slotSummary.isEmpty ? null : slotSummary,
    );
    add(
      'Bookings',
      'bookings',
      Icons.receipt_long_outlined,
      '/admin/bookings',
    );
    add(
      'Properties',
      'properties',
      Icons.apartment_outlined,
      '/admin/properties',
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard'),
        actions: [
          IconButton(
            tooltip: 'Notifications',
            icon: const Icon(Icons.notifications_outlined),
            onPressed: () => Navigator.pushNamed(context, '/notifications'),
          ),
          IconButton(
            tooltip: 'Admin profile',
            icon: const Icon(Icons.account_circle_outlined),
            onPressed: () => Navigator.pushNamed(context, '/admin/profile'),
          ),
          const SizedBox(width: 4),
        ],
      ),
      bottomNavigationBar: const AdminNavigation(currentIndex: 0),
      body: _buildBody(cards),
    );
  }

  Widget _buildBody(List<_StatCard> cards) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_failed) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error),
            const SizedBox(height: 12),
            FilledButton(onPressed: _retry, child: const Text('Retry')),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _loadStats,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.xl,
            ),
            children: [
              Container(
                padding: const EdgeInsets.all(AppSpacing.xl),
                decoration: BoxDecoration(
                  color: AppColors.emerald,
                  borderRadius: BorderRadius.circular(AppRadius.xl),
                  gradient: const LinearGradient(
                    colors: [AppColors.emerald, AppColors.emeraldLight],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Operations overview',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 23,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: AppSpacing.xs),
                    Text(
                      'Monitor members, group slots, bookings and Properties from one place.',
                      style: TextStyle(color: Colors.white70, height: 1.45),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              Text('At a glance',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: AppSpacing.md),
              LayoutBuilder(
                builder: (context, constraints) {
                  final columns = constraints.maxWidth >= 900
                      ? 4
                      : constraints.maxWidth >= 560
                          ? 2
                          : 1;
                  final width =
                      (constraints.maxWidth - (columns - 1) * AppSpacing.md) /
                          columns;
                  return Wrap(
                    spacing: AppSpacing.md,
                    runSpacing: AppSpacing.md,
                    children: cards
                        .map((card) => SizedBox(width: width, child: card))
                        .toList(),
                  );
                },
              ),
              if (cards.isEmpty) const Text('No dashboard data yet.'),
              const SizedBox(height: AppSpacing.xl),
              Text('Quick access',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: AppSpacing.md),
              LayoutBuilder(
                builder: (context, constraints) {
                  final columns = constraints.maxWidth >= 720 ? 2 : 1;
                  final width =
                      (constraints.maxWidth - (columns - 1) * AppSpacing.md) /
                          columns;
                  final actions = <_QuickAction>[
                    _QuickAction(
                      'Manage slots',
                      'Review active and closed group slots',
                      Icons.groups_outlined,
                      '/admin/slots',
                    ),
                    _QuickAction(
                      'Manage bookings',
                      'Review customers and booking progress',
                      Icons.receipt_long_outlined,
                      '/admin/bookings',
                    ),
                    _QuickAction(
                      'Manage users',
                      'Search members and account status',
                      Icons.people_outline,
                      '/admin/users',
                    ),
                    _QuickAction(
                      'Manage Properties',
                      'Create and update listing information',
                      Icons.apartment_outlined,
                      '/admin/properties',
                    ),
                    _QuickAction(
                      'Discounts',
                      'Manage construction material discounts',
                      Icons.local_offer_outlined,
                      '/admin/discounts',
                    ),
                    _QuickAction(
                      'Construction orders',
                      'Review delivery and fulfillment updates',
                      Icons.local_shipping_outlined,
                      '/admin/construction-orders',
                    ),
                    _QuickAction(
                      'Admin activity',
                      'Review recent administrative changes',
                      Icons.history,
                      '/admin/activity',
                    ),
                  ];
                  return Wrap(
                    spacing: AppSpacing.md,
                    runSpacing: AppSpacing.md,
                    children: [
                      for (final action in actions)
                        SizedBox(
                          width: width,
                          child: _QuickActionCard(action: action),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.route,
    this.subtitle,
  });

  final String label;
  final String value;
  final IconData icon;
  final String route;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        button: true,
        label: '$label: $value${subtitle == null ? '' : ', $subtitle'}',
        child: InkWell(
          onTap: () => Navigator.pushNamed(context, route),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: AppColors.emeraldSoft,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Icon(icon, color: scheme.primary),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, style: Theme.of(context).textTheme.bodySmall),
                      Text(
                        value,
                        style:
                            Theme.of(context).textTheme.headlineSmall?.copyWith(
                                  color: AppColors.headingColor,
                                  fontWeight: FontWeight.w800,
                                ),
                      ),
                      if (subtitle != null)
                        Text(
                          subtitle!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                    ],
                  ),
                ),
                Icon(Icons.arrow_outward_rounded,
                    size: 18, color: scheme.onSurfaceVariant),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _QuickAction {
  const _QuickAction(this.title, this.subtitle, this.icon, this.route);
  final String title;
  final String subtitle;
  final IconData icon;
  final String route;
}

class _QuickActionCard extends StatelessWidget {
  const _QuickActionCard({required this.action});
  final _QuickAction action;

  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.pushNamed(context, action.route),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: [
                Icon(action.icon, color: AppColors.emerald),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(action.title,
                          style: Theme.of(context).textTheme.titleSmall),
                      const SizedBox(height: 2),
                      Text(action.subtitle,
                          style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded,
                    color: AppColors.captionColor),
              ],
            ),
          ),
        ),
      );
}
