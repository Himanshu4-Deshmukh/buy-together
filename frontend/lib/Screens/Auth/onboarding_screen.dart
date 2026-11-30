import 'package:flutter/material.dart';

import '../../ui/design_system.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _controller = PageController();
  int _page = 0;

  static const List<_OnboardingPage> _pages = [
    _OnboardingPage(
      icon: AppIcons.groups,
      stepLabel: 'STEP 1 OF 3',
      title: 'Join a group',
      description:
          'Browse verified buying groups for products like cars, flats/plots, electronics and construction material, and join one that matches what you want to buy.',
      accent: AppColors.emeraldLight,
    ),
    _OnboardingPage(
      icon: AppIcons.percent,
      stepLabel: 'STEP 2 OF 3',
      title: 'Unlock better prices',
      description:
          'As more people join the group, the discount grows live. The more members, the lower the price for everyone.',
      accent: AppColors.gold,
    ),
    _OnboardingPage(
      icon: AppIcons.check,
      stepLabel: 'STEP 3 OF 3',
      title: 'Auto booking',
      description:
          'When the group closes, the order is booked automatically at the final discounted price, with one simple checkout.',
      accent: AppColors.goldDeep,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _controller.addListener(() {
      final page = _controller.page?.round() ?? 0;
      if (page != _page) setState(() => _page = page);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double _dragStartX = 0;

  void _next() {
    if (_page < _pages.length - 1) {
      setState(() => _page++);
      return;
    }
    Navigator.of(context).pushNamedAndRemoveUntil('/login', (_) => false);
  }

  void _onHorizontalDragStart(DragStartDetails details) {
    _dragStartX = details.globalPosition.dx;
  }

  void _onHorizontalDragEnd(DragEndDetails details) {
    final dx = details.globalPosition.dx - _dragStartX;
    if (dx < -50 && _page < _pages.length - 1) {
      setState(() => _page++);
    } else if (dx > 50 && _page > 0) {
      setState(() => _page--);
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final isWide = size.width >= 900;
    final page = _pages[_page];

    return Scaffold(
      backgroundColor: AppColors.ivory,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1120),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: GestureDetector(
                onHorizontalDragStart: _onHorizontalDragStart,
                onHorizontalDragEnd: _onHorizontalDragEnd,
                child: isWide
                    ? Row(
                        children: [
                          Expanded(child: _buildVisual(page, compact: false)),
                          const SizedBox(width: AppSpacing.xxxl),
                          Expanded(child: _buildContent()),
                        ],
                      )
                    : Column(
                        children: [
                          _buildVisual(page, compact: true),
                          const SizedBox(height: AppSpacing.md),
                          Expanded(child: _buildContent()),
                        ],
                      ),
                ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContent() {
    return Column(
      key: const ValueKey('onboarding-content'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Spacer(),
        AnimatedSwitcher(
          duration: AppMotion.normal,
          switchInCurve: AppMotion.curve,
          child: Column(
            key: ValueKey<int>(_page),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _pages[_page].stepLabel,
                style: const TextStyle(
                  color: AppColors.goldDeep,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.4,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                _pages[_page].title,
                style: Theme.of(context).textTheme.displayLarge,
              ),
              const SizedBox(height: AppSpacing.md),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Text(
                  _pages[_page].description,
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: AppColors.bodyColor,
                      ),
                ),
              ),
            ],
          ),
        ),
        const Spacer(),
        Row(
          children: [
            ...List.generate(_pages.length, (index) {
              final active = index == _page;
              return AnimatedContainer(
                duration: AppMotion.normal,
                margin: const EdgeInsets.only(right: 6),
                width: active ? 24 : 7,
                height: 7,
                decoration: BoxDecoration(
                  color: active ? AppColors.emeraldLight : AppColors.stone,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
              );
            }),
            const Spacer(),
            TextButton(
              onPressed: () => Navigator.of(context)
                  .pushNamedAndRemoveUntil('/login', (_) => false),
              child: const Text('Skip'),
            ),
            const SizedBox(width: AppSpacing.sm),
            AppButton(
              label: _page == _pages.length - 1 ? 'Get started' : 'Continue',
              onPressed: _next,
              icon: _page == _pages.length - 1 ? AppIcons.check : null,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildVisual(_OnboardingPage page, {required bool compact}) {
    return AnimatedSwitcher(
      duration: AppMotion.normal,
      switchInCurve: AppMotion.curve,
      child: Container(
        key: ValueKey<int>(_page),
        height: compact ? 220 : 520,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.xl),
          gradient: const LinearGradient(
            colors: [AppColors.dark, AppColors.emeraldDark],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border:
              Border.all(color: AppColors.goldHairline.withValues(alpha: 0.5)),
          boxShadow: AppElevation.soft,
        ),
        child: Stack(
          children: [
            Positioned(
              right: -45,
              top: -45,
              child: Container(
                width: 190,
                height: 190,
                decoration: BoxDecoration(
                  color: AppColors.gold.withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                ),
              ),
            ),
            Positioned(
              left: -60,
              bottom: -80,
              child: Container(
                width: 240,
                height: 240,
                decoration: BoxDecoration(
                  color: AppColors.gold.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
              ),
            ),
            Center(
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0.82, end: 1),
                duration: const Duration(milliseconds: 380),
                curve: Curves.easeOutBack,
                builder: (context, scale, _) => Transform.scale(
                  scale: scale,
                  child: Container(
                    width: compact ? 78 : 120,
                    height: compact ? 78 : 120,
                    decoration: BoxDecoration(
                      color: AppColors.gold.withValues(alpha: 0.1),
                      borderRadius:
                          BorderRadius.circular(compact ? 26 : 38),
                      border: Border.all(
                        color: page.accent.withValues(alpha: 0.7),
                        width: 1.5,
                      ),
                    ),
                    child: Icon(
                      page.icon,
                      size: compact ? 40 : 60,
                      color: AppColors.gold,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OnboardingPage {
  const _OnboardingPage({
    required this.icon,
    required this.stepLabel,
    required this.title,
    required this.description,
    required this.accent,
  });

  final IconData icon;
  final String stepLabel;
  final String title;
  final String description;
  final Color accent;
}
