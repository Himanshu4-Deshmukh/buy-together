import 'package:flutter/material.dart';

import '../../app_colors.dart';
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
      eyebrow: 'Buy together',
      title: 'Better prices,\nshared with people.',
      description:
          'Join a verified buying group and unlock a price nobody gets alone.',
      accent: AppColors.royalBlueColor,
    ),
    _OnboardingPage(
      icon: AppIcons.percent,
      eyebrow: 'Live discounts',
      title: 'Watch your saving\ngrow in real time.',
      description:
          'Every slot shows the current discount, the final target and exactly how much time is left.',
      accent: AppColors.tealAccent,
    ),
    _OnboardingPage(
      icon: AppIcons.shieldCheck,
      eyebrow: 'Simple and secure',
      title: 'One group.\nOne confirmed booking.',
      description:
          'When the slot closes, your booking is created automatically and you are notified instantly.',
      accent: AppColors.warningColor,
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

  void _next() {
    if (_page < _pages.length - 1) {
      _controller.nextPage(
        duration: AppMotion.normal,
        curve: AppMotion.curve,
      );
      return;
    }
    Navigator.of(context).pushNamedAndRemoveUntil('/', (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final isWide = size.width >= 900;
    final page = _pages[_page];

    return Scaffold(
      backgroundColor: AppColors.canvasColor,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1120),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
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
                        const SizedBox(height: AppSpacing.xl),
                        Expanded(child: _buildContent()),
                      ],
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
        const BrandMark(size: 48),
        const Spacer(),
        AnimatedSwitcher(
          duration: AppMotion.normal,
          switchInCurve: AppMotion.curve,
          child: Column(
            key: ValueKey<int>(_page),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _pages[_page].eyebrow.toUpperCase(),
                style: const TextStyle(
                  color: AppColors.royalBlueColor,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.4,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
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
                        color: AppColors.mutedTextColor,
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
                  color: active
                      ? AppColors.royalBlueColor
                      : AppColors.borderColor,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
              );
            }),
            const Spacer(),
            TextButton(
              onPressed: () => Navigator.of(context)
                  .pushNamedAndRemoveUntil('/', (_) => false),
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
            colors: [AppColors.navyColor, AppColors.royalBlueColor],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.royalBlueColor.withValues(alpha: 0.24),
              blurRadius: 36,
              offset: const Offset(0, 18),
            ),
          ],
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
                  color: Colors.white.withValues(alpha: 0.08),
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
                  color: AppColors.tealAccent.withValues(alpha: 0.18),
                  shape: BoxShape.circle,
                ),
              ),
            ),
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 0.82, end: 1),
                    duration: const Duration(milliseconds: 380),
                    curve: Curves.easeOutBack,
                    builder: (context, scale, _) => Transform.scale(
                      scale: scale,
                      child: Container(
                        width: compact ? 78 : 120,
                        height: compact ? 78 : 120,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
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
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.sm,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Text(
                      page.eyebrow,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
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
    required this.eyebrow,
    required this.title,
    required this.description,
    required this.accent,
  });

  final IconData icon;
  final String eyebrow;
  final String title;
  final String description;
  final Color accent;
}
