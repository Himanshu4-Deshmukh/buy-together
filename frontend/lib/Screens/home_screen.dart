import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../core/network/api_client.dart';
import '../ui/design_system.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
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
    _loadMarketplace();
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
        content: AppTextField(
          label: 'City',
          controller: controller,
          icon: AppIcons.mapPin,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel')),
          AppButton(
            label: 'Apply',
            compact: true,
            onPressed: () =>
                Navigator.pop(dialogContext, controller.text.trim()),
          ),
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
      backgroundColor: AppColors.canvasColor,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.royalBlueColor,
          onRefresh: _loadMarketplace,
          child: CustomScrollView(
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            slivers: [
              SliverToBoxAdapter(child: _header()),
              SliverToBoxAdapter(child: _search()),
              SliverToBoxAdapter(child: _hero()),
              const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.sm)),
              const SliverToBoxAdapter(
                child: SectionHeading(
                  title: 'Shop by category',
                  subtitle: 'Pick what you want to buy together',
                ),
              ),
              SliverToBoxAdapter(child: _categoryList()),
              const SliverToBoxAdapter(
                child: SectionHeading(
                  title: 'Group bookings near you',
                  subtitle: 'Live slots with discounts that keep growing',
                ),
              ),
              if (_loading)
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 320,
                    child: AppSkeletonList(count: 3, itemHeight: 92),
                  ),
                )
              else if (_loadError != null)
                SliverToBoxAdapter(
                  child: _stateMessage(_loadError!, onRetry: _loadMarketplace),
                )
              else if (_slots.isEmpty)
                SliverToBoxAdapter(
                  child: _stateMessage(
                      'No open slots in $_city yet. Create one and invite others.'),
                )
              else
                SliverList.builder(
                  itemCount: _slots.length,
                  itemBuilder: (context, index) => _dealCard(_slots[index]),
                ),
              const SliverToBoxAdapter(
                child: SectionHeading(
                  title: 'Recently created slots',
                  subtitle: 'Fresh groups from your community',
                ),
              ),
              SliverToBoxAdapter(child: _recentGroups()),
              SliverToBoxAdapter(child: _requestBanner()),
              const SliverToBoxAdapter(child: SizedBox(height: 104)),
            ],
          ),
        ),
      ),
      bottomNavigationBar: AppBottomNavigationBar(
        currentIndex: _selectedTab,
        onTap: (index) {
          setState(() => _selectedTab = index);
          final current = ModalRoute.of(context)?.settings.name;
          final route = AppNavigation.tabRoutes[index];
          if (index == 0 || current == route) return;
          Navigator.of(context)
              .pushNamed(
                route,
                arguments: index == 1
                    ? {'categoryId': '', 'name': 'All slots'}
                    : null,
              )
              .then((_) {
            if (mounted) setState(() => _selectedTab = 0);
          });
        },
      ),
    );
  }

  String get _greeting {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  Widget _header() => Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.sm,
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _greeting,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  const Text(
                    'BuyTogether',
                    style: TextStyle(
                      color: AppColors.navyColor,
                      fontSize: 23,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.6,
                    ),
                  ),
                ],
              ),
            ),
            InkWell(
              borderRadius: BorderRadius.circular(AppRadius.md),
              onTap: _selectCity,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: AppColors.borderColor),
                ),
                child: Row(
                  children: [
                    const Icon(
                      AppIcons.mapPin,
                      size: 15,
                      color: AppColors.royalBlueColor,
                    ),
                    const SizedBox(width: 6),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 110),
                      child: Text(
                        _city,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.navyColor,
                        ),
                      ),
                    ),
                    const Icon(
                      AppIcons.chevronRight,
                      size: 13,
                      color: AppColors.mutedTextColor,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            AppIconButton(
              icon: AppIcons.notifications,
              tooltip: 'Notifications',
              badge: true,
              onPressed: () =>
                  Navigator.pushNamed(context, '/notifications'),
            ),
          ],
        ),
      );

  Widget _search() => Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.xs,
          AppSpacing.lg,
          AppSpacing.md,
        ),
        child: TextField(
          textInputAction: TextInputAction.search,
          onSubmitted: (value) => Navigator.pushNamed(context, '/slots',
              arguments: {
                'categoryId': '',
                'name': 'Search slots',
                'search': value
              }),
          decoration: InputDecoration(
            hintText: 'Search products, brands or groups',
            prefixIcon: const Icon(AppIcons.search, size: 20),
            suffixIcon: Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.navySoft,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: const Icon(
                  AppIcons.filter,
                  size: 17,
                  color: AppColors.navyColor,
                ),
              ),
            ),
            filled: true,
            fillColor: AppColors.surface,
            contentPadding: const EdgeInsets.symmetric(vertical: 14),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              borderSide: const BorderSide(color: AppColors.borderColor),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              borderSide: const BorderSide(color: AppColors.borderColor),
            ),
          ),
        ),
      );

  Widget _hero() => Container(
        margin: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.md,
        ),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.xl,
          AppSpacing.xl,
          AppSpacing.lg,
          AppSpacing.xl,
        ),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.xl),
          gradient: const LinearGradient(
            colors: [AppColors.navyColor, AppColors.royalBlueColor],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.royalBlueColor.withValues(alpha: 0.22),
              blurRadius: 30,
              offset: const Offset(0, 14),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: const Text(
                      'VERIFIED GROUP BUYING',
                      style: TextStyle(
                        color: Colors.white,
                        letterSpacing: 0.8,
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  const Text(
                    'Big buys.\nBetter prices.',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      height: 1.06,
                      letterSpacing: -0.6,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  const Text(
                    'Join a slot and unlock a better discount with every passing day.',
                    style: TextStyle(color: Color(0xFFDCE6FF), fontSize: 12.5),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  FilledButton.icon(
                    onPressed: () => Navigator.pushNamed(context, '/slots',
                        arguments: {'categoryId': '', 'name': 'All slots'}),
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: AppColors.navyColor,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.lg,
                        vertical: 10,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                    ),
                    icon: const Icon(AppIcons.arrowRight, size: 16),
                    label: const Text(
                      'Explore slots',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Container(
              width: 82,
              height: 82,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.12),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
              ),
              child: const Icon(
                AppIcons.groups,
                size: 42,
                color: Colors.white,
              ),
            ),
          ],
        ),
      );

  Widget _categoryList() {
    final shopCategories = _displayCategories;
    if (shopCategories.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.md,
        ),
        child: Text(
          'Categories will appear here once they are available.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      );
    }
    return SizedBox(
      height: 116,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.md,
        ),
        scrollDirection: Axis.horizontal,
        itemCount: shopCategories.length,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.md),
        itemBuilder: (context, index) {
          final item = shopCategories[index];
          final name = item['name']?.toString() ?? 'Category';
          return SizedBox(
            width: 104,
            child: AppCard(
              padding: const EdgeInsets.all(AppSpacing.md),
              onTap: () => Navigator.pushNamed(context, '/slots',
                  arguments: {'_id': item['_id'], 'name': name}),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: AppColors.royalSoft,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    child: Icon(
                      _categoryIcon(item['slug']?.toString() ?? ''),
                      color: AppColors.royalBlueColor,
                      size: 21,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    name,
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textColor,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _recentGroups() {
    if (_slots.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        child: Text(
          'No recent open slots in this city yet.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      );
    }
    return Column(
      children: _slots.take(4).map((slot) {
        final category = slot['categoryId'] is Map
            ? (slot['categoryId'] as Map)['name']
            : 'Group booking';
        return AppCard(
          margin: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            AppSpacing.sm,
          ),
          padding: const EdgeInsets.all(AppSpacing.md),
          onTap: () => Navigator.pushNamed(context, '/slots/detail',
              arguments: slot['_id']),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.tealSoft,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: const Icon(
                  AppIcons.groups,
                  size: 19,
                  color: AppColors.tealAccent,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      slot['productName']?.toString() ?? 'Group slot',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textColor,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      '$category · ${slot['participantCount'] ?? 1} people · ${slot['city'] ?? _city}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const Icon(
                AppIcons.chevronRight,
                size: 17,
                color: AppColors.mutedTextColor,
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _dealCard(Map<String, dynamic> slot) {
    final joined = (slot['participantCount'] as num?)?.toInt() ?? 0;
    final discount =
        (slot['currentDiscountPercent'] as num?)?.toDouble() ?? 1.0;
    final maxDiscount =
        (slot['finalDiscountPercent'] as num?)?.toDouble() ?? 1.5;
    final deadline = DateTime.tryParse(slot['deadline']?.toString() ?? '');
    final remaining = deadline?.difference(DateTime.now());
    final timeLeft = remaining == null
        ? 'Deadline pending'
        : remaining.isNegative
            ? 'Closing soon'
            : '${remaining.inDays}d ${remaining.inHours % 24}h left';
    return _buildDealCard(
      slotId: slot['_id']?.toString() ?? '',
      title: slot['productName']?.toString() ?? 'Group booking slot',
      subtitle:
          '${slot['brandModel'] ?? 'Any brand'} • ${slot['city'] ?? _city}',
      imageUrl: null,
      discount: discount,
      maxDiscount: maxDiscount,
      participants: joined,
      time: timeLeft,
      badge: 'OPEN SLOT',
    );
  }

  Widget _buildDealCard({
    required String slotId,
    required String title,
    required String subtitle,
    required String? imageUrl,
    required double discount,
    required double maxDiscount,
    required int participants,
    required String time,
    required String badge,
  }) {
    return AppCard(
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      padding: const EdgeInsets.all(AppSpacing.md),
      onTap: () =>
          Navigator.pushNamed(context, '/slots/detail', arguments: slotId),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 88,
                height: 88,
                decoration: BoxDecoration(
                  color: AppColors.canvasColor,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  child: imageUrl == null
                      ? const Icon(
                          AppIcons.package,
                          size: 36,
                          color: AppColors.mutedTextColor,
                        )
                      : Image.network(
                          imageUrl,
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => const Icon(
                            AppIcons.package,
                            size: 36,
                            color: AppColors.mutedTextColor,
                          ),
                        ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    StatusPill(
                      label: badge,
                      color: AppColors.tealAccent,
                      backgroundColor: AppColors.tealSoft,
                      compact: true,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      '${discount.toStringAsFixed(discount.truncateToDouble() == discount ? 0 : 2)}% off',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: AppColors.tealAccent,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          AppProgress(
            value: (discount / (maxDiscount <= 0 ? 10 : maxDiscount))
                .clamp(0, 1)
                .toDouble(),
            color: AppColors.tealAccent,
            backgroundColor: AppColors.canvasColor,
            label: 'Discount towards target',
            trailing: '${maxDiscount.toStringAsFixed(2)}% max',
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              const Icon(
                AppIcons.clock,
                size: 14,
                color: AppColors.mutedTextColor,
              ),
              const SizedBox(width: 5),
              Text(
                time,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(width: AppSpacing.sm),
              const Icon(
                AppIcons.groups,
                size: 14,
                color: AppColors.mutedTextColor,
              ),
              const SizedBox(width: 5),
              Text(
                '$participants joined',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const Spacer(),
              AppButton(
                label: 'View slot',
                compact: true,
                onPressed: () => Navigator.pushNamed(
                  context,
                  '/slots/detail',
                  arguments: slotId,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _createSlot() async {
    final category = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      builder: (sheetContext) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              AppSpacing.md,
            ),
            child: Text(
              'Choose a category',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
          ),
          ..._displayCategories.map((item) => ListTile(
                leading: Icon(
                  _categoryIcon(item['slug']?.toString() ?? ''),
                  color: AppColors.royalBlueColor,
                ),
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
        margin: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          0,
        ),
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: AppColors.navySoft,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: AppColors.royalSoft),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: const Icon(
                AppIcons.plus,
                color: AppColors.royalBlueColor,
                size: 21,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Can’t find your group booking?',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      color: AppColors.navyColor,
                    ),
                  ),
                  SizedBox(height: AppSpacing.xs),
                  Text(
                    'Create a slot and invite others to join.',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: AppColors.mutedTextColor,
                    ),
                  ),
                ],
              ),
            ),
            AppButton(
              label: 'Create',
              compact: true,
              variant: AppButtonVariant.secondary,
              onPressed: _createSlot,
            ),
          ],
        ),
      );

  Widget _stateMessage(String message, {VoidCallback? onRetry}) => Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        child: AppStateView(
          icon: AppIcons.alert,
          title: 'Could not load slots',
          description: message,
          actionLabel: onRetry == null ? null : 'Try again',
          onAction: onRetry,
          error: true,
        ),
      );

  IconData _categoryIcon(String slug) {
    switch (slug) {
      case 'automobile':
        return AppIcons.mapPin;
      case 'electronics-gadgets':
        return AppIcons.sparkles;
      case 'machinery':
        return AppIcons.package;
      case 'construction-material':
        return AppIcons.tag;
      case 'property-buying':
        return AppIcons.shieldCheck;
      case 'flat':
        return AppIcons.home;
      default:
        return AppIcons.tag;
    }
  }
}
