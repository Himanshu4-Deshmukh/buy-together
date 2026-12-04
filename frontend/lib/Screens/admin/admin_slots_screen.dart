import 'package:flutter/material.dart';

import '../../ui/design_system.dart';
import 'admin_api.dart';
import 'admin_error.dart';
import 'admin_guard.dart';
import 'admin_navigation.dart';

const _slotCategoryOrder = <String>[
  'Automobile',
  'Electronics & Gadgets',
  'Construction Material',
  'Properties',
];

String? _slotCategoryName(Map<String, dynamic> category) {
  final slug = category['slug']?.toString().trim().toLowerCase();
  final name = category['name']?.toString().trim().toLowerCase();
  if (slug == 'automobile' || name == 'automobile') return 'Automobile';
  if (slug == 'electronics-gadgets' || name == 'electronics & gadgets') {
    return 'Electronics & Gadgets';
  }
  if (slug == 'construction-material' || name == 'construction material') {
    return 'Construction Material';
  }
  if (slug == 'property-buying' ||
      name == 'property' ||
      name == 'properties' ||
      name == 'property buying') {
    return 'Properties';
  }
  return null;
}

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
  String _error = 'Could not load slot categories.';
  String _status = '';
  int _page = 1;
  int _pages = 1;
  Map<String, dynamic>? _selectedCategory;
  List<Map<String, dynamic>> _categories = [];
  List<Map<String, dynamic>> _slots = [];

  String get _selectedCategoryId =>
      (_selectedCategory?['_id'] ?? _selectedCategory?['id'] ?? '').toString();

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    setState(() {
      _loading = true;
      _failed = false;
      _error = 'Could not load slot categories.';
    });
    try {
      final body = await widget.api.get(
        '/admin/categories',
        query: const {'page': 1, 'limit': 50},
      );
      final categories = <Map<String, dynamic>>[];
      final seenCategoryNames = <String>{};
      for (final value in body['items'] as List? ?? const []) {
        if (value is! Map) continue;
        final item = Map<String, dynamic>.from(value);
        if (item['kind']?.toString().toUpperCase() == 'LISTING' ||
            item['isActive'] == false) {
          continue;
        }
        final displayName = _slotCategoryName(item);
        if (displayName == null || !seenCategoryNames.add(displayName)) {
          continue;
        }
        categories.add({...item, 'name': displayName});
      }
      categories.sort(
        (first, second) => _slotCategoryOrder
            .indexOf(first['name'] as String)
            .compareTo(_slotCategoryOrder.indexOf(second['name'] as String)),
      );
      if (!mounted) return;
      setState(() {
        _categories = categories;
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

  Future<void> _loadSlots({bool append = false}) async {
    if (_selectedCategoryId.isEmpty) return;
    setState(() {
      _loading = true;
      _failed = false;
      _error = 'Could not load slots.';
    });
    try {
      final body = await widget.api.get(
        '/admin/slots',
        query: {
          'categoryId': _selectedCategoryId,
          if (_status.isNotEmpty) 'status': _status,
          'page': append ? _page + 1 : 1,
          'limit': 20,
        },
      );
      final slots = (body['items'] as List? ?? const [])
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
      if (!mounted) return;
      setState(() {
        _slots = append ? [..._slots, ...slots] : slots;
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

  void _openCategory(Map<String, dynamic> category) {
    setState(() {
      _selectedCategory = category;
      _slots = [];
      _status = '';
      _page = 1;
      _pages = 1;
    });
    _loadSlots();
  }

  void _backToCategories() {
    setState(() {
      _selectedCategory = null;
      _slots = [];
      _status = '';
      _loading = false;
      _failed = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final selectedCategory = _selectedCategory;
    return Scaffold(
      appBar: AppBar(
        leading: selectedCategory == null
            ? null
            : IconButton(
                tooltip: 'Back to categories',
                icon: const Icon(Icons.arrow_back),
                onPressed: _backToCategories,
              ),
        title: Text(selectedCategory?['name']?.toString() ?? 'Slots'),
      ),
      bottomNavigationBar: const AdminNavigation(currentIndex: 1),
      body: selectedCategory == null ? _categoryBody() : _slotsBody(),
    );
  }

  Widget _categoryBody() {
    if (_loading && _categories.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_failed && _categories.isEmpty) {
      return AdminLoadFailure(message: _error, onRetry: _loadCategories);
    }
    return RefreshIndicator(
      onRefresh: _loadCategories,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          Text('Choose a category',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          if (_categories.isEmpty)
            const Padding(
              padding: EdgeInsets.all(AppSpacing.xxl),
              child: Center(child: Text('No slot categories available.')),
            )
          else
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _categories.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: AppSpacing.sm,
                mainAxisSpacing: AppSpacing.sm,
                childAspectRatio: 1.65,
              ),
              itemBuilder: (context, index) {
                final category = _categories[index];
                final name = category['name']?.toString() ?? 'Category';
                return Card(
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => _openCategory(category),
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.folder_outlined,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _slotsBody() {
    if (_loading && _slots.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_failed && _slots.isEmpty) {
      return AdminLoadFailure(message: _error, onRetry: _loadSlots);
    }
    return RefreshIndicator(
      onRefresh: _loadSlots,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          DropdownButtonFormField<String>(
            initialValue: _status,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Filter by status'),
            items: const [
              DropdownMenuItem(value: '', child: Text('All statuses')),
              DropdownMenuItem(value: 'OPEN', child: Text('Open')),
              DropdownMenuItem(value: 'CLOSED', child: Text('Closed')),
              DropdownMenuItem(value: 'CANCELLED', child: Text('Cancelled')),
            ],
            onChanged: (value) {
              setState(() {
                _status = value ?? '';
                _slots = [];
                _page = 1;
              });
              _loadSlots();
            },
          ),
          const SizedBox(height: AppSpacing.sm),
          if (_slots.isEmpty)
            const Padding(
              padding: EdgeInsets.all(AppSpacing.xxl),
              child: Center(child: Text('No slots in this category.')),
            ),
          for (final slot in _slots)
            Card(
              child: ListTile(
                title: Text(
                  slot['productName']?.toString() ?? 'Untitled slot',
                ),
                subtitle: Text(slot['city']?.toString() ?? ''),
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
                onPressed: _loadSlots,
                child: const Text('Retry'),
              ),
            ),
          if (_page < _pages)
            Center(
              child: OutlinedButton(
                onPressed: _loading ? null : () => _loadSlots(append: true),
                child: const Text('Load more'),
              ),
            ),
        ],
      ),
    );
  }
}
