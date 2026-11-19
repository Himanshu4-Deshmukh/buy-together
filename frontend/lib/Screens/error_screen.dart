import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../ui/design_system.dart';

class ErrorScreem extends StatelessWidget {
  const ErrorScreem({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.canvasColor,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: AppCard(
                padding: const EdgeInsets.all(AppSpacing.xxl),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 66,
                      height: 66,
                      decoration: BoxDecoration(
                        color: AppColors.errorSoft,
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                      ),
                      child: const Icon(
                        AppIcons.alert,
                        size: 30,
                        color: AppColors.errorColor,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    Text(
                      'This page is unavailable',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'The link may be outdated. Head back to your dashboard and keep exploring groups.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            height: 1.5,
                          ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    AppButton(
                      label: 'Back to home',
                      icon: AppIcons.home,
                      expanded: true,
                      onPressed: () => Navigator.of(context)
                          .pushNamedAndRemoveUntil('/home', (_) => false),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}
