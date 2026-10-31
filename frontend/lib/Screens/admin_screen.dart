import 'package:flutter/material.dart';
import '../app_colors.dart';
import '../core/network/api_client.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});
  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 6, vsync: this);
  Map<String, dynamic> _stats = {};
  bool _loading = true;
  final Map<int, List<Map<String, dynamic>>> _queues = {};
  final Set<int> _queueLoading = {};
  static const _paths = [
    '/admin/sellers?verificationStatus=PENDING',
    '/admin/products?status=PENDING_APPROVAL',
    '/admin/campaigns?status=PENDING_APPROVAL',
    '/admin/orders',
    '/admin/users',
    '/categories/admin'
  ];
  static const _approve = [
    '/sellers/admin',
    '/products/admin',
    '/campaigns/admin'
  ];
  @override
  void initState() {
    super.initState();
    _tabs.addListener(_onTab);
    _loadStats();
    _loadQueue(0);
  }

  @override
  void dispose() {
    _tabs.removeListener(_onTab);
    _tabs.dispose();
    super.dispose();
  }

  void _onTab() {
    if (mounted) setState(() {});
    if (!_queues.containsKey(_tabs.index) &&
        !_queueLoading.contains(_tabs.index)) _loadQueue(_tabs.index);
  }

  Future<void> _loadStats() async {
    try {
      final r = await ApiClient.instance
          .get<Map<String, dynamic>>('/admin/dashboard');
      if (mounted) setState(() => _stats = r.data ?? {});
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadQueue(int index) async {
    if (index < 0 || index > 5) return;
    setState(() => _queueLoading.add(index));
    try {
      final rows = await ApiClient.instance.list(_paths[index]);
      if (mounted)
        setState(() => _queues[index] = rows
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList());
    } catch (_) {
    } finally {
      if (mounted) setState(() => _queueLoading.remove(index));
    }
  }

  Future<void> _review(int tab, Map<String, dynamic> item, bool approve) async {
    final id = item['_id'].toString();
    final endpoint = tab == 0
        ? '${_approve[0]}/$id/${approve ? 'approve' : 'reject'}'
        : tab == 1
            ? '${_approve[1]}/$id/${approve ? 'approve' : 'reject'}'
            : '${_approve[2]}/$id/${approve ? 'approve' : 'reject'}';
    try {
      await ApiClient.instance.patch(endpoint);
      await _loadQueue(tab);
      await _loadStats();
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Review action failed.')));
    }
  }

  Future<void> _setUserStatus(Map<String, dynamic> item) async {
    final id = item['_id'].toString();
    final next = item['status'] == 'SUSPENDED' ? 'ACTIVE' : 'SUSPENDED';
    try {
      await ApiClient.instance
          .patch('/admin/users/$id/status', data: {'status': next});
      await _loadQueue(4);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not update this account.')));
      }
    }
  }

  Future<void> _setCategoryActive(Map<String, dynamic> item) async {
    try {
      await ApiClient.instance.patch('/categories/${item['_id']}',
          data: {'isActive': item['isActive'] != true});
      await _loadQueue(5);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not update this category.')));
      }
    }
  }

  Future<void> _createCategory() async {
    final name = TextEditingController();
    final description = TextEditingController();
    final submit = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Add category'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
              controller: name,
              decoration: const InputDecoration(labelText: 'Name')),
          TextField(
              controller: description,
              decoration: const InputDecoration(labelText: 'Description')),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Create')),
        ],
      ),
    );
    if (submit == true && name.text.trim().isNotEmpty) {
      try {
        await ApiClient.instance.post('/categories', data: {
          'name': name.text.trim(),
          'description': description.text.trim(),
        });
        await _loadQueue(5);
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Could not create the category.')));
        }
      }
    }
    name.dispose();
    description.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      backgroundColor: const Color(0xffF6F7F5),
      appBar: AppBar(
          title: const Text('Admin console'),
          backgroundColor: const Color(0xffF6F7F5),
          actions: [
            if (_tabs.index == 5)
              IconButton(
                  tooltip: 'Add category',
                  onPressed: _createCategory,
                  icon: const Icon(Icons.add))
          ],
          bottom: TabBar(
              controller: _tabs,
              isScrollable: true,
              labelColor: AppColors.primaryGreenColor,
              tabs: const [
                Tab(text: 'Sellers'),
                Tab(text: 'Products'),
                Tab(text: 'Campaigns'),
                Tab(text: 'Orders'),
                Tab(text: 'Customers'),
                Tab(text: 'Categories')
              ])),
      body: Column(children: [
        if (!_loading)
          SizedBox(
              height: 78,
              child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  children: _stats.entries
                      .map((e) => Container(
                          width: 105,
                          margin: const EdgeInsets.only(right: 8),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(13)),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(e.value.toString(),
                                    style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.primaryGreenColor)),
                                Text(
                                    e.key.replaceAllMapped(
                                        RegExp(r'[A-Z]'), (m) => ' ${m[0]}'),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 10))
                              ])))
                      .toList())),
        Expanded(
            child: TabBarView(
                controller: _tabs, children: List.generate(6, _queueView)))
      ]));
  Widget _queueView(int tab) {
    if (_queueLoading.contains(tab))
      return const Center(child: CircularProgressIndicator());
    final items = _queues[tab] ?? [];
    if (items.isEmpty)
      return Center(
          child: Text(tab == 3
              ? 'No orders yet.'
              : tab == 4
                  ? 'No customer accounts.'
                  : tab == 5
                      ? 'No categories yet.'
                      : 'Nothing waiting for review.'));
    return ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: items.length,
        itemBuilder: (_, i) {
          final item = items[i];
          final title = tab == 0
              ? item['businessName']
              : tab == 1
                  ? item['name']
                  : tab == 2
                      ? item['title']
                      : tab == 3
                          ? 'Order ${item['_id']}'
                          : tab == 4
                              ? item['fullName']
                              : item['name'];
          return Card(
              color: Colors.white,
              child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title?.toString() ?? 'Item',
                            style:
                                const TextStyle(fontWeight: FontWeight.bold)),
                        Text(
                            tab == 0
                                ? '${item['city'] ?? ''} · ${item['verificationStatus'] ?? ''}'
                                : tab == 1
                                    ? '₹${item['regularPrice'] ?? ''} · ${item['status'] ?? ''}'
                                    : tab == 2
                                        ? '${item['status'] ?? ''} · ${item['currentEligibleBuyers'] ?? 0} joined'
                                        : tab == 3
                                            ? '₹${item['totalAmount'] ?? ''} · ${item['orderStatus'] ?? ''}'
                                            : '${item['email'] ?? ''} · ${item['status'] ?? ''}',
                            style: const TextStyle(
                                color: Color(0xff68736B), fontSize: 12)),
                        if (tab == 5)
                          Text(
                              '${item['description'] ?? ''} · ${item['isActive'] == true ? 'Active' : 'Inactive'}',
                              style: const TextStyle(
                                  color: Color(0xff68736B), fontSize: 12)),
                        if (tab < 3)
                          Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                TextButton(
                                    onPressed: () => _review(tab, item, false),
                                    child: const Text('Reject')),
                                FilledButton(
                                    onPressed: () => _review(tab, item, true),
                                    style: FilledButton.styleFrom(
                                        backgroundColor:
                                            AppColors.primaryGreenColor),
                                    child: const Text('Approve'))
                              ])
                        else if (tab == 4)
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton.icon(
                              onPressed: () => _setUserStatus(item),
                              icon: Icon(item['status'] == 'SUSPENDED'
                                  ? Icons.check_circle_outline
                                  : Icons.block_outlined),
                              label: Text(item['status'] == 'SUSPENDED'
                                  ? 'Restore account'
                                  : 'Suspend account'),
                            ),
                          )
                        else if (tab == 5)
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton.icon(
                              onPressed: () => _setCategoryActive(item),
                              icon: Icon(item['isActive'] == true
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined),
                              label: Text(item['isActive'] == true
                                  ? 'Deactivate'
                                  : 'Activate'),
                            ),
                          )
                      ])));
        });
  }
}
