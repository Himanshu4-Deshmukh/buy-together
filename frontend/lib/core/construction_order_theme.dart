import 'package:flutter/material.dart';

import '../ui/design_system.dart';

/// Premium cream palette scoped to the construction order flow.
ThemeData constructionOrderTheme(BuildContext context) {
  final base = Theme.of(context);
  final scheme = ColorScheme.light(
    primary: AppColors.emerald,
    onPrimary: AppColors.surface,
    primaryContainer: AppColors.emeraldSoft,
    onPrimaryContainer: AppColors.emeraldDark,
    secondary: AppColors.goldDeep,
    onSecondary: AppColors.dark,
    secondaryContainer: AppColors.goldSoft,
    onSecondaryContainer: AppColors.emerald,
    surface: AppColors.surface,
    onSurface: AppColors.headingColor,
    surfaceContainerHighest: AppColors.sand,
    onSurfaceVariant: AppColors.bodyColor,
    error: AppColors.error,
    onError: AppColors.surface,
    errorContainer: AppColors.errorSoft,
    onErrorContainer: AppColors.error,
    outline: AppColors.stone,
    outlineVariant: AppColors.stone,
    shadow: AppColors.shadowWarm.withValues(alpha: .12),
    scrim: AppColors.dark.withValues(alpha: .42),
    inverseSurface: AppColors.dark,
    onInverseSurface: AppColors.onDark,
    inversePrimary: AppColors.gold,
  );

  return base.copyWith(
    brightness: Brightness.light,
    colorScheme: scheme,
    primaryColor: AppColors.emerald,
    scaffoldBackgroundColor: AppColors.ivory,
    canvasColor: AppColors.ivory,
    cardColor: AppColors.sand,
    dividerColor: AppColors.stone,
    textTheme: base.textTheme.apply(
      bodyColor: AppColors.bodyColor,
      displayColor: AppColors.headingColor,
    ),
    iconTheme: const IconThemeData(color: AppColors.emerald),
    appBarTheme: base.appBarTheme.copyWith(
      backgroundColor: AppColors.ivory,
      foregroundColor: AppColors.emerald,
      iconTheme: const IconThemeData(color: AppColors.emerald),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: const BorderSide(color: AppColors.stone),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: const BorderSide(color: AppColors.stone),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: const BorderSide(color: AppColors.emerald, width: 1.4),
      ),
    ),
  );
}
