import 'package:flutter/material.dart';

import '../../core/network/api_client.dart';
import '../../Services/Providers/auth.provider.dart';
import '../../Screens/admin/access_screen.dart';
import '../../ui/design_system.dart';

class AdminUsersScreen extends StatefulWidget {
  const AdminUsersScreen({super.key});
  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  bool _loading = true;
  List _users = [];
  bool _isAdmin = false;

  @override
  void initState() {
    super.initState();
    _checkAdminAndLoad();
  }

  Future<void> _checkAdminAndLoad() async {
    final auth = AuthProvider.of(context);
    if (auth.isAdmin) {
      setState(() => _isAdmin = true);
      await _loadUsers();
    } else {
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(
          context,
          '/access-denied',
          (_) => false,
        );
      }
    }
  }

  Future<void> _loadUsers() async {
    try {
      final response =
          await ApiClient.instance.get<Map<String, dynamic>>('/admin/users');
      if (mounted) {
        setState(() => _users = response.data?['users'] ?? []);
        _loading = false;
      }
    } catch (_) {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _toggleUserStatus(int userId, String currentStatus) async {
    try {
      await ApiClient.instance.patch(
        '/admin/users/$userId/status',
        data: {'status': currentStatus == 'active' ? 'suspended' : 'active'},
      );
      if (mounted) {
        await _loadUsers();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to update user status')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Users'),
      leading: IconButton(
        icon: const Icon(Icons.arrow_back),
        onPressed: () => Navigator.pop(context),
      ),
    ),
    body: _isAdmin
        ? _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView.builder(
                padding: const EdgeInsets.all(AppSpacing.lg),
                itemCount: _users.length,
                itemBuilder: (context, index) {
                  final user = _users[index];
                  return Card(
                    margin: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              CircleAvatar(
                                backgroundColor:
                                    AppColors.emerald.withValues(alpha: 0.2),
                                child: Icon(AppIcons.user, color: AppColors.emerald),
                              ),
                              const SizedBox(width: AppSpacing.md),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      user['name'] ?? 'Unknown',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                      ),
                                    ),
                                    const SizedBox(height: AppSpacing.xs),
                                    Text(
                                      user['email'] ?? '',
                                      style: TextStyle(
                                        color: AppColors.bodyColor.withValues(alpha: 0.7),
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              if (user['status'] == 'active')
                                OutlinedButton.icon(
                                  icon: const Icon(Icons.lock_open),
                                  label: const Text('Suspend'),
                                  onPressed: () =>
                                      _toggleUserStatus(user['id'], 'active'),
                                ),
                              if (user['status'] != 'active')
                                OutlinedButton.icon(
                                  icon: const Icon(Icons.lock),
                                  label: const Text('Activate'),
                                  onPressed: () =>
                                      _toggleUserStatus(user['id'], 'active'),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              )
        : AccessDeniedScreen(),
  );
}