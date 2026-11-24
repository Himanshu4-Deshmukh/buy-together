import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../ui/design_system.dart';

class HelpSupportScreen extends StatelessWidget {
  const HelpSupportScreen({super.key});

  static const _faqs = <(String, String)>[
    (
      'How does a slot work?',
      'A customer creates a slot with product details, quantity per user, city, and a closing deadline. The creator is automatically the first participant.'
    ),
    (
      'How is the discount decided?',
      'The discount grows with participant count using the configured discount tiers. The final discount is fixed when the slot closes.'
    ),
    (
      'Can I leave a slot?',
      'Yes. You can leave while the slot is open and before its deadline.'
    ),
    (
      'What happens at the deadline?',
      'The slot closes automatically. Each participant receives a booking and an in-app notification with the final discount.'
    ),
    (
      'Where do I find my booking?',
      'Open My Groups from the bottom navigation, then switch to Orders after the slot deadline.'
    ),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.ivory,
        appBar: AppBar(title: const Text('Help and support')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.lg,
            60,
          ),
          children: [
            _hero(context),
            const SizedBox(height: AppSpacing.xl),
            const SectionHeading(
              title: 'Group buying basics',
              subtitle: 'Everything you need to join with confidence.',
            ),
            AppCard(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: Column(
                children: [
                  for (final entry in _faqs) ...[
                    ExpansionTile(
                      leading: const Icon(
                        AppIcons.info,
                        size: 18,
                        color: AppColors.emeraldLight,
                      ),
                      title: Text(
                        entry.$1,
                        style: const TextStyle(
                          color: AppColors.headingColor,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      childrenPadding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        0,
                        AppSpacing.lg,
                        AppSpacing.lg,
                      ),
                      iconColor: AppColors.emeraldLight,
                      collapsedIconColor: AppColors.bodyColor,
                      children: [
                        Text(
                          entry.$2,
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    height: 1.55,
                                  ),
                        ),
                      ],
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                      child: Divider(height: 1),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            AppCard(
              color: AppColors.goldSoft,
              borderColor: AppColors.emeraldLight.withValues(alpha: 0.16),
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
                      AppIcons.sparkles,
                      color: AppColors.emeraldLight,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  const Expanded(
                    child: Text(
                      'Still need help? Explore active groups or check your profile for support options.',
                      style: TextStyle(
                        color: AppColors.headingColor,
                        fontSize: 12.5,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            AppButton(
              label: 'Explore groups',
              icon: AppIcons.arrowRight,
              onPressed: () => Navigator.pushNamed(context, '/slots'),
              expanded: true,
            ),
          ],
        ),
      );

  Widget _hero(BuildContext context) => Container(
        padding: const EdgeInsets.all(AppSpacing.xl),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.xl),
          gradient: const LinearGradient(
            colors: [AppColors.dark, AppColors.emeraldDark],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border:
              Border.all(color: AppColors.goldHairline.withValues(alpha: 0.5)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            StatusPill(
              label: 'help center',
              icon: AppIcons.sparkles,
              color: AppColors.ivory,
              backgroundColor: AppColors.gold.withValues(alpha: 0.15),
              compact: true,
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Questions? We’ve got answers.',
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    color: AppColors.ivory,
                  ),
            ),
            const SizedBox(height: AppSpacing.sm),
            const Text(
              'BuyTogether turns individual orders into one stronger group purchase.',
              style: TextStyle(
                color: AppColors.goldPale,
                fontSize: 13,
                height: 1.45,
              ),
            ),
          ],
        ),
      );
}
