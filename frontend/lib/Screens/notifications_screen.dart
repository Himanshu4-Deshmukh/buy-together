import 'package:flutter/material.dart';
import '../app_colors.dart';
import '../core/network/api_client.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rows = await ApiClient.instance.list('/notifications');
      if (mounted) {
        setState(() => _items = rows
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList());
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _read(String id) async {
    try {
      await ApiClient.instance.patch('/notifications/$id/read');
      await _load();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      backgroundColor: const Color(0xffF6F7F5),
      appBar: AppBar(
          title: const Text('Notifications'),
          backgroundColor: const Color(0xffF6F7F5),
          actions: [
            TextButton(
                onPressed: () async {
                  try {
                    await ApiClient.instance.patch('/notifications/read-all');
                    await _load();
                  } catch (_) {}
                },
                child: const Text('Mark all read'))
          ]),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
              ? const Center(child: Text('You’re all caught up.'))
              : ListView.builder(
                  padding: const EdgeInsets.all(14),
                  itemCount: _items.length,
                  itemBuilder: (_, i) {
                    final n = _items[i];
                    final read = n['isRead'] == true;
                    return Card(
                        color: read ? Colors.white : const Color(0xffEAF3EC),
                        child: ListTile(
                            leading: Icon(
                                read
                                    ? Icons.notifications_none
                                    : Icons.notifications_active_outlined,
                                color: AppColors.primaryGreenColor),
                            title: Text(n['title']?.toString() ?? 'Update',
                                style: TextStyle(
                                    fontWeight: read
                                        ? FontWeight.normal
                                        : FontWeight.bold)),
                            subtitle: Text(n['message']?.toString() ?? ''),
                            onTap: read
                                ? null
                                : () => _read(n['_id'].toString())));
                  }));
}
