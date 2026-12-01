import 'package:flutter/material.dart';

import '../../ui/design_system.dart';
import 'admin_api.dart';
import 'admin_error.dart';
import 'admin_guard.dart';
import 'admin_navigation.dart';

class AdminSlotsScreen extends StatelessWidget {
  const AdminSlotsScreen({super.key, this.api});
  final AdminApi? api;

  @override
  Widget build(BuildContext context) =>
      AdminGuard(child: _AdminSlotsContent(api: api ?? defaultAdminApi));
}

class _AdminSlotsContent extends StatefulWidget {
  const _AdminSlotsContent({required this.api});
  final AdminApi api;

  @override
  State<_AdminSlotsContent> createState() => _AdminSlotsScreenState();
}

class _AdminSlotsScreenState extends State<_AdminSlotsContent> {
  bool _loading = true;
  bool _failed = false;
  String _error = 'Could not load slots.';
  String _status = '';
  int _page = 1;
  int _pages = 1;
  List<Map<String, dynamic>> _slots = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool append = false}) async {
    if (mounted) {
      setState(() {
        _loading = true;
        _failed = false;
      });
    }
    try {
      final body = await widget.api.get(
        '/admin/slots',
        query: {
          if (_status.isNotEmpty) 'status': _status,
          'page': append ? _page + 1 : 1,
          'limit': 20,
        },
      );
      final items = (body['items'] as List? ?? const [])
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
      if (mounted) {
        setState(() {
          _slots = append ? [..._slots, ...items] : items;
          final pagination = body['pagination'];
          _page = append ? _page + 1 : 1;
          _pages = pagination is Map
              ? int.tryParse(pagination['pages']?.toString() ?? '') ?? 1
              : 1;
          _loading = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _loading = false;
          _failed = true;
          _error = adminErrorMessage(error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Slots')),
      bottomNavigationBar: const AdminNavigation(currentIndex: 1),
      body: _loading && _slots.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : _failed && _slots.isEmpty
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_error),
                  const SizedBox(height: AppSpacing.md),
                  FilledButton(onPressed: _load, child: const Text('Retry')),
                ],
              ),
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 800),
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    children: [
                      DropdownButtonFormField<String>(
                        initialValue: _status,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Filter by status',
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: '',
                            child: Text('All statuses'),
                          ),
                          DropdownMenuItem(value: 'OPEN', child: Text('Open')),
                          DropdownMenuItem(
                            value: 'CLOSED',
                            child: Text('Closed'),
                          ),
                          DropdownMenuItem(
                            value: 'CANCELLED',
                            child: Text('Cancelled'),
                          ),
                        ],
                        onChanged: (value) {
                          setState(() {
                            _status = value ?? '';
                            _slots = [];
                            _page = 1;
                          });
                          _load();
                        },
                      ),
                      const SizedBox(height: AppSpacing.md),
                      if (_slots.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(AppSpacing.xxl),
                          child: Center(child: Text('No slots found.')),
                        ),
                      for (final slot in _slots)
                        Card(
                          child: ListTile(
                            title: Text(
                              slot['productName']?.toString() ??
                                  'Untitled slot',
                            ),
                            subtitle: Text(
                              '${slot['categoryName'] ?? 'Category'} · ${slot['city'] ?? ''}',
                            ),
                            trailing: Text(slot['status']?.toString() ?? ''),
                            onTap: () => Navigator.pushNamed(
                              context,
                              '/admin/slots/detail',
                              arguments: (slot['_id'] ?? slot['id']).toString(),
                            ),
                          ),
                        ),
                      if (_failed)
                        ListTile(
                          title: Text(_error),
                          trailing: TextButton(
                            onPressed: _load,
                            child: const Text('Retry'),
                          ),
                        ),
                      if (_page < _pages)
                        Center(
                          child: OutlinedButton(
                            onPressed: _loading
                                ? null
                                : () => _load(append: true),
                            child: const Text('Load more'),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}
