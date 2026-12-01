import 'package:flutter/material.dart';

import '../../Services/Providers/auth.provider.dart';
import '../../ui/design_system.dart';
import 'admin_api.dart';
import 'admin_error.dart';
import 'admin_guard.dart';
import 'admin_navigation.dart';

class AdminUsersScreen extends StatelessWidget {
  const AdminUsersScreen({super.key, this.api});
  final AdminApi? api;

  @override
  Widget build(BuildContext context) =>
      AdminGuard(child: _UsersContent(api: api ?? defaultAdminApi));
}

class _UsersContent extends StatefulWidget {
  const _UsersContent({required this.api});
  final AdminApi api;

  @override
  State<_UsersContent> createState() => _UsersContentState();
}

class _UsersContentState extends State<_UsersContent> {
  final _search = TextEditingController();
  bool _loading = true;
  bool _failed = false;
  String _error = 'Could not load users.';
  String _role = '';
  String _status = '';
  int _page = 1;
  int _pages = 1;
  final Set<String> _busyIds = {};
  List<Map<String, dynamic>> _users = [];

  String get _currentUserId {
    final user = AuthProvider.of(context).userProfile;
    return (user?['_id'] ?? user?['id'] ?? '').toString();
  }

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadUsers({bool append = false}) async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final body = await widget.api.get(
        '/admin/users',
        query: {
          'page': append ? _page + 1 : 1,
          'limit': 20,
          if (_search.text.trim().isNotEmpty) 'q': _search.text.trim(),
          if (_role.isNotEmpty) 'role': _role,
          if (_status.isNotEmpty) 'status': _status,
        },
      );
      final rows = (body['items'] as List? ?? const [])
          .whereType<Map>()
          .map((row) => Map<String, dynamic>.from(row))
          .toList();
      if (!mounted) return;
      setState(() {
        _users = append ? [..._users, ...rows] : rows;
        final pagination = body['pagination'];
        _page = append ? _page + 1 : 1;
        _pages = pagination is Map
            ? int.tryParse(pagination['pages']?.toString() ?? '') ?? 1
            : 1;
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

  Future<void> _toggleUserStatus(Map<String, dynamic> user) async {
    final id = (user['_id'] ?? user['id'] ?? '').toString();
    if (id.isEmpty || id == _currentUserId || !_busyIds.add(id)) return;
    final currentStatus = user['status']?.toString().toUpperCase() ?? 'ACTIVE';
    final nextStatus = currentStatus == 'ACTIVE' ? 'SUSPENDED' : 'ACTIVE';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          nextStatus == 'SUSPENDED' ? 'Suspend user?' : 'Activate user?',
        ),
        content: Text(
          'Change this account status to ${nextStatus.toLowerCase()}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(nextStatus == 'SUSPENDED' ? 'Suspend' : 'Activate'),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      _busyIds.remove(id);
      if (mounted) setState(() {});
      return;
    }
    setState(() {});
    try {
      await widget.api.patch(
        '/admin/users/$id/status',
        data: {'status': nextStatus},
      );
      _message(
        nextStatus == 'SUSPENDED' ? 'User suspended.' : 'User activated.',
      );
      await _loadUsers();
    } catch (error) {
      _message(adminErrorMessage(error));
    } finally {
      _busyIds.remove(id);
      if (mounted) setState(() {});
    }
  }

  void _message(String value) {
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(value)));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Users')),
    bottomNavigationBar: const AdminNavigation(currentIndex: 3),
    body: _loading && _users.isEmpty
        ? const Center(child: CircularProgressIndicator())
        : _failed && _users.isEmpty
        ? AdminLoadFailure(message: _error, onRetry: _loadUsers)
        : RefreshIndicator(
            onRefresh: _loadUsers,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                TextField(
                  controller: _search,
                  decoration: InputDecoration(
                    labelText: 'Search name or email',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.search),
                      onPressed: _loadUsers,
                    ),
                  ),
                  onSubmitted: (_) => _loadUsers(),
                ),
                const SizedBox(height: AppSpacing.md),
                const Text('Role'),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final role in const [
                      '',
                      'CUSTOMER',
                      'SELLER',
                      'ADMIN',
                      'SUPER_ADMIN',
                    ])
                      ChoiceChip(
                        label: Text(
                          role.isEmpty ? 'All' : role.replaceAll('_', ' '),
                        ),
                        selected: _role == role,
                        onSelected: (_) {
                          setState(() {
                            _role = role;
                            _users = [];
                          });
                          _loadUsers();
                        },
                      ),
                  ],
                ),
                const Text('Status'),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final status in const ['', 'ACTIVE', 'SUSPENDED'])
                      ChoiceChip(
                        label: Text(status.isEmpty ? 'All' : status),
                        selected: _status == status,
                        onSelected: (_) {
                          setState(() {
                            _status = status;
                            _users = [];
                          });
                          _loadUsers();
                        },
                      ),
                  ],
                ),
                if (_failed)
                  ListTile(
                    title: Text(_error),
                    trailing: TextButton(
                      onPressed: _loadUsers,
                      child: const Text('Retry'),
                    ),
                  ),
                if (_users.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(AppSpacing.xxl),
                    child: Center(child: Text('No users found.')),
                  ),
                for (final user in _users)
                  Card(
                    margin: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user['fullName']?.toString() ?? 'Unknown',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text(user['email']?.toString() ?? ''),
                          Text(
                            'Roles: ${(user['roles'] as List? ?? const []).join(', ')}',
                          ),
                          Text('Status: ${user['status'] ?? 'ACTIVE'}'),
                          Align(
                            alignment: Alignment.centerRight,
                            child: OutlinedButton.icon(
                              onPressed:
                                  (user['roles'] as List? ?? const []).any(
                                        (role) =>
                                            role == 'ADMIN' ||
                                            role == 'SUPER_ADMIN',
                                      ) ||
                                      (user['_id'] ?? user['id']).toString() ==
                                          _currentUserId ||
                                      _busyIds.contains(
                                        (user['_id'] ?? user['id']).toString(),
                                      )
                                  ? null
                                  : () => _toggleUserStatus(user),
                              icon: const Icon(Icons.manage_accounts_outlined),
                              label: Text(
                                user['status']?.toString().toUpperCase() ==
                                        'SUSPENDED'
                                    ? 'Activate'
                                    : 'Suspend',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (_page < _pages)
                  Center(
                    child: OutlinedButton(
                      onPressed: _loading
                          ? null
                          : () => _loadUsers(append: true),
                      child: const Text('Load more'),
                    ),
                  ),
              ],
            ),
          ),
  );
}
