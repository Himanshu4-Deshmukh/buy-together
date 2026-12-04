import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../Services/Providers/auth.provider.dart';
import '../../ui/design_system.dart';
import 'access_screen.dart';

class AdminGuard extends StatelessWidget {
  const AdminGuard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    if (auth.isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!auth.isAdmin) return const AccessDeniedScreen();
    final base = Theme.of(context);
    return Theme(
      data: base.copyWith(
        scaffoldBackgroundColor: AppColors.ivory,
        appBarTheme: base.appBarTheme.copyWith(
          backgroundColor: AppColors.surface,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          shape: const Border(
            bottom: BorderSide(color: AppColors.stone),
          ),
        ),
        cardTheme: base.cardTheme.copyWith(
          color: AppColors.surface,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            side: const BorderSide(color: AppColors.stone),
          ),
        ),
        inputDecorationTheme: base.inputDecorationTheme.copyWith(
          filled: true,
          fillColor: AppColors.surface,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.md,
          ),
        ),
        dataTableTheme: DataTableThemeData(
          headingRowColor: WidgetStatePropertyAll(AppColors.ivory),
          headingTextStyle: base.textTheme.labelLarge?.copyWith(
            color: AppColors.emerald,
          ),
          dataTextStyle: base.textTheme.bodyMedium,
          dividerThickness: 0.8,
          horizontalMargin: AppSpacing.lg,
          columnSpacing: AppSpacing.lg,
        ),
      ),
      child: child,
    );
  }
}
