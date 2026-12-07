import 'package:flutter/material.dart';

import '../../core/construction_materials.dart';
import '../../core/network/api_client.dart';
import 'add_discount_dialog.dart';
import 'admin_error.dart';
import 'admin_guard.dart';
import 'admin_navigation.dart';

class AdminDiscountsScreen extends StatelessWidget {
  const AdminDiscountsScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      const AdminGuard(child: _DiscountsContent());
}

class _DiscountsContent extends StatefulWidget {
  const _DiscountsContent();

  @override
  State<_DiscountsContent> createState() => _DiscountsContentState();
}

class _DiscountsContentState extends State<_DiscountsContent>
    with SingleTickerProviderStateMixin {
  static const _periods = ['daily', 'weekly', 'monthly'];
  late final TabController _tabs;
  List<Map<String, dynamic>> _discounts = [];
  List<Map<String, dynamic>> _history = [];
  final Map<String, List<String>> _brandsByCategory = {};
  bool _loading = true;
  bool _showAddDiscount = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: _periods.length, vsync: this)
      ..addListener(() => setState(() {}));
    _load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows =
          await ApiClient.instance.list('/admin/construction-orders/discounts');
      final historyRows = await ApiClient.instance
          .list('/admin/construction-orders/discounts/history');
      final brands = <String, List<String>>{};
      for (final category in ConstructionMaterial.all) {
        try {
          final response = await ApiClient.instance.get<Map<String, dynamic>>(
            '/construction-orders/${category.key}/brands',
          );
          brands[category.key] = (response.data?['brands'] as List? ?? const [])
              .whereType<Map>()
              .map((row) => row['name']?.toString() ?? '')
              .where((name) => name.isNotEmpty)
              .toList();
        } catch (_) {
          brands[category.key] = category.brandOptions.isEmpty
              ? [category.name]
              : category.brandOptions;
        }
      }
      if (!mounted) return;
      setState(() {
        _discounts = rows
            .whereType<Map>()
            .map((row) => Map<String, dynamic>.from(row))
            .toList();
        _history = historyRows
            .whereType<Map>()
            .map((row) => Map<String, dynamic>.from(row))
            .toList();
        _brandsByCategory
          ..clear()
          ..addAll(brands);
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = adminErrorMessage(error);
      });
    }
  }

  String get _period => _periods[_tabs.index];
  List<Map<String, dynamic>> get _visibleDiscounts =>
      _discounts.where((row) => row['period'] == _period).toList();

  Future<void> _editDiscount({Map<String, dynamic>? existing}) async {
    final formKey = GlobalKey<FormState>();
    var scope = existing?['scope'] == null || existing?['scope'] == 'all'
        ? 'ALL'
        : 'CATEGORY';
    var category = existing?['category_id']?.toString() ??
        ConstructionMaterial.all.first.key;
    var brand = existing?['brand_id']?.toString();
    var type = existing?['type']?.toString().toUpperCase() ?? 'PERCENT';
    var active = existing?['active'] as bool? ?? true;
    final valueController =
        TextEditingController(text: existing?['value']?.toString() ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) =>
          StatefulBuilder(builder: (context, setDialogState) {
        final categoryBrands = _brandsByCategory[category] ?? const <String>[];
        if (brand != null && !categoryBrands.contains(brand)) {
          brand = null;
        }
        return AlertDialog(
          title: Text(existing == null ? 'Add discount' : 'Edit discount'),
          content: SizedBox(
            width: 420,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                DropdownButtonFormField<String>(
                  initialValue: scope,
                  decoration: const InputDecoration(labelText: 'Applies to'),
                  items: const [
                    DropdownMenuItem(
                        value: 'ALL', child: Text('All categories')),
                    DropdownMenuItem(
                        value: 'CATEGORY', child: Text('One category')),
                  ],
                  onChanged: (value) =>
                      setDialogState(() => scope = value ?? 'ALL'),
                ),
                if (scope != 'ALL')
                  DropdownButtonFormField<String>(
                    initialValue: category,
                    decoration: const InputDecoration(labelText: 'Category'),
                    items: [
                      for (final item in ConstructionMaterial.all)
                        DropdownMenuItem(
                            value: item.key, child: Text(item.name))
                    ],
                    onChanged: (value) => setDialogState(() {
                      category = value ?? category;
                      brand = null;
                    }),
                  ),
                if (scope != 'ALL')
                  DropdownButtonFormField<String?>(
                    initialValue: brand,
                    decoration: const InputDecoration(labelText: 'Brand'),
                    items: [
                      const DropdownMenuItem<String?>(
                          value: null, child: Text('All brands')),
                      for (final item in categoryBrands)
                        DropdownMenuItem<String?>(
                            value: item, child: Text(item))
                    ],
                    onChanged: (value) => setDialogState(() => brand = value),
                  ),
                DropdownButtonFormField<String>(
                  initialValue: type,
                  decoration: const InputDecoration(labelText: 'Discount type'),
                  items: const [
                    DropdownMenuItem(value: 'PERCENT', child: Text('Percent')),
                    DropdownMenuItem(value: 'FLAT', child: Text('Flat ₹')),
                  ],
                  onChanged: (value) =>
                      setDialogState(() => type = value ?? 'PERCENT'),
                ),
                TextFormField(
                  controller: valueController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                      labelText: type == 'PERCENT'
                          ? 'Percent value'
                          : 'Flat amount (₹)'),
                  validator: (raw) {
                    final value = double.tryParse(raw?.trim() ?? '');
                    if (value == null ||
                        value <= 0 ||
                        (type == 'PERCENT' && value > 100)) {
                      return type == 'PERCENT'
                          ? 'Enter a value from 0 to 100'
                          : 'Enter an amount greater than 0';
                    }
                    return null;
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Active'),
                  value: active,
                  onChanged: (value) => setDialogState(() => active = value),
                ),
                Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                        'Dates auto-fill for the ${_period.toLowerCase()} tab using IST.',
                        style: Theme.of(context).textTheme.bodySmall)),
              ])),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancel')),
            FilledButton(
                onPressed: () {
                  if (formKey.currentState!.validate()) {
                    Navigator.pop(dialogContext, true);
                  }
                },
                child: const Text('Save')),
          ],
        );
      }),
    );
    if (saved != true) {
      valueController.dispose();
      return;
    }
    final payload = <String, dynamic>{
      'periodType': _period.toUpperCase(),
      'scopeType': scope == 'ALL'
          ? 'ALL'
          : brand == null
              ? 'CATEGORY'
              : 'BRAND',
      if (scope != 'ALL') 'categoryId': category,
      if (brand != null) 'brandId': brand,
      'discountType': type,
      'value': double.parse(valueController.text.trim()),
      'isActive': active,
    };
    valueController.dispose();
    try {
      if (existing == null) {
        await ApiClient.instance
            .post('/admin/construction-orders/discounts', data: payload);
      } else {
        await ApiClient.instance.patch(
            '/admin/construction-orders/discounts/${existing['_id']}',
            data: payload);
      }
      await _load();
    } catch (error) {
      if (mounted) setState(() => _error = adminErrorMessage(error));
    }
  }

  Future<void> _toggle(Map<String, dynamic> row, bool active) async {
    try {
      await ApiClient.instance.patch(
          '/admin/construction-orders/discounts/${row['_id']}',
          data: {'isActive': active});
      await _load();
    } catch (error) {
      if (mounted) setState(() => _error = adminErrorMessage(error));
    }
  }

  Future<void> _saveNewDiscount(AddDiscountPayload payload) async {
    final appliesTo = payload['appliesTo'] as String;
    try {
      await ApiClient.instance.post(
        '/admin/construction-orders/discounts',
        data: {
          'periodType': _period.toUpperCase(),
          'scopeType': appliesTo == 'all'
              ? 'ALL'
              : payload['brand'] == null
                  ? 'CATEGORY'
                  : 'BRAND',
          if (appliesTo != 'all') 'categoryId': appliesTo,
          if (payload['brand'] != null) 'brandId': payload['brand'],
          'discountType': payload['type'] == 'percent' ? 'PERCENT' : 'FLAT',
          'value': payload['value'],
          'isActive': payload['active'],
        },
      );
      await _load();
    } catch (error) {
      throw Exception(adminErrorMessage(error));
    }
  }

  Future<void> _delete(Map<String, dynamic> row) async {
    final sure = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
              title: const Text('Delete discount?'),
              content: const Text(
                  'This action will be recorded in discount history.'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Cancel')),
                FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Delete'))
              ],
            ));
    if (sure != true) return;
    try {
      await ApiClient.instance
          .delete('/admin/construction-orders/discounts/${row['_id']}');
      await _load();
    } catch (error) {
      if (mounted) setState(() => _error = adminErrorMessage(error));
    }
  }

  String _scopeLabel(Map<String, dynamic> row) {
    switch (row['scope']) {
      case 'all':
        return 'All categories';
      case 'category':
        return ConstructionMaterial.byKey(row['category_id']?.toString())
                ?.name ??
            row['category_id']?.toString() ??
            'Category';
      case 'brand':
        return '${ConstructionMaterial.byKey(row['category_id']?.toString())?.name ?? row['category_id']} · ${row['brand_id']}';
      default:
        return 'Unknown scope';
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Stack(
      children: [
        Scaffold(
          appBar: AppBar(
            title: const Text('Discounts'),
            leading: IconButton(
              tooltip: 'Back',
              icon: const Icon(Icons.arrow_back),
              onPressed: () {
                if (Navigator.of(context).canPop()) {
                  Navigator.of(context).pop();
                } else {
                  Navigator.of(context).pushReplacementNamed('/admin');
                }
              },
            ),
            bottom: TabBar(controller: _tabs, tabs: const [
              Tab(text: 'Daily'),
              Tab(text: 'Weekly'),
              Tab(text: 'Monthly')
            ]),
            actions: [
              IconButton(
                  tooltip: 'Refresh',
                  onPressed: _load,
                  icon: const Icon(Icons.refresh))
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
              onPressed: () => setState(() => _showAddDiscount = true),
              icon: const Icon(Icons.add),
              label: const Text('Add discount')),
          bottomNavigationBar: const AdminNavigation(currentIndex: 5),
          body: _loading
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                    children: [
                      if (_error != null)
                        Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Text(_error!,
                                style: TextStyle(color: scheme.error))),
                      if (_visibleDiscounts.isEmpty)
                        const Padding(
                            padding: EdgeInsets.all(24),
                            child: Center(
                                child:
                                    Text('No discounts in this period yet.'))),
                      for (final row in _visibleDiscounts)
                        Card(
                            child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(children: [
                                        Expanded(
                                            child: Text(
                                                '${row['type'] == 'percent' ? '${row['value']}% off' : '₹${row['value']} off'} · ${_scopeLabel(row)}',
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .titleMedium
                                                    ?.copyWith(
                                                        fontWeight:
                                                            FontWeight.w700))),
                                        IconButton(
                                            tooltip: 'Edit',
                                            onPressed: () =>
                                                _editDiscount(existing: row),
                                            icon: const Icon(
                                                Icons.edit_outlined)),
                                        IconButton(
                                            tooltip: 'Delete',
                                            onPressed: () => _delete(row),
                                            icon: Icon(Icons.delete_outline,
                                                color: scheme.error)),
                                      ]),
                                      Text(
                                          'Valid ${row['start_at']?.toString().substring(0, 10) ?? ''} – ${row['end_at']?.toString().substring(0, 10) ?? ''} (IST)'),
                                      SwitchListTile(
                                          contentPadding: EdgeInsets.zero,
                                          title: const Text('Active'),
                                          value: row['active'] == true,
                                          onChanged: (value) =>
                                              _toggle(row, value)),
                                    ]))),
                      const SizedBox(height: 20),
                      Text('Change history',
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 8),
                      if (_history.isEmpty)
                        const Text('No changes recorded yet.'),
                      for (final row in _history.take(30))
                        ListTile(
                          dense: true,
                          leading: const Icon(Icons.history),
                          title: Text(_historyWhat(row)),
                          subtitle: Text(
                              '${row['actor'] ?? row['actor_name'] ?? row['actor_id'] ?? 'Admin'} · ${row['at'] ?? row['createdAt'] ?? ''}'),
                        ),
                    ],
                  ),
                ),
        ),
        AddDiscountDialog(
          open: _showAddDiscount,
          brandsByCategory: _brandsByCategory,
          periodLabel: _period.toLowerCase(),
          categories: [
            for (final category in ConstructionMaterial.all)
              (id: category.key, name: category.name),
          ],
          onSave: _saveNewDiscount,
          onClose: () {
            if (mounted) setState(() => _showAddDiscount = false);
          },
        ),
      ],
    );
  }

  String _historyWhat(Map<String, dynamic> row) {
    final snapshot = row['after'] is Map
        ? row['after']
        : row['before'] is Map
            ? row['before']
            : row['snapshot'];
    final action = switch (row['action']?.toString()) {
      'created' || 'CREATE' => 'Created',
      'edited' || 'UPDATE' => 'Edited',
      'switched_off' => 'Switched off',
      'switched_on' => 'Switched on',
      'deleted' || 'DELETE' => 'Deleted',
      _ => row['action']?.toString() ?? 'Changed',
    };
    if (snapshot is! Map) return '$action discount';
    final discountType = snapshot['type'] ?? snapshot['discount_type'];
    final scope = snapshot['scope'] ?? snapshot['scope_type'] ?? 'discount';
    final type =
        discountType == 'percent' || discountType == 'PERCENT' ? '%' : ' ₹';
    final category = snapshot['category_id'] ?? 'all categories';
    final brand =
        snapshot['brand_id'] == null ? '' : ' · ${snapshot['brand_id']}';
    return '$action ${snapshot['value'] ?? ''}$type $scope · $category$brand';
  }
}
