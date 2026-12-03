import 'package:flutter/material.dart';

import '../../core/network/api_client.dart';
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
  bool _loading = true;
  bool _failed = false;
  String _error = 'Could not load the dashboard.';
  Map<String, dynamic>? _stats;

  @override
  void initState() {
    super.initState();
    _loadStats();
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
      'Token payments',
      'tokenPayments',
      Icons.payments_outlined,
      '/admin/token-payments',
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
          constraints: const BoxConstraints(maxWidth: 800),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              if (cards.isEmpty)
                const Text('No dashboard data yet.')
              else
                Wrap(spacing: 12, runSpacing: 12, children: cards),
              const SizedBox(height: 20),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.groups_outlined),
                      title: const Text('Manage slots'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.pushNamed(context, '/admin/slots'),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.receipt_long_outlined),
                      title: const Text('Manage bookings'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () =>
                          Navigator.pushNamed(context, '/admin/bookings'),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.payments_outlined),
                      title: const Text('Token Payments'),
                      subtitle: const Text('View received payments and receipts'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.pushNamed(context, '/admin/token-payments'),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.people_outline),
                      title: const Text('Manage users'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.pushNamed(context, '/admin/users'),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.local_shipping_outlined),
                      title: const Text('Construction orders'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.pushNamed(
                        context,
                        '/admin/construction-orders',
                      ),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.local_offer_outlined),
                      title: const Text('Discounts'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.pushNamed(context, '/admin/discounts'),
                    ),
                    if (_count('properties') != null) ...[
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.apartment_outlined),
                        title: const Text('Manage properties'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () =>
                            Navigator.pushNamed(context, '/admin/properties'),
                      ),
                    ],
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.history),
                      subtitle: const Text('Review recent admin changes'),
                      title: const Text('Activity'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () =>
                          Navigator.pushNamed(context, '/admin/activity'),
                    ),
                  ],
                ),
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
    return SizedBox(
      width: 180,
      child: Card(
        elevation: 0,
        color: scheme.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        child: Semantics(
          button: true,
          label: '$label: $value${subtitle == null ? '' : ', $subtitle'}',
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => Navigator.pushNamed(context, route),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icon, color: scheme.primary),
                  const SizedBox(height: 12),
                  Text(
                    value,
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w500,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(label, style: Theme.of(context).textTheme.bodyMedium),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
