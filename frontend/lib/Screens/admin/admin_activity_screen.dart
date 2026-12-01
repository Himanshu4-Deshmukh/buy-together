import 'package:flutter/material.dart';

import '../../ui/design_system.dart';
import 'admin_api.dart';
import 'admin_error.dart';
import 'admin_guard.dart';
import 'admin_navigation.dart';

class AdminActivityScreen extends StatelessWidget {
  const AdminActivityScreen({super.key, this.api});
  final AdminApi? api;

  @override
  Widget build(BuildContext context) =>
      AdminGuard(child: _ActivityContent(api: api ?? defaultAdminApi));
}

class _ActivityContent extends StatefulWidget {
  const _ActivityContent({required this.api});
  final AdminApi api;

  @override
  State<_ActivityContent> createState() => _ActivityContentState();
}

class _ActivityContentState extends State<_ActivityContent> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _logs = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final body = await widget.api.get(
        '/admin/audit-logs',
        query: const {'page': 1, 'limit': 50},
      );
      final logs = (body['items'] as List? ?? const [])
          .whereType<Map>()
          .map((log) => Map<String, dynamic>.from(log))
          .toList();
      if (!mounted) return;
      setState(() {
        _logs = logs;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = adminErrorMessage(error);
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Activity')),
    bottomNavigationBar: const AdminNavigation(currentIndex: 0),
    body: _loading
        ? const Center(child: CircularProgressIndicator())
        : _error != null
        ? AdminLoadFailure(message: _error!, onRetry: _load)
        : RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                if (_logs.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(AppSpacing.xxl),
                    child: Center(child: Text('No admin activity yet.')),
                  ),
                for (final log in _logs)
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.history),
                      title: Text(
                        (log['action'] ?? 'Admin action').toString().replaceAll(
                          '_',
                          ' ',
                        ),
                      ),
                      subtitle: Text(
                        '${_adminName(log)} · ${log['targetType'] ?? ''} ${log['targetId'] ?? ''}${log['reason'] == null ? '' : '\n${log['reason']}'}',
                      ),
                      isThreeLine: log['reason'] != null,
                      trailing: Text(_date(log['createdAt'])),
                    ),
                  ),
              ],
            ),
          ),
  );
}

String _adminName(Map<String, dynamic> log) {
  final admin = log['adminId'];
  if (admin is Map) return admin['fullName']?.toString() ?? 'Admin';
  return 'Admin';
}

String _date(dynamic value) {
  final parsed = DateTime.tryParse(value?.toString() ?? '');
  if (parsed == null) return '';
  final local = parsed.toLocal();
  return '${local.year}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')}';
}
