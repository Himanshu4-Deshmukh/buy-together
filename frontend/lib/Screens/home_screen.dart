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
                  SliverToBoxAdapter(child: _groupBookingsHeading()),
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
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xffE8F3E9),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: AppColors.shadowWarm.withValues(alpha: 0.10),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18.5),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(18.5),
                  splashColor: AppColors.gold.withValues(alpha: 0.12),
                  highlightColor: AppColors.gold.withValues(alpha: 0.06),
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
                  child: Padding(
                    padding: const EdgeInsets.all(4),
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
                color: const Color(0xff183D32),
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
    final participants = (slot['participantCount'] as num?)?.toInt() ?? 0;
    final discount =
        (slot['currentDiscountPercent'] as num?)?.toDouble() ?? 1.0;
    final lastDate = formatBuyingPeriodEndDate(
      lastJoinDate: slot['lastJoinDate']?.toString(),
      endTimestamp: slot['deadline']?.toString(),
    );
    final name = slot['productName']?.toString() ?? 'Group booking slot';
    final brand = slot['brandModel']?.toString().trim() ?? '';
    final productName = brand.isNotEmpty &&
            !name.toLowerCase().contains(brand.toLowerCase())
        ? '$name $brand'
        : name;
    return _buildDealCard(
      slotId: slot['_id']?.toString() ?? '',
      title: productName,
      subtitle:
          '${slot['brandModel'] ?? 'Any brand'} · ${slot['city'] ?? _city}',
      discount: discount,
      participants: participants,
      time: lastDate,
      isMember: slot['isMember'] == true,
    );
  }

  Widget _groupBookingsHeading() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: const Color(0xffE8F1EB),
              borderRadius: BorderRadius.circular(15),
            ),
            child: const Icon(AppIcons.package, size: 29, color: AppColors.primaryGreenColor),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Group bookings near you',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: AppColors.headingColor, fontSize: 20, fontWeight: FontWeight.w600, letterSpacing: -0.3),
                ),
                Text(
                  'Live slots with discounts that keep growing',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: Color(0xff707070), fontSize: 14, fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            tooltip: 'Browse group bookings',
            onPressed: () => Navigator.pushNamed(context, '/slots'),
            icon: const Icon(AppIcons.chevronRight, size: 27, color: Color(0xff555555)),
          ),
        ],
      ),
    );
  }

  Widget _buildDealCard({
    required String slotId,
    required String title,
    required String subtitle,
    required double discount,
    required int participants,
    required String time,
    bool isMember = false,
  }) {
    return Container(
      margin: const EdgeInsets.fromLTRB(18, 0, 18, 14),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xffD9D9D9), width: 1.2),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .045), blurRadius: 16, offset: const Offset(0, 5))],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) => constraints.maxWidth >= 720
            ? _wideDealCard(slotId: slotId, title: title, subtitle: subtitle, discount: discount, participants: participants, time: time, isMember: isMember)
            : _compactDealCard(slotId: slotId, title: title, subtitle: subtitle, discount: discount, participants: participants, time: time, isMember: isMember),
      ),
    );
  }

  Widget _wideDealCard({
    required String slotId,
    required String title,
    required String subtitle,
    required double discount,
    required int participants,
    required String time,
    required bool isMember,
  }) {
    return SizedBox(
      height: 108,
      child: Row(
        children: [
          _slotIconTile(84),
          _cardDivider(),
          Expanded(
            flex: 3,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: _slotTitle(title, subtitle, isMember),
            ),
          ),
          _cardDivider(),
          Expanded(
            flex: 2,
            child: _cardMetric(
              value: '${discount.toStringAsFixed(2)}%',
              label: 'today',
              valueColor: AppColors.primaryGreenColor,
            ),
          ),
          _cardDivider(),
          Expanded(
            flex: 2,
            child: _cardMetric(
              value: '$participants',
              label: 'participants',
              icon: AppIcons.users,
            ),
          ),
          _cardDivider(),
          Expanded(
            flex: 2,
            child: _cardMetric(
              value: time,
              label: 'Ends',
              icon: AppIcons.clock,
            ),
          ),
          const SizedBox(width: 14),
          _viewSlotButton(slotId, 150, 68),
        ],
      ),
    );
  }

  Widget _compactDealCard({
    required String slotId,
    required String title,
    required String subtitle,
    required double discount,
    required int participants,
    required String time,
    required bool isMember,
  }) {
    return Column(
      children: [
        Row(
          children: [
            _slotIconTile(62),
            const SizedBox(width: 12),
            Expanded(child: _slotTitle(title, subtitle, isMember)),
            const SizedBox(width: 8),
            Text(
              '${discount.toStringAsFixed(2)}% today',
              style: const TextStyle(
                color: AppColors.primaryGreenColor,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 10),
          child: Divider(height: 1, color: Color(0xffE2E4E2)),
        ),
        Row(
          children: [
            Expanded(child: _compactMetric(AppIcons.users, '$participants participants')),
            Expanded(child: _compactMetric(AppIcons.clock, 'Ends $time')),
            const SizedBox(width: 8),
            _viewSlotButton(slotId, 104, 40),
          ],
        ),
      ],
    );
  }

  Widget _slotIconTile(double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: const Color(0xffEAF2EC), borderRadius: BorderRadius.circular(16)),
      child: Icon(AppIcons.package, size: size * .53, color: AppColors.primaryGreenColor),
    );
  }

  Widget _cardDivider() => Container(
        width: 1,
        height: 76,
        margin: const EdgeInsets.symmetric(horizontal: 14),
        color: const Color(0xffD9DDDA),
      );

  Widget _slotTitle(String title, String subtitle, bool isMember) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(color: const Color(0xffDDF8EA), borderRadius: BorderRadius.circular(9)),
              child: const Text('OPEN SLOT', style: TextStyle(fontSize: 11, color: AppColors.primaryGreenColor, fontWeight: FontWeight.w700)),
            ),
            if (isMember) const Text('Joined', style: TextStyle(fontSize: 10, color: AppColors.primaryGreenColor, fontWeight: FontWeight.w600)),
          ],
        ),
        const SizedBox(height: 4),
        Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.black, fontSize: 17, fontWeight: FontWeight.w600)),
        Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xff7D867F), fontSize: 12)),
      ],
    );
  }

  Widget _cardMetric({
    required String value,
    required String label,
    IconData? icon,
    Color valueColor = Colors.black,
  }) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 22, color: const Color(0xff6F7471)),
              const SizedBox(width: 7),
            ],
            Flexible(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: valueColor,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: Color(0xff737773), fontSize: 14),
        ),
      ],
    );
  }

  Widget _compactMetric(IconData icon, String label) {
    return Row(
      children: [
        Icon(icon, size: 17, color: const Color(0xff737773)),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Color(0xff737773),
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _viewSlotButton(String slotId, double width, double height) {
    return SizedBox(
      width: width,
      height: height,
      child: FilledButton(
        onPressed: () => Navigator.pushNamed(
          context,
          '/slots/detail',
          arguments: slotId,
        ),
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primaryGreenColor,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        child: const FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            'View slot',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
        ),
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
