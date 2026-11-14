import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../core/network/api_client.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedTab = 0;
  String _city = 'New Delhi';
  List<Map<String, dynamic>> _categories = [];
  List<Map<String, dynamic>> _campaigns = [];
  List<Map<String, dynamic>> _showrooms = [];
  List<Map<String, dynamic>> _requests = [];
  bool _loading = true;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _loadMarketplace();
  }

  Future<void> _loadMarketplace() async {
    try {
      final results = await Future.wait([
        ApiClient.instance.list('/categories'),
        ApiClient.instance.list('/campaigns', query: {'location': _city}),
        ApiClient.instance.list('/products/showrooms', query: {'city': _city}),
        ApiClient.instance
            .list('/group-requests', query: {'location': _city, 'limit': 10}),
      ]);
      if (!mounted) return;
      setState(() {
        _categories = results[0]
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .where((category) {
              final name = category['name']?.toString().trim().toLowerCase();
              final slug = category['slug']?.toString().trim().toLowerCase();
              return !{'car', 'cars', 'flat', 'flats'}.contains(name) &&
                  !{'car', 'cars', 'flat', 'flats'}.contains(slug);
            })
            .toList();
        _campaigns = results[1]
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _showrooms = results[2]
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _requests = results[3]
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
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(child: _header()),
            SliverToBoxAdapter(child: _search()),
            SliverToBoxAdapter(child: _hero()),
            SliverToBoxAdapter(
                child: _sectionHeader('Shop by category', 'See all')),
            SliverToBoxAdapter(child: _categoryList()),
            SliverToBoxAdapter(
                child: _sectionHeader('Group deals near you', 'View all')),
            if (_loading)
              const SliverToBoxAdapter(
                  child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator())))
            else if (_loadError != null)
              SliverToBoxAdapter(
                  child: _stateMessage(_loadError!, onRetry: _loadMarketplace))
            else if (_campaigns.isEmpty)
              SliverToBoxAdapter(
                  child: _stateMessage(
                      'No live group deals yet. Check back soon.'))
            else
              SliverList.builder(
                itemCount: _campaigns.length,
                itemBuilder: (context, index) => _dealCard(_campaigns[index]),
              ),
            SliverToBoxAdapter(child: _sectionHeader('Nearby showrooms', '')),
            SliverToBoxAdapter(child: _showroomList()),
            SliverToBoxAdapter(
                child: _sectionHeader('Recently created groups', '')),
            SliverToBoxAdapter(child: _recentGroups()),
            SliverToBoxAdapter(child: _requestBanner()),
            const SliverToBoxAdapter(child: SizedBox(height: 105)),
          ],
        ),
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
          onSubmitted: (value) => Navigator.pushNamed(context, '/products',
              arguments: {'categoryName': '', 'search': value}),
          decoration: InputDecoration(
            hintText: 'Search products, brands, or deals',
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
                const Text('Join a group deal and save together.',
                    style: TextStyle(color: Color(0xffD5E8DC), fontSize: 12)),
                const SizedBox(height: 13),
                FilledButton(
                    onPressed: () => Navigator.pushNamed(context, '/products'),
                    style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xffD9F36A),
                        foregroundColor: const Color(0xff123C2A),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 9),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                    child: const Text('Explore deals',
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

  Widget _categoryList() => SizedBox(
        height: 91,
        child: ListView.separated(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
          scrollDirection: Axis.horizontal,
          itemCount: _categories.length,
          separatorBuilder: (_, __) => const SizedBox(width: 13),
          itemBuilder: (context, index) {
            final item = _categories[index];
            final name = item['name']?.toString() ?? 'Category';
            return GestureDetector(
                onTap: () =>
                    Navigator.pushNamed(context, '/products', arguments: name),
                child: SizedBox(
                    width: 65,
                    child: Column(children: [
                      Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(17)),
                          child: Icon(
                              _categoryIcon(item['slug']?.toString() ?? ''),
                              color: AppColors.primaryGreenColor, size: 27)),
                      const SizedBox(height: 4),
                      Text(name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 11, fontWeight: FontWeight.w600))
                    ])));
          },
        ),
      );

  Widget _showroomList() {
    if (_showrooms.isEmpty) {
      return const Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 18),
          child: Text('No verified showrooms in this city yet.',
              style: TextStyle(color: Color(0xff68736B))));
    }
    return SizedBox(
      height: 124,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
        scrollDirection: Axis.horizontal,
        itemCount: _showrooms.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final seller = _showrooms[index];
          return Container(
            width: 240,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
                color: Colors.white, borderRadius: BorderRadius.circular(16)),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(seller['businessName']?.toString() ?? 'Showroom',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 5),
                  Text(
                      '${seller['businessType'] ?? 'Verified seller'} · ${seller['city'] ?? _city}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Color(0xff68736B))),
                  const SizedBox(height: 7),
                  Text('${seller['activeProductCount'] ?? 0} active products',
                      style: const TextStyle(
                          color: AppColors.primaryGreenColor,
                          fontWeight: FontWeight.w600)),
                ]),
          );
        },
      ),
    );
  }

  Widget _recentGroups() {
    if (_requests.isEmpty) {
      return const Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 18),
          child: Text('No open group requests in this city yet.',
              style: TextStyle(color: Color(0xff68736B))));
    }
    return Column(
      children: _requests.take(4).map((request) {
        final category = request['categoryId'] is Map
            ? (request['categoryId'] as Map)['name']
            : null;
        return Card(
          margin: const EdgeInsets.fromLTRB(18, 0, 18, 8),
          color: Colors.white,
          child: ListTile(
            leading: const Icon(Icons.groups_outlined,
                color: AppColors.primaryGreenColor),
            title: Text(request['productName']?.toString() ?? 'Group request'),
            subtitle: Text(
                '${category ?? 'Group buy'} · ${request['participantCount'] ?? 1} people · ${request['location'] ?? _city}'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.pushNamed(context, '/groups'),
          ),
        );
      }).toList(),
    );
  }

  Widget _dealCard(Map<String, dynamic> campaign) {
    final product = campaign['productId'] is Map
        ? Map<String, dynamic>.from(campaign['productId'] as Map)
        : <String, dynamic>{};
    final seller = campaign['sellerId'] is Map
        ? Map<String, dynamic>.from(campaign['sellerId'] as Map)
        : <String, dynamic>{};
    final joined = (campaign['currentEligibleBuyers'] as num?)?.toInt() ?? 0;
    final goal = (campaign['minimumBuyers'] as num?)?.toInt() ?? 1;
    final regularPrice = (product['regularPrice'] as num?)?.toDouble();
    final currentPrice = (campaign['currentUnitPrice'] as num?)?.toDouble();
    final savings = regularPrice != null && currentPrice != null
        ? (regularPrice - currentPrice).round()
        : null;
    final deadline = DateTime.tryParse(campaign['deadline']?.toString() ?? '');
    final Duration? remaining =
        deadline == null ? null : deadline.difference(DateTime.now());
    final timeLeft = deadline == null
        ? 'Limited time'
        : remaining!.isNegative
            ? 'Closing soon'
            : '${remaining.inDays}d ${remaining.inHours % 24}h left';
    final images =
        product['images'] is List ? product['images'] as List : const [];
    final imageUrl = images.isEmpty ? null : images.first.toString();
    return _buildDealCard(
      campaignId: campaign['_id']?.toString() ?? '',
      title: campaign['title']?.toString() ??
          product['name']?.toString() ??
          'Group deal',
      subtitle:
          '${product['name'] ?? ''} • ${seller['city'] ?? campaign['location'] ?? ''}',
      imageUrl: imageUrl,
      original:
          regularPrice == null ? null : '₹${regularPrice.toStringAsFixed(0)}',
      group: currentPrice == null
          ? 'See tiers'
          : '₹${currentPrice.toStringAsFixed(0)}',
      joined: joined,
      goal: goal,
      time: timeLeft,
      badge: savings == null || savings <= 0 ? 'GROUP PRICE' : 'SAVE ₹$savings',
    );
  }

  Widget _buildDealCard(
      {required String campaignId,
      required String title,
      required String subtitle,
      required String? imageUrl,
      required String? original,
      required String group,
      required int joined,
      required int goal,
      required String time,
      required String badge}) {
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
                Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                        color: const Color(0xffE9F5EC),
                        borderRadius: BorderRadius.circular(5)),
                    child: Text(badge,
                        style: const TextStyle(
                            fontSize: 9,
                            color: AppColors.primaryGreenColor,
                            fontWeight: FontWeight.w800))),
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
                  Text(group,
                      style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primaryGreenColor)),
                  if (original != null) ...[
                    const SizedBox(width: 6),
                    Text(original,
                        style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xff8B938D),
                            decoration: TextDecoration.lineThrough))
                  ]
                ]),
              ])),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
              child: ClipRRect(
                  borderRadius: BorderRadius.circular(5),
                  child: LinearProgressIndicator(
                      value: (joined / goal).clamp(0, 1).toDouble(),
                      minHeight: 7,
                      color: AppColors.primaryGreenColor,
                      backgroundColor: const Color(0xffE9EEE9)))),
          const SizedBox(width: 9),
          Text('$joined/$goal joined',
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
                  onPressed: () => Navigator.pushNamed(
                      context, '/campaigns/detail', arguments: campaignId),
                  style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primaryGreenColor,
                      padding: const EdgeInsets.symmetric(horizontal: 15),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10))),
                  child: const Text('Join deal',
                      style: TextStyle(
                          fontSize: 11, fontWeight: FontWeight.bold))))
        ]),
      ]),
    );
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
                Text('Can’t find your deal?',
                    style:
                        TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                Text('Start a group request and invite others.',
                    style: TextStyle(fontSize: 11, color: Color(0xff667068)))
              ])),
          TextButton(
              onPressed: () =>
                  Navigator.pushNamed(context, '/group-requests/create'),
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
            1 => '/products',
            2 => '/groups',
            3 => '/orders',
            4 => '/profile',
            _ => null
          };
          if (route != null) {
            Navigator.pushNamed(context, route,
                    arguments: index == 1 ? '' : null)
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
              icon: Icon(Icons.groups_outlined), label: 'Groups'),
          BottomNavigationBarItem(
              icon: Icon(Icons.receipt_long_outlined), label: 'Orders'),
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
