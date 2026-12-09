import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/network/api_client.dart';
import '../core/network/workflow_realtime_client.dart';
import '../core/utils/deadline_format.dart';
import '../core/my_slots_refresh.dart';
import '../Services/Providers/auth.provider.dart';
import '../Widgets/my_slots_section.dart';
import '../Widgets/properties_section.dart';
import '../models/property_ad.dart';
import '../ui/design_system.dart';

List<Map<String, dynamic>>? _cachedCategories;
const _supportedCategorySlugs = [
  'automobile',
  'property-buying',
  'electronics-gadgets',
  'construction-material',
];

int _searchMatchRank(String value, String query) {
  final text = value.trim().toLowerCase();
  if (text == query) return 0;
  if (text.startsWith(query)) return 1;
  if (text.split(RegExp(r'\s+')).any((word) => word.startsWith(query))) {
    return 2;
  }
  return text.contains(query) ? 3 : 4;
}

String _slotText(
  Map<String, dynamic> slot,
  String key, [
  String fallback = '',
]) {
  final value = slot[key]?.toString().trim();
  return value == null || value.isEmpty ? fallback : value;
}

List<AppSearchSuggestion> _suggestionsForSlots(
  List<Map<String, dynamic>> slots,
  String query,
  AppSearchSuggestionKind kind,
) {
  final seen = <String>{};
  final suggestions = <AppSearchSuggestion>[];

  for (final slot in slots) {
    final product = _slotText(slot, 'productName');
    final brand = _slotText(slot, 'brandModel');
    final label = kind == AppSearchSuggestionKind.brand ? brand : product;
    if (label.isEmpty) continue;

    final key = label.toLowerCase();
    if (!key.contains(query) || !seen.add(key)) continue;

    final productLabel = product.isEmpty ? 'Group slot' : product;
    final brandLabel = brand.isEmpty ? 'Any brand' : brand;
    final cityLabel = _slotText(slot, 'city', 'Open city');
    final subtitle = kind == AppSearchSuggestionKind.group
        ? 'Group booking · $brandLabel · $cityLabel'
        : kind == AppSearchSuggestionKind.brand
            ? '$productLabel · $cityLabel'
            : '$brandLabel · $cityLabel';

    suggestions.add(
      AppSearchSuggestion(
        kind: kind,
        label: label,
        subtitle: subtitle,
        value: _slotText(slot, '_id'),
      ),
    );
  }

  suggestions.sort((a, b) {
    final rank = _searchMatchRank(
      a.label,
      query,
    ).compareTo(_searchMatchRank(b.label, query));
    if (rank != 0) return rank;
    final spelling = a.label.toLowerCase().compareTo(b.label.toLowerCase());
    return spelling != 0 ? spelling : a.subtitle.compareTo(b.subtitle);
  });

  return suggestions.take(5).toList();
}

