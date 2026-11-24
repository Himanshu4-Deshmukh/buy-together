import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../core/network/api_client.dart';
import '../core/utils/deadline_format.dart';
import '../core/my_slots_refresh.dart';
import '../Services/Providers/auth.provider.dart';
import '../Widgets/my_slots_section.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  int _selectedTab = 0;
  String _city = 'New Delhi';
  List<Map<String, dynamic>> _categories = [];
  List<Map<String, dynamic>> _slots = [];
  bool _loading = true;
  String? _loadError;

  List<Map<String, dynamic>> get _displayCategories =>
      _categories.where((category) {
        final slug = category['slug']?.toString().trim().toLowerCase();
        final name = category['name']?.toString().trim().toLowerCase();
        return slug != 'cars' &&
            name != 'cars' &&
            slug != 'flat' &&
            name != 'flat';
      }).toList();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadMarketplace();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadMarketplace();
      notifyMySlotsChanged();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _refreshHome() async {
    await _loadMarketplace();
    notifyMySlotsChanged();
  }

  Future<void> _loadMarketplace() async {
    try {
      final results = await Future.wait([
        ApiClient.instance.list('/categories'),
        ApiClient.instance.list('/slots', query: {'city': _city}),
      ]);
      if (!mounted) return;
      setState(() {
        _categories = results[0]
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _slots = results[1]
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _loading = false;
        _loadError = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError =
            'Could not load marketplace data. Check your connection and try again.';
      });
    }
  }

  Future<void> _selectCity() async {
    final controller = TextEditingController(text: _city);
    final city = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Choose your city'),
        content: TextField(
            controller: controller,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'City')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, controller.text.trim()),
              child: const Text('Apply')),
        ],
      ),
    );
    controller.dispose();
    if (city != null && city.isNotEmpty && city != _city) {
      setState(() => _city = city);
      await _loadMarketplace();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xffF6F7F5),
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
            onRefresh: _refreshHome,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(child: _header()),
                SliverToBoxAdapter(child: _search()),
                SliverToBoxAdapter(child: _hero()),
                SliverToBoxAdapter(
                    child: MySlotsSection(
                        isLoggedIn:
                            AuthProvider.of(context).authToken?.isNotEmpty ==
                                true)),
                SliverToBoxAdapter(
                    child: _sectionHeader('Shop by category', 'See all')),
                SliverToBoxAdapter(child: _categoryList()),
                SliverToBoxAdapter(
                    child:
                        _sectionHeader('Group bookings near you', 'View all')),
                if (_loading)
                  const SliverToBoxAdapter(
                      child: Padding(
                          padding: EdgeInsets.all(24),
                          child: Center(child: CircularProgressIndicator())))
                else if (_loadError != null)
                  SliverToBoxAdapter(
                      child:
                          _stateMessage(_loadError!, onRetry: _loadMarketplace))
                else if (_slots.isEmpty)
                  SliverToBoxAdapter(
                      child: _stateMessage(
                          'No open slots in $_city yet. Create one and invite others.'))
                else
                  SliverList.builder(
                    itemCount: _slots.length,
                    itemBuilder: (context, index) => _dealCard(_slots[index]),
                  ),
                SliverToBoxAdapter(
                    child: _sectionHeader('Recently created slots', '')),
                SliverToBoxAdapter(child: _recentGroups()),
                SliverToBoxAdapter(child: _requestBanner()),
                const SliverToBoxAdapter(child: SizedBox(height: 105)),
              ],
            )),
      ),
      bottomNavigationBar: _bottomNav(),
    );
  }

  Widget _header() => Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 16, 10),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                  color: AppColors.primaryGreenColor,
                  borderRadius: BorderRadius.circular(14)),
              child: const Icon(Icons.handshake_outlined, color: Colors.white),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: InkWell(
                onTap: _selectCity,
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('BuyTogether',
                          style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              height: 1.1)),
                      Row(children: [
                        Icon(Icons.location_on,
                            size: 14, color: AppColors.primaryGreenColor),
                        SizedBox(width: 3),
                        Text('Delivering to  $_city',
                            style: TextStyle(
                                fontSize: 12, color: Color(0xff667068)))
                      ])
                    ]),
              ),
            ),
            IconButton(
                onPressed: () => Navigator.pushNamed(context, '/notifications'),
                icon: const Icon(Icons.notifications_none_rounded, size: 25)),
          ],
        ),
      );

  Widget _search() => Padding(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 14),
        child: TextField(
          textInputAction: TextInputAction.search,
          onSubmitted: (value) => Navigator.pushNamed(context, '/slots',
              arguments: {
                'categoryId': '',
                'name': 'Search slots',
                'search': value
              }),
          decoration: InputDecoration(
            hintText: 'Search open slots by product or brand',
            hintStyle: const TextStyle(fontSize: 14, color: Color(0xff8B938D)),
            prefixIcon: const Icon(Icons.search_rounded,
                color: AppColors.primaryGreenColor),
            suffixIcon:
                const Icon(Icons.tune_rounded, color: Color(0xff68736B)),
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(vertical: 14),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(15),
                borderSide: BorderSide.none),
          ),
        ),
      );

  Widget _hero() => Container(
        margin: const EdgeInsets.fromLTRB(18, 0, 18, 20),
        padding: const EdgeInsets.fromLTRB(20, 18, 16, 17),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const LinearGradient(
              colors: [Color(0xff0A4F36), Color(0xff16734B)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight),
        ),
        child: Row(children: [
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                    decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .14),
                        borderRadius: BorderRadius.circular(20)),
                    child: const Text('THE MORE, THE MERRIER',
                        style: TextStyle(
                            color: Colors.white,
                            letterSpacing: .8,
                            fontSize: 9,
                            fontWeight: FontWeight.bold))),
                const SizedBox(height: 10),
                const Text('Big buys.\nBetter prices.',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 25,
                        fontWeight: FontWeight.w800,
                        height: 1.04)),
                const SizedBox(height: 7),
                const Text('Join a slot and unlock a better discount.',
                    style: TextStyle(color: Color(0xffD5E8DC), fontSize: 12)),
                const SizedBox(height: 13),
                FilledButton(
                    onPressed: () => Navigator.pushNamed(context, '/slots',
                        arguments: {'categoryId': '', 'name': 'All slots'}),
                    style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xffD9F36A),
                        foregroundColor: const Color(0xff123C2A),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 9),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                    child: const Text('Explore slots',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.bold)))
              ])),
          const SizedBox(width: 8),
          Container(
              width: 82,
              height: 82,
              decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .12),
                  shape: BoxShape.circle),
              child: const Icon(Icons.groups_2_outlined,
                  size: 52, color: Color(0xffD9F36A))),
        ]),
      );

  Widget _sectionHeader(String title, String action) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 2, 18, 12),
        child:
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(title,
              style:
                  const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          Text(action,
              style: const TextStyle(
                  color: AppColors.primaryGreenColor,
                  fontSize: 12,
                  fontWeight: FontWeight.bold))
        ]),
      );

  Widget _categoryList() {
    final shopCategories = _displayCategories;
    return SizedBox(
      height: 104,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
        scrollDirection: Axis.horizontal,
        itemCount: shopCategories.length,
        separatorBuilder: (_, __) => const SizedBox(width: 13),
        itemBuilder: (context, index) {
          final item = shopCategories[index];
          final name = item['name']?.toString() ?? 'Category';
          return GestureDetector(
              onTap: () => Navigator.pushNamed(context, '/slots',
                  arguments: {'_id': item['_id'], 'name': name}),
              child: SizedBox(
                  width: 116,
                  child: Column(children: [
                    Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(17)),
                        child: Icon(
                            _categoryIcon(item['slug']?.toString() ?? ''),
                            color: AppColors.primaryGreenColor,
                            size: 27)),
                    const SizedBox(height: 4),
                    Text(name,
                        maxLines: 2,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            fontSize: 11, fontWeight: FontWeight.w600))
                  ])));
        },
      ),
    );
  }

  Widget _recentGroups() {
    if (_slots.isEmpty) {
      return const Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 18),
          child: Text('No recent open slots in this city yet.',
              style: TextStyle(color: Color(0xff68736B))));
    }
    return Column(
      children: _slots.take(4).map((slot) {
        final category = slot['categoryId'] is Map
            ? (slot['categoryId'] as Map)['name']
            : 'Group booking';
        return Card(
          margin: const EdgeInsets.fromLTRB(18, 0, 18, 8),
          color: Colors.white,
          child: ListTile(
            leading: const Icon(Icons.event_available_outlined,
                color: AppColors.primaryGreenColor),
            title: Text(slot['productName']?.toString() ?? 'Group slot'),
            subtitle: Text(
                '$category · ${slot['participantCount'] ?? 1} people · ${slot['city'] ?? _city} · ${((slot['currentDiscountPercent'] as num?)?.toDouble() ?? 1.0).toStringAsFixed(2)}% today'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.pushNamed(context, '/slots/detail',
                arguments: slot['_id']),
          ),
        );
      }).toList(),
    );
  }

  Widget _dealCard(Map<String, dynamic> slot) {
    final joined = (slot['participantCount'] as num?)?.toInt() ?? 0;
    final discount =
        (slot['currentDiscountPercent'] as num?)?.toDouble() ?? 1.0;
    final deadline = DateTime.tryParse(slot['deadline']?.toString() ?? '');
    final lastDate = formatBuyingPeriodEndDate(
      lastJoinDate: slot['lastJoinDate']?.toString(),
      endTimestamp: slot['deadline']?.toString(),
    );
    final name = slot['productName']?.toString() ?? 'Group booking slot';
    final brand = slot['brandModel']?.toString().trim() ?? '';
    final productName =
        brand.isNotEmpty && !name.toLowerCase().contains(brand.toLowerCase())
            ? '$name $brand'
            : name;
    final createdAt = DateTime.tryParse(slot['createdAt']?.toString() ?? '');
    final timeProgress = createdAt == null || deadline == null
        ? 0.0
        : (DateTime.now().difference(createdAt).inMilliseconds /
                deadline.difference(createdAt).inMilliseconds)
            .clamp(0.0, 1.0)
            .toDouble();
    return _buildDealCard(
      slotId: slot['_id']?.toString() ?? '',
      title: productName,
      subtitle:
          '${slot['brandModel'] ?? 'Any brand'} • ${slot['city'] ?? _city}',
      imageUrl: null,
      discount: discount,
      timeProgress: timeProgress,
      participants: joined,
      time: 'Ends $lastDate',
      badge: 'OPEN SLOT',
      isMember: slot['isMember'] == true,
    );
  }

  Widget _buildDealCard(
      {required String slotId,
      required String title,
      required String subtitle,
      required String? imageUrl,
      required double discount,
      required double timeProgress,
      required int participants,
      required String time,
      required String badge,
      bool isMember = false}) {
    return Container(
      margin: const EdgeInsets.fromLTRB(18, 0, 18, 13),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(19),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: .035),
                blurRadius: 12,
                offset: const Offset(0, 4))
          ]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
              width: 92,
              height: 92,
              decoration: BoxDecoration(
                  color: const Color(0xffF5F6F3),
                  borderRadius: BorderRadius.circular(14)),
              child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: imageUrl == null
                      ? const Icon(Icons.inventory_2_outlined,
                          size: 40, color: Color(0xff87958A))
                      : Image.network(imageUrl,
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => const Icon(
                              Icons.inventory_2_outlined,
                              size: 40,
                              color: Color(0xff87958A))))),
          const SizedBox(width: 12),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                          color: const Color(0xffE9F5EC),
                          borderRadius: BorderRadius.circular(5)),
                      child: Text(badge,
                          style: const TextStyle(
                              fontSize: 9,
                              color: AppColors.primaryGreenColor,
                              fontWeight: FontWeight.w800))),
                  if (isMember) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                          color: const Color(0xffE7F2E8),
                          borderRadius: BorderRadius.circular(5)),
                      child: const Text('Joined',
                          style: TextStyle(
                              fontSize: 9,
                              color: AppColors.primaryGreenColor,
                              fontWeight: FontWeight.w800)),
                    ),
                  ],
                ]),
                const SizedBox(height: 5),
                Text(title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 14)),
                Text(subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 11, color: Color(0xff7D867F))),
                const SizedBox(height: 7),
                Row(children: [
                  Text('${discount.toStringAsFixed(2)}% today',
                      style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primaryGreenColor)),
                ]),
              ])),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
              child: ClipRRect(
                  borderRadius: BorderRadius.circular(5),
                  child: LinearProgressIndicator(
                      value: timeProgress,
                      minHeight: 7,
                      color: AppColors.primaryGreenColor,
                      backgroundColor: const Color(0xffE9EEE9)))),
          const SizedBox(width: 9),
          Text('$participants participants',
              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold))
        ]),
        const SizedBox(height: 10),
        Row(children: [
          const Icon(Icons.schedule_rounded,
              size: 14, color: Color(0xff7D867F)),
          const SizedBox(width: 4),
          Text(time,
              style: const TextStyle(fontSize: 11, color: Color(0xff68736B))),
          const Spacer(),
          SizedBox(
              height: 34,
              child: FilledButton(
                  onPressed: () => Navigator.pushNamed(context, '/slots/detail',
                      arguments: slotId),
                  style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primaryGreenColor,
                      padding: const EdgeInsets.symmetric(horizontal: 15),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10))),
                  child: const Text('View slot',
                      style: TextStyle(
                          fontSize: 11, fontWeight: FontWeight.bold))))
        ]),
      ]),
    );
  }

  Future<void> _createSlot() async {
    final category = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          const Padding(
              padding: EdgeInsets.fromLTRB(20, 8, 20, 14),
              child: Text('Choose a category',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
          ..._displayCategories.map((item) => ListTile(
                leading: Icon(_categoryIcon(item['slug']?.toString() ?? ''),
                    color: AppColors.primaryGreenColor),
                title: Text(item['name']?.toString() ?? 'Category'),
                onTap: () => Navigator.pop(sheetContext, item),
              )),
        ]),
      ),
    );
    if (category == null || !mounted) return;
    await Navigator.pushNamed(context, '/slots/create', arguments: {
      'categoryId': category['_id']?.toString(),
      'categoryName': category['name']?.toString(),
    });
  }

  Widget _requestBanner() => Container(
        margin: const EdgeInsets.fromLTRB(18, 4, 18, 0),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: const Color(0xffEAF3EC),
            borderRadius: BorderRadius.circular(17)),
        child: Row(children: [
          const Icon(Icons.add_circle_outline_rounded,
              color: AppColors.primaryGreenColor, size: 28),
          const SizedBox(width: 11),
          const Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text('Can’t find your group booking?',
                    style:
                        TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                Text('Create a slot and invite others to join.',
                    style: TextStyle(fontSize: 11, color: Color(0xff667068)))
              ])),
          TextButton(
              onPressed: _createSlot,
              child: const Text('Create',
                  style: TextStyle(
                      color: AppColors.primaryGreenColor,
                      fontWeight: FontWeight.bold)))
        ]),
      );

  Widget _bottomNav() => BottomNavigationBar(
        currentIndex: _selectedTab,
        onTap: (index) {
          setState(() => _selectedTab = index);
          final route = switch (index) {
            1 => '/slots',
            2 => '/bookings',
            3 => '/notifications',
            4 => '/profile',
            _ => null
          };
          if (route != null) {
            Navigator.pushNamed(context, route,
                    arguments: index == 1
                        ? {'categoryId': '', 'name': 'All slots'}
                        : null)
                .then((_) {
              if (mounted) setState(() => _selectedTab = 0);
            });
          }
        },
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.white,
        selectedItemColor: AppColors.primaryGreenColor,
        unselectedItemColor: const Color(0xff87918A),
        selectedFontSize: 10,
        unselectedFontSize: 10,
        items: const [
          BottomNavigationBarItem(
              icon: Icon(Icons.home_outlined),
              activeIcon: Icon(Icons.home_rounded),
              label: 'Home'),
          BottomNavigationBarItem(
              icon: Icon(Icons.search_rounded), label: 'Explore'),
          BottomNavigationBarItem(
              icon: Icon(Icons.event_available_outlined), label: 'Bookings'),
          BottomNavigationBarItem(
              icon: Icon(Icons.notifications_none_rounded), label: 'Updates'),
          BottomNavigationBarItem(
              icon: Icon(Icons.person_outline_rounded), label: 'Profile'),
        ],
      );

  Widget _stateMessage(String message, {VoidCallback? onRetry}) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
              color: Colors.white, borderRadius: BorderRadius.circular(16)),
          child: Column(children: [
            Text(message,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xff68736B))),
            if (onRetry != null)
              TextButton(onPressed: onRetry, child: const Text('Try again'))
          ]),
        ),
      );

  IconData _categoryIcon(String slug) {
    switch (slug) {
      case 'automobile':
        return Icons.directions_car_outlined;
      case 'electronics-gadgets':
        return Icons.devices_outlined;
      case 'machinery':
        return Icons.precision_manufacturing_outlined;
      case 'construction-material':
        return Icons.construction_outlined;
      case 'property-buying':
        return Icons.real_estate_agent_outlined;
      case 'flat':
        return Icons.apartment_outlined;
      default:
        return Icons.category_outlined;
    }
  }
}
