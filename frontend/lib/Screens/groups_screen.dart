import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../core/network/api_client.dart';

class GroupsScreen extends StatefulWidget {
  const GroupsScreen({super.key});
  @override
  State<GroupsScreen> createState() => _GroupsScreenState();
}

class _GroupsScreenState extends State<GroupsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 3, vsync: this);
  List<Map<String, dynamic>> _campaigns = [];
  List<Map<String, dynamic>> _requests = [];
  List<Map<String, dynamic>> _mine = [];
  bool _loading = true;
  bool _loadingMine = false;
  bool _mineLoaded = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    _tabs.addListener(_tabChanged);
    _load();
  }

  void _tabChanged() {
    if (_tabs.index == 2 && !_mineLoaded && !_loadingMine) _loadMine();
  }

  @override
  void dispose() {
    _tabs.removeListener(_tabChanged);
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final result = await Future.wait([
        ApiClient.instance.list('/campaigns'),
        ApiClient.instance.list('/group-requests')
      ]);
      if (!mounted) return;
      setState(() {
        _campaigns = result[0]
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _requests = result[1]
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _loading = false;
        _error = null;
      });
    } catch (_) {
      if (mounted)
        setState(() {
          _loading = false;
          _error = 'Could not load groups. Check your connection.';
        });
    }
  }

  Future<void> _joinRequest(String id) async {
    try {
      await ApiClient.instance.post('/group-requests/$id/join');
      await _load();
    } on DioException catch (e) {
      if (mounted) {
        final body = e.response?.data;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(body is Map
                ? body['message']?.toString() ?? 'Please log in to join.'
                : 'Please log in to join.')));
      }
    }
  }

  Future<void> _showOffers(String requestId) async {
    try {
      final offers =
          await ApiClient.instance.list('/group-requests/$requestId/offers');
      if (!mounted) return;
      await showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          showDragHandle: true,
          builder: (sheetContext) => SafeArea(
              child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: offers.isEmpty
                      ? const SizedBox(
                          height: 140,
                          child: Center(
                              child: Text('No active seller offers yet.')))
                      : ListView(shrinkWrap: true, children: [
                          const Text('Seller offers',
                              style: TextStyle(
                                  fontSize: 19, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 12),
                          ...offers.whereType<Map>().map((raw) {
                            final offer = Map<String, dynamic>.from(raw);
                            final seller = offer['sellerId'] is Map
                                ? offer['sellerId']['businessName']
                                : 'Seller';
                            return Card(
                                child: ListTile(
                                    title: Text(seller.toString()),
                                    subtitle: Text(
                                        '₹${offer['unitPrice']} · ${offer['minimumQuantity']}-${offer['maximumQuantity']} units · ${offer['description']}'),
                                    trailing: TextButton(
                                        onPressed: () async {
                                          try {
                                            await ApiClient.instance.post(
                                                '/group-requests/$requestId/offers/${offer['_id']}/accept');
                                            if (sheetContext.mounted)
                                              Navigator.pop(sheetContext);
                                            await _load();
                                          } catch (_) {
                                            if (mounted)
                                              ScaffoldMessenger.of(context)
                                                  .showSnackBar(const SnackBar(
                                                      content: Text(
                                                          'Could not accept this offer.')));
                                          }
                                        },
                                        child: const Text('Accept'))));
                          })
                        ]))));
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Sign in as the group requester to view offers.')));
    }
  }

  Future<void> _loadMine() async {
    setState(() => _loadingMine = true);
    try {
      final response = await ApiClient.instance
          .get<Map<String, dynamic>>('/users/me/groups');
      final data = response.data ?? {};
      if (mounted)
        setState(() {
          _mine = [
            ...(data['campaigns'] as List? ?? const []),
            ...(data['requests'] as List? ?? const [])
          ].whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
          _mineLoaded = true;
        });
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Log in to view your groups.')));
    } finally {
      if (mounted) setState(() => _loadingMine = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xffF6F7F5),
        appBar: AppBar(
            title: const Text('Groups'),
            backgroundColor: const Color(0xffF6F7F5),
            actions: [
              IconButton(
                  onPressed: () =>
                      Navigator.pushNamed(context, '/group-requests/create')
                          .then((_) => _load()),
                  icon: const Icon(Icons.add_circle_outline))
            ],
            bottom: TabBar(
                controller: _tabs,
                labelColor: AppColors.primaryGreenColor,
                tabs: const [
                  Tab(text: 'Campaigns'),
                  Tab(text: 'Requests'),
                  Tab(text: 'My groups')
                ])),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(_error!),
                    TextButton(onPressed: _load, child: const Text('Try again'))
                  ]))
                : TabBarView(
                    controller: _tabs,
                    children: [_campaignList(), _requestList(), _myGroups()]),
      );
  Widget _campaignList() => _campaigns.isEmpty
      ? _empty('No active campaigns yet.')
      : ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: _campaigns.length,
          itemBuilder: (_, i) {
            final c = _campaigns[i];
            final product =
                c['productId'] is Map ? c['productId']['name'] : 'Product';
            final joined = (c['currentEligibleBuyers'] as num?)?.toInt() ?? 0;
            final min = (c['minimumBuyers'] as num?)?.toInt() ?? 1;
            return _tile(
                title: c['title']?.toString() ?? product.toString(),
                subtitle: '$product · $joined / $min buyers · ${c['status']}',
                action: 'View',
                onTap: () => Navigator.pushNamed(context, '/campaigns/detail',
                    arguments: c['_id']));
          });
  Widget _requestList() => _requests.isEmpty
      ? _empty('No open group requests yet.')
      : ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: _requests.length,
          itemBuilder: (_, i) {
            final r = _requests[i];
            final name = r['productName']?.toString() ?? 'Product';
            final participants = (r['participantCount'] as num?)?.toInt() ?? 1;
            return _tile(
                title: name,
                subtitle:
                    '${r['brand'] ?? 'Any brand'} · $participants interested · Target ₹${r['targetPrice'] ?? '—'}',
                action: 'Join',
                onTap: () => _joinRequest(r['_id'].toString()),
                secondaryAction: 'Offers',
                onSecondaryTap: () => _showOffers(r['_id'].toString()));
          });
  Widget _myGroups() {
    if (_loadingMine) return const Center(child: CircularProgressIndicator());
    if (!_mineLoaded)
      return Center(
          child: TextButton(
              onPressed: _loadMine, child: const Text('Load my groups')));
    if (_mine.isEmpty) return _empty('You have not joined a group yet.');
    return ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _mine.length,
        itemBuilder: (_, i) {
          final row = _mine[i];
          final campaign = row['campaignId'] is Map
              ? Map<String, dynamic>.from(row['campaignId'] as Map)
              : null;
          if (campaign != null) {
            final product = campaign['productId'] is Map
                ? campaign['productId']['name']
                : 'Campaign';
            return _tile(
                title: campaign['title']?.toString() ?? product.toString(),
                subtitle: '${campaign['status']} · ${row['membershipStatus']}',
                action: 'View',
                onTap: () => Navigator.pushNamed(context, '/campaigns/detail',
                    arguments: campaign['_id']));
          }
          return _tile(
              title: row['productName']?.toString() ?? 'Group request',
              subtitle: 'Your request · ${row['status'] ?? 'OPEN'}',
              action: 'View',
              onTap: () {});
        });
  }

  Widget _tile(
          {required String title,
          required String subtitle,
          required String action,
          required VoidCallback onTap,
          String? secondaryAction,
          VoidCallback? onSecondaryTap}) =>
      Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
              color: Colors.white, borderRadius: BorderRadius.circular(16)),
          child: Row(children: [
            const Icon(Icons.groups_outlined,
                color: AppColors.primaryGreenColor, size: 28),
            const SizedBox(width: 12),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(title,
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text(subtitle,
                      style: const TextStyle(
                          fontSize: 12, color: Color(0xff68736B)))
                ])),
            if (secondaryAction != null)
              TextButton(
                  onPressed: onSecondaryTap, child: Text(secondaryAction)),
            TextButton(onPressed: onTap, child: Text(action))
          ]));
  Widget _empty(String text) => Center(
      child: Text(text, style: const TextStyle(color: Color(0xff68736B))));
}