List<AppSearchSuggestion> buildHomeSearchSuggestions(
  List<Map<String, dynamic>> slots,
  String query,
) {
  final normalized = query.trim().toLowerCase();
  if (normalized.isEmpty) return const <AppSearchSuggestion>[];
  return [
    ..._suggestionsForSlots(slots, normalized, AppSearchSuggestionKind.group),
    ..._suggestionsForSlots(slots, normalized, AppSearchSuggestionKind.brand),
    ..._suggestionsForSlots(slots, normalized, AppSearchSuggestionKind.product),
  ];
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  StreamSubscription<Map<String, dynamic>>? _realtimeSubscription;
  final Set<String> _seenRealtimeNotifications = {};
  int _selectedTab = 0;
  String _city = 'Nagpur';
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  List<Map<String, dynamic>> _categories = [];
  List<Map<String, dynamic>> _slots = [];
  List<PropertyAd> _featuredProperties = [];
  bool _categoriesLoading = true;
  bool _slotsLoading = true;
  String? _loadError;

  List<Map<String, dynamic>> get _displayCategories =>
      _categories.where((category) {
        final slug = category['slug']?.toString().trim().toLowerCase();
        final kind = category['kind']?.toString().trim().toUpperCase();
        return kind != 'LISTING' && _supportedCategorySlugs.contains(slug);
      }).toList();

  String? get _propertyCategoryId {
    for (final category in _displayCategories) {
      if (category['slug']?.toString().trim().toLowerCase() ==
          'property-buying') {
        final id = category['_id']?.toString() ?? category['id']?.toString();
        if (id != null && id.isNotEmpty) return id;
      }
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(WorkflowRealtimeClient.instance.connect());
    _realtimeSubscription =
        WorkflowRealtimeClient.instance.events.listen((event) {
      if (event['event'] == 'notification:new' && mounted) {
        final notification = event['data'];
        if (notification is Map) _showRealtimeNotification(notification);
      }
      if (event['event'] == 'property:offer-ready' ||
          event['event'] == 'token-payment:updated') {
        _loadMarketplace();
      }
    });
    final cached = _cachedCategories;
    if (cached != null) {
      _categories = cached;
      _categoriesLoading = false;
    }
    _loadMarketplace();
  }

  void _showRealtimeNotification(Map notification) {
    final id = notification['_id']?.toString();
    if (id != null && !_seenRealtimeNotifications.add(id)) return;
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(notification['title']?.toString() ?? 'New update'),
      action: SnackBarAction(
        label: 'View',
        onPressed: () => Navigator.pushNamed(context, '/notifications'),
      ),
    ));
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
    _realtimeSubscription?.cancel();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  Future<void> _refreshHome() async {
    await _loadMarketplace();
    notifyMySlotsChanged();
  }

  Future<void> _loadCategories() async {
    try {
      final rows = await ApiClient.instance.list('/categories');
      final categories = rows
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      _cachedCategories = categories;
      if (!mounted) return;
      setState(() {
        _categories = categories;
        _categoriesLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _categoriesLoading = false);
    }
  }

  Future<void> _loadSlots() async {
    if (!mounted) return;
    setState(() {
      _slotsLoading = true;
      _loadError = null;
    });
    try {
      final rows = await ApiClient.instance.list(
        '/slots',
        query: {'city': _city},
      );
      if (!mounted) return;
      setState(() {
        _slots = rows
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _slotsLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _slotsLoading = false;
        _loadError =
            'Could not load marketplace data. Check your connection and try again.';
      });
    }
  }

  Future<void> _loadMarketplace() async {
    if (!mounted) return;
    if (_categories.isEmpty) setState(() => _categoriesLoading = true);
    await Future.wait([
      _loadCategories(),
      _loadSlots(),
      _loadFeaturedProperties(),
    ]);
  }

  Future<void> _loadFeaturedProperties() async {
    try {
      final response = await ApiClient.instance.get<Map<String, dynamic>>(
        '/properties',
        query: {'featured': true, 'limit': 10},
      );
      final items = (response.data?['items'] as List? ?? const [])
          .whereType<Map>()
          .map((item) => PropertyAd.fromApi(Map<String, dynamic>.from(item)))
          .where((property) => property.id.isNotEmpty)
          .toList();
      if (!mounted) return;
      setState(() => _featuredProperties = items);
    } catch (_) {
      if (!mounted) return;
      setState(() => _featuredProperties = []);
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
            child: const Text('Cancel'),
          ),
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
      await _loadSlots();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.ivory,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.emeraldLight,
          onRefresh: _refreshHome,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppSpacing.maxContentWidth,
              ),
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(
                  parent: AlwaysScrollableScrollPhysics(),
                ),
                slivers: [
                  SliverToBoxAdapter(child: _header()),
                  SliverToBoxAdapter(child: _search()),
                  SliverToBoxAdapter(child: _hero()),
                  SliverToBoxAdapter(
                    child: PropertiesSection(
                      properties: _featuredProperties,
                      propertyCategoryId: _propertyCategoryId,
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: _shopCategoriesSection(),
                  ),
                  SliverToBoxAdapter(
                    child: MySlotsSection(
                      isLoggedIn:
                          context.watch<AuthProvider>().authToken?.isNotEmpty ==
                              true,
                    ),
                  ),
                  const SliverToBoxAdapter(
                    child: SectionHeading(
                      title: 'Group bookings near you',
                      subtitle: 'Live slots with discounts that keep growing',
                    ),
                  ),
                  if (_slotsLoading)
                    const SliverToBoxAdapter(
                      child: SizedBox(
                        height: 320,
                        child: AppSkeletonList(count: 3, itemHeight: 92),
                      ),
                    )
                  else if (_loadError != null)
                    SliverToBoxAdapter(
                      child: _stateMessage(
                        _loadError!,
                        onRetry: _loadMarketplace,
                      ),
                    )
                  else if (_slots.isEmpty)
                    SliverToBoxAdapter(
                      child: _stateMessage(
                        'No open slots in $_city yet. Create one and invite others.',
                      ),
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
            arguments:
                index == 1 ? {'categoryId': '', 'name': 'All slots'} : null,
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

  Widget _header() => LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 380;
          final brandSize = compact ? 32.0 : 40.0;
          final titleSize = compact ? 18.0 : 22.0;
          return Padding(
            padding: EdgeInsets.fromLTRB(
              compact ? 8 : AppSpacing.lg,
              AppSpacing.md,
              compact ? 8 : AppSpacing.lg,
              AppSpacing.sm,
            ),
            child: Row(
              children: [
                BrandMark(size: brandSize, showShadow: false),
                SizedBox(width: compact ? AppSpacing.xs : AppSpacing.sm + 2),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _greeting.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              fontSize: compact ? 9 : null,
                              letterSpacing: compact ? 0.7 : 1.1,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: 'Buy',
                                style: TextStyle(
                                  fontFamily: AppFonts.display,
                                  fontSize: titleSize,
                                  fontWeight: FontWeight.w600,
                                  fontVariations: const [
                                    FontVariation('wght', 600),
                                  ],
                                  color: AppColors.emerald,
                                ),
                              ),
                              TextSpan(
                                text: 'Together',
                                style: TextStyle(
                                  fontFamily: AppFonts.display,
                                  fontSize: titleSize,
                                  fontWeight: FontWeight.w600,
                                  fontVariations: const [
                                    FontVariation('wght', 600),
                                  ],
                                  color: AppColors.goldDeep,
                                ),
                              ),
                            ],
                          ),
                          maxLines: 1,
                          softWrap: false,
                        ),
                      ),
                    ],
                  ),
                ),
                InkWell(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  onTap: _selectCity,
                  child: SizedBox(
                    key: const ValueKey('home-city-control'),
                    height: 40,
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: compact ? AppSpacing.sm : AppSpacing.md,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        border: Border.all(color: AppColors.stone),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            AppIcons.mapPin,
                            size: compact ? 14 : 15,
                            color: AppColors.emeraldLight,
                          ),
                          const SizedBox(width: 5),
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: compact ? 46 : 110,
                            ),
                            child: Text(
                              _city,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: compact ? 11 : 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.emerald,
                              ),
                            ),
                          ),
                          Icon(
                            AppIcons.chevronRight,
                            size: compact ? 12 : 13,
                            color: AppColors.bodyColor,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                SizedBox(width: compact ? AppSpacing.xs : AppSpacing.sm),
                AppIconButton(
                  icon: AppIcons.notifications,
                  tooltip: 'Notifications',
                  size: compact ? 36 : 44,
                  badge: true,
                  onPressed: () =>
                      Navigator.pushNamed(context, '/notifications'),
                ),
              ],
            ),
          );
        },
      );

  void _submitSearch(String value) {
    Navigator.pushNamed(
      context,
      '/slots',
      arguments: {
        'categoryId': '',
        'name': 'Search slots',
        'search': value.trim(),
      },
    );
  }

  void _onSuggestionSelected(AppSearchSuggestion suggestion) {
    if (suggestion.kind == AppSearchSuggestionKind.group) {
      Navigator.pushNamed(
        context,
        '/slots/detail',
        arguments: suggestion.value,
      );
      return;
    }
    _submitSearch(suggestion.label);
  }

  Iterable<AppSearchSuggestion> _searchOptions(TextEditingValue value) =>
      buildHomeSearchSuggestions(_slots, value.text);

  Widget _search() => Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.xs,
          AppSpacing.lg,
          AppSpacing.sm,
        ),
        child: SizedBox(
          key: const ValueKey('home-search-control'),
          height: 40,
          child: AppSearchAutocomplete(
            controller: _searchController,
            focusNode: _searchFocusNode,
            optionsBuilder: _searchOptions,
            onSubmitted: _submitSearch,
            onSuggestionSelected: _onSuggestionSelected,
            suffixIcon: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.emeraldSoft,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: const Icon(
                  AppIcons.filter,
                  size: 15,
                  color: AppColors.emerald,
                ),
              ),
            ),
          ),
        ),
      );

  Widget _hero() => LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 600;
          final narrow = constraints.maxWidth < 380;
          final ultraNarrow = constraints.maxWidth < 260;
          final horizontalPadding =
              compact ? (ultraNarrow ? 8.0 : 12.0) : AppSpacing.xl;
          final illustrationSize = compact
              ? (ultraNarrow
                  ? 34.0
                  : narrow
                      ? 52.0
                      : 60.0)
              : 88.0;
          return Padding(
            padding: EdgeInsets.fromLTRB(
              compact ? (ultraNarrow ? 6 : 12) : AppSpacing.lg,
              0,
              compact ? (ultraNarrow ? 6 : 12) : AppSpacing.lg,
              compact ? AppSpacing.sm : AppSpacing.md,
            ),
            child: Container(
              key: const ValueKey('home-hero-banner'),
              height: compact ? AppDimensions.homeFeatureCardHeight : null,
              padding: EdgeInsets.symmetric(
                horizontal: horizontalPadding,
                vertical: compact ? (ultraNarrow ? 6 : 8) : AppSpacing.xxl,
              ),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.lg),
                gradient: const LinearGradient(
                  colors: [AppColors.dark, AppColors.emeraldDark],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: Border.all(
                  color: AppColors.goldHairline.withValues(alpha: 0.5),
                ),
                boxShadow: AppElevation.soft,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: const Text(
                            'VERIFIED GROUP BUYING',
                            maxLines: 1,
                            softWrap: false,
                            style: TextStyle(
                              color: AppColors.gold,
                              letterSpacing: 1.1,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        SizedBox(
                            height: compact
                                ? (ultraNarrow ? 2 : 3)
                                : AppSpacing.md),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Big buys. Better prices.',
                            maxLines: 1,
                            softWrap: false,
                            style: TextStyle(
                              color: AppColors.ivory,
                              fontFamily: AppFonts.display,
                              fontSize: compact
                                  ? (ultraNarrow
                                      ? 15
                                      : narrow
                                          ? 17
                                          : constraints.maxWidth < 430
                                              ? 19
                                              : 21)
                                  : 32,
                              fontWeight: FontWeight.w600,
                              fontVariations: const [
                                FontVariation('wght', 600)
                              ],
                              height: 1.05,
                              letterSpacing: compact ? -0.55 : -0.8,
                            ),
                          ),
                        ),
                        SizedBox(
                            height: compact
                                ? (ultraNarrow ? 2 : 3)
                                : AppSpacing.md),
                        Text(
                          'Join a slot and unlock a better discount with\nevery passing day.',
                          maxLines: ultraNarrow ? 3 : null,
                          overflow: ultraNarrow
                              ? TextOverflow.ellipsis
                              : TextOverflow.clip,
                          style: TextStyle(
                            color: AppColors.goldPale,
                            fontSize: compact ? (ultraNarrow ? 9 : 10) : 13,
                            height: compact ? (ultraNarrow ? 1.1 : 1.15) : 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: compact
                        ? (ultraNarrow ? 4 : AppSpacing.sm)
                        : AppSpacing.md,
                  ),
                  Container(
                    width: illustrationSize,
                    height: illustrationSize,
                    decoration: BoxDecoration(
                      color: AppColors.gold.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppColors.gold.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Icon(
                      AppIcons.groups,
                      size: compact
                          ? (ultraNarrow
                              ? 22
                              : narrow
                                  ? 30
                                  : 34)
                          : 42,
                      color: AppColors.gold,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );

  Widget _categoryList() {
    if (_categoriesLoading) return const AppCategorySkeletonList();
    final shopCategories = _displayCategories.where((item) {
      final slug = (item['slug'] ?? '').toString().trim().toLowerCase();
      return _supportedCategorySlugs.contains(slug);
    }).toList()
      ..sort((a, b) {
        final sa = (a['slug'] ?? '').toString().trim().toLowerCase();
        final sb = (b['slug'] ?? '').toString().trim().toLowerCase();
        return _supportedCategorySlugs
            .indexOf(sa)
            .compareTo(_supportedCategorySlugs.indexOf(sb));
      });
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
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 600) {
          final categoryCardSize = (constraints.maxWidth - 36) / 4;
          const categoryLabelHeight = 24.0;
          const categoryImageLabelGap = 3.0;
          return Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, AppSpacing.md),
            child: GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: shopCategories.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                crossAxisSpacing: 4,
                mainAxisSpacing: 6,
                mainAxisExtent: categoryCardSize +
                    categoryImageLabelGap +
                    categoryLabelHeight,
              ),
              itemBuilder: (context, index) => _categoryCard(
                shopCategories[index],
                compact: true,
                imageSize: categoryCardSize,
                labelHeight: categoryLabelHeight,
                imageLabelGap: categoryImageLabelGap,
              ),
            ),
          );
        }
        return SizedBox(
          height: 120,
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
            itemBuilder: (context, index) => SizedBox(
              width: 104,
              child: _categoryCard(
                shopCategories[index],
                compact: false,
                imageSize: 72,
                labelHeight: 26,
                imageLabelGap: 4,
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _shopCategoriesSection() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 4),
            child: Text(
              'Shop by category',
              style: TextStyle(
                color: AppColors.headingColor,
                fontFamily: AppFonts.display,
                fontSize: 16,
                fontWeight: FontWeight.w600,
                fontVariations: const [FontVariation('wght', 600)],
              ),
            ),
          ),
          _categoryList(),
        ],
      );

  Widget _categoryCard(
    Map<String, dynamic> item, {
    required bool compact,
    required double imageSize,
    required double labelHeight,
    required double imageLabelGap,
  }) {
    final slug = (item['slug'] ?? '').toString().trim().toLowerCase();
    final name = {
          'property-buying': 'Properties',
          'electronics-gadgets': 'Electronics',
        }[slug] ??
        item['name']?.toString() ??
        'Category';
    final imageAsset = switch (slug) {
      'automobile' => 'Assets/category/automobile.png',
      'property-buying' => 'Assets/category/properties.png',
      'electronics-gadgets' => 'Assets/category/electronics.png',
      'construction-material' => 'Assets/category/construction_material.png',
      _ => null,
    };
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox.square(
          key: ValueKey('home-category-$slug'),
          dimension: imageSize,
          child: AppCard(
            padding: const EdgeInsets.all(4),
            onTap: () => Navigator.pushNamed(
              context,
              slug == 'construction-material'
                  ? '/construction/materials'
                  : '/slots',
              arguments: {
                '_id': item['_id'],
                'categoryId': item['_id'],
                'name': name,
              },
            ),
            child: Center(
              child: imageAsset == null
                  ? Icon(
                      _categoryIcon(slug),
                      color: AppColors.emerald,
                      size: compact ? 24 : 36,
                    )
                  : Image.asset(
                      imageAsset,
                      key: ValueKey('home-category-image-$slug'),
                      width: double.infinity,
                      height: double.infinity,
                      fit: BoxFit.contain,
                      alignment: Alignment.center,
                    ),
            ),
          ),
        ),
        SizedBox(height: imageLabelGap),
        SizedBox(
          height: labelHeight,
          child: Align(
            alignment: Alignment.topCenter,
            child: Text(
              name,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: compact ? 10 : 11,
                height: 1.15,
                fontWeight: FontWeight.w700,
                color: AppColors.headingColor,
              ),
            ),
          ),
        ),
      ],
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
          onTap: () => Navigator.pushNamed(
            context,
            '/slots/detail',
            arguments: slot['_id'],
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.goldSoft,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  border: Border.all(color: AppColors.goldHairline),
                ),
                child: const Icon(
                  AppIcons.groups,
                  size: 19,
                  color: AppColors.emerald,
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
                        color: AppColors.headingColor,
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
                color: AppColors.bodyColor,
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

  Widget _buildDealCard({
    required String slotId,
    required String title,
    required String subtitle,
    required String? imageUrl,
    required double discount,
    required double timeProgress,
    required int participants,
    required String time,
    required String badge,
    bool isMember = false,
  }) {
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
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 92,
                height: 92,
                decoration: BoxDecoration(
                  color: const Color(0xffF5F6F3),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: imageUrl == null
                      ? const Icon(
                          AppIcons.package,
                          size: 38,
                          color: AppColors.emerald,
                        )
                      : Image.network(
                          imageUrl,
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => const Icon(
                            AppIcons.package,
                            size: 38,
                            color: AppColors.emerald,
                          ),
                        ),
                ),
              ),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xffE9F5EC),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            badge,
                            style: const TextStyle(
                              fontSize: 9,
                              color: AppColors.primaryGreenColor,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (isMember) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xffE7F2E8),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: const Text(
                              'Joined',
                              style: TextStyle(
                                fontSize: 9,
                                color: AppColors.primaryGreenColor,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xff7D867F),
                      ),
                    ),
                    const SizedBox(height: 7),
                    Row(
                      children: [
                        Text(
                          '${discount.toStringAsFixed(2)}% today',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primaryGreenColor,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(5),
                  child: LinearProgressIndicator(
                    value: timeProgress,
                    minHeight: 7,
                    color: AppColors.primaryGreenColor,
                    backgroundColor: const Color(0xffE9EEE9),
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Text(
                '$participants participants',
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(
                Icons.schedule_rounded,
                size: 14,
                color: Color(0xff7D867F),
              ),
              const SizedBox(width: 4),
              Text(
                time,
                style: const TextStyle(fontSize: 11, color: Color(0xff68736B)),
              ),
              const Spacer(),
              SizedBox(
                width: 108,
                height: 42,
                child: FilledButton(
                  onPressed: () => Navigator.pushNamed(
                    context,
                    '/slots/detail',
                    arguments: slotId,
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primaryGreenColor,
                    padding: const EdgeInsets.symmetric(horizontal: 15),
                    minimumSize: const Size(0, 42),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Text(
                    'View slot',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _createSlot() async {
    final supportedCategories = _displayCategories.where((item) {
      final slug = item['slug']?.toString().trim().toLowerCase();
      return _supportedCategorySlugs.contains(slug);
    }).toList()
      ..sort((a, b) {
        final firstSlug = a['slug']?.toString().trim().toLowerCase() ?? '';
        final secondSlug = b['slug']?.toString().trim().toLowerCase() ?? '';
        return _supportedCategorySlugs
            .indexOf(firstSlug)
            .compareTo(_supportedCategorySlugs.indexOf(secondSlug));
      });
    final category = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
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
            ...supportedCategories.map(
              (item) => ListTile(
                leading: Icon(
                  _categoryIcon(item['slug']?.toString() ?? ''),
                  color: AppColors.emeraldLight,
                ),
                title: Text(
                  item['slug']?.toString() == 'property-buying'
                      ? 'Properties'
                      : item['name']?.toString() ?? 'Category',
                ),
                onTap: () => Navigator.pop(sheetContext, item),
              ),
            ),
          ],
        ),
      ),
    );
    if (category == null || !mounted) return;
    if (category['slug']?.toString() == 'construction-material') {
      await Navigator.pushNamed(context, '/construction/materials',
          arguments: category);
      return;
    }
    await Navigator.pushNamed(
      context,
      '/slots/create',
      arguments: {
        'categoryId': category['_id']?.toString(),
        'categoryName': category['name']?.toString(),
      },
    );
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
          color: AppColors.emeraldSoft,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: AppColors.goldHairline),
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
                color: AppColors.emeraldLight,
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
                      fontFamily: AppFonts.display,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      fontVariations: <FontVariation>[
                        FontVariation('wght', 600)
                      ],
                      color: AppColors.emerald,
                    ),
                  ),
                  SizedBox(height: AppSpacing.xs),
                  Text(
                    'Create a slot and invite others to join.',
                    style:
                        TextStyle(fontSize: 11.5, color: AppColors.bodyColor),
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
        return AppIcons.car;
      case 'electronics-gadgets':
        return AppIcons.smartphone;
      case 'machinery':
        return AppIcons.package;
      case 'construction-material':
        return AppIcons.buildingMaterials;
      case 'property-buying':
        return AppIcons.home;
      case 'flat':
        return AppIcons.home;
      default:
        return AppIcons.tag;
    }
  }
}
