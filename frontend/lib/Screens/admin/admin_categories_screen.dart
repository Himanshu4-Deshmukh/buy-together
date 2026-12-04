import 'package:flutter/material.dart';

import '../../ui/design_system.dart';
import 'admin_api.dart';
import 'admin_error.dart';
import 'admin_guard.dart';
import 'admin_navigation.dart';

class AdminCategoriesScreen extends StatelessWidget {
  const AdminCategoriesScreen({super.key, this.api});
  final AdminApi? api;

  @override
  Widget build(BuildContext context) =>
      AdminGuard(child: _Content(api: api ?? defaultAdminApi));
}

class _Content extends StatefulWidget {
  const _Content({required this.api});
  final AdminApi api;

  @override
  State<_Content> createState() => _ContentState();
}

class _ContentState extends State<_Content> {
  static const _pageSize = 20;
  bool _loading = true;
  bool _failed = false;
  int _page = 1;
  int _pages = 1;
  String _error = 'Could not load categories.';
  final Set<String> _busyIds = {};
  List<Map<String, dynamic>> _categories = [];

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  Future<void> _loadCategories({bool append = false}) async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final body = await widget.api.get(
        '/admin/categories',
        query: {'page': append ? _page + 1 : 1, 'limit': _pageSize},
      );
      final rows = (body['items'] as List? ?? const [])
          .whereType<Map>()
          .map((row) => Map<String, dynamic>.from(row))
          .toList();
      if (!mounted) return;
      setState(() {
        _categories = append ? [..._categories, ...rows] : rows;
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
        _loading = false;
        _failed = true;
        _error = adminErrorMessage(error);
      });
    }
  }

  Future<void> _showAddCategory() async {
    final created = await showDialog<bool>(
      context: context,
      builder: (_) => _AddCategoryDialog(api: widget.api),
    );
    if (created == true && mounted) {
      _message('Category created.');
      await _loadCategories();
    }
  }

  Future<void> _toggleCategoryActive(String id, bool active) async {
    if (!_busyIds.add(id)) return;
    setState(() {});
    try {
      await widget.api.patch('/categories/$id', data: {'isActive': !active});
      _message(active ? 'Category deactivated.' : 'Category activated.');
      await _loadCategories();
    } catch (error) {
      _message(adminErrorMessage(error));
    } finally {
      _busyIds.remove(id);
      if (mounted) setState(() {});
    }
  }

  void _message(String message) {
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Categories')),
        bottomNavigationBar: const AdminNavigation(currentIndex: 2),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _showAddCategory,
          icon: const Icon(Icons.add),
          label: const Text('Add category'),
        ),
        body: _loading && _categories.isEmpty
            ? const Center(child: CircularProgressIndicator())
            : _failed && _categories.isEmpty
                ? AdminLoadFailure(message: _error, onRetry: _loadCategories)
                : RefreshIndicator(
                    onRefresh: _loadCategories,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      children: [
                        if (_failed)
                          ListTile(
                            title: Text(_error),
                            trailing: TextButton(
                              onPressed: _loadCategories,
                              child: const Text('Retry'),
                            ),
                          ),
                        if (_categories.isEmpty)
                          const Padding(
                            padding: EdgeInsets.all(AppSpacing.xxl),
                            child: Center(child: Text('No categories found.')),
                          ),
                        for (final category in _categories)
                          Card(
                            margin:
                                const EdgeInsets.only(bottom: AppSpacing.md),
                            child: ListTile(
                              leading: const Icon(
                                AppIcons.category,
                                color: AppColors.emerald,
                              ),
                              title: Text(
                                  category['name']?.toString() ?? 'Unknown'),
                              subtitle: Text(
                                '${category['kind'] ?? 'SLOT'} - ${category['description'] ?? ''}',
                              ),
                              trailing: TextButton(
                                onPressed: _busyIds.contains(
                                  (category['_id'] ?? '').toString(),
                                )
                                    ? null
                                    : () => _toggleCategoryActive(
                                          (category['_id'] ?? category['id'])
                                              .toString(),
                                          category['isActive'] == true,
                                        ),
                                child: Text(
                                  category['isActive'] == true
                                      ? 'Deactivate'
                                      : 'Activate',
                                ),
                              ),
                            ),
                          ),
                        if (_page < _pages)
                          Center(
                            child: OutlinedButton(
                              onPressed: _loading
                                  ? null
                                  : () => _loadCategories(append: true),
                              child: const Text('Load more'),
                            ),
                          ),
                      ],
                    ),
                  ),
      );
}

class _AddCategoryDialog extends StatefulWidget {
  const _AddCategoryDialog({required this.api});
  final AdminApi api;

  @override
  State<_AddCategoryDialog> createState() => _AddCategoryDialogState();
}

class _AddCategoryDialogState extends State<_AddCategoryDialog> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _description = TextEditingController();
  String _kind = 'SLOT';
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await widget.api.post(
        '/admin/categories',
        data: {
          'name': _name.text.trim(),
          if (_description.text.trim().isNotEmpty)
            'description': _description.text.trim(),
          'kind': _kind,
        },
      );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(adminErrorMessage(error))));
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Add category'),
        content: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _name,
                  maxLength: 60,
                  decoration: const InputDecoration(labelText: 'Name'),
                  validator: (value) => (value?.trim().length ?? 0) < 2
                      ? 'Enter at least 2 characters.'
                      : null,
                ),
                TextFormField(
                  controller: _description,
                  maxLength: 200,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Description'),
                ),
                const SizedBox(height: AppSpacing.sm),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'SLOT', label: Text('Slot')),
                    ButtonSegment(value: 'LISTING', label: Text('Listing')),
                  ],
                  selected: {_kind},
                  onSelectionChanged: _saving
                      ? null
                      : (value) => setState(() => _kind = value.first),
                ),
                const SizedBox(height: AppSpacing.sm),
                const Text(
                  'Listing categories are for real estate listings, not group slots',
                  style: TextStyle(color: AppColors.bodyColor),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: _saving ? null : _create,
            child: _saving
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Create'),
          ),
        ],
      );
}
