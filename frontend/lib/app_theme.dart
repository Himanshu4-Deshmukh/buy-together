import 'package:flutter/material.dart';

import 'package:ecom/app_colors.dart';
import 'package:ecom/ui/design_system.dart';

/// Global Material theme. All values resolve back to [AppColors] and the
/// tokens in `design_system.dart` so the design can be tuned in one place.
class AppTheme {
  static const String fontFamily = AppFonts.body;
  static const String headingFontFamily = AppFonts.display;

  static TextStyle _heading(
    double size, {
    FontWeight weight = FontWeight.w600,
    double height = 1.16,
    double letterSpacing = -0.4,
    Color color = AppColors.headingColor,
  }) {
    return TextStyle(
      fontFamily: headingFontFamily,
      fontSize: size,
      fontWeight: weight,
      fontVariations: <FontVariation>[
        FontVariation.weight(weight.value.toDouble()),
      ],
      height: height,
      letterSpacing: letterSpacing,
      color: color,
    );
  }

  static final TextTheme _textTheme =
      Typography.material2021().black.apply(fontFamily: fontFamily).copyWith(
            displayLarge: _heading(48, height: 1.08, letterSpacing: -1.2),
            displayMedium: _heading(40, height: 1.1, letterSpacing: -1),
            headlineLarge: _heading(32, letterSpacing: -0.8),
            headlineMedium: _heading(24, letterSpacing: -0.6),
            headlineSmall: _heading(20, letterSpacing: -0.4),
            titleLarge: _heading(20, letterSpacing: -0.3),
            titleMedium: const TextStyle(
              fontFamily: fontFamily,
              fontSize: 16,
              height: 1.35,
              fontWeight: FontWeight.w700,
              color: AppColors.headingColor,
            ),
            titleSmall: const TextStyle(
              fontFamily: fontFamily,
              fontSize: 14,
              height: 1.4,
              fontWeight: FontWeight.w700,
              color: AppColors.headingColor,
            ),
            bodyLarge: const TextStyle(
              fontFamily: fontFamily,
              fontSize: 16,
              height: 1.55,
              color: AppColors.bodyColor,
            ),
            bodyMedium: const TextStyle(
              fontFamily: fontFamily,
              fontSize: 14,
              height: 1.5,
              color: AppColors.bodyColor,
            ),
            bodySmall: const TextStyle(
              fontFamily: fontFamily,
              fontSize: 12,
              height: 1.45,
              color: AppColors.captionColor,
            ),
            labelLarge: const TextStyle(
              fontFamily: fontFamily,
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.headingColor,
            ),
            labelMedium: const TextStyle(
              fontFamily: fontFamily,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.bodyColor,
            ),
            labelSmall: const TextStyle(
              fontFamily: fontFamily,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.6,
              color: AppColors.captionColor,
            ),
          );

  static final ColorScheme _colorScheme = ColorScheme(
    brightness: Brightness.light,
    primary: AppColors.emerald,
    onPrimary: AppColors.ivory,
    primaryContainer: AppColors.emeraldSoft,
    onPrimaryContainer: AppColors.emeraldDark,
    secondary: AppColors.goldSoft,
    onSecondary: AppColors.emeraldDark,
    secondaryContainer: AppColors.goldSoft,
    onSecondaryContainer: AppColors.emerald,
    tertiary: AppColors.emeraldLight,
    onTertiary: AppColors.ivory,
    tertiaryContainer: AppColors.emeraldSoft,
    onTertiaryContainer: AppColors.emerald,
    error: AppColors.error,
    onError: Colors.white,
    errorContainer: AppColors.errorSoft,
    onErrorContainer: AppColors.error,
    surface: AppColors.surface,
    onSurface: AppColors.headingColor,
    surfaceContainerHighest: AppColors.ivory,
    onSurfaceVariant: AppColors.bodyColor,
    outline: AppColors.stone,
    outlineVariant: AppColors.stone,
    shadow: AppColors.shadowWarm.withValues(alpha: 0.12),
    scrim: AppColors.dark.withValues(alpha: 0.42),
    inverseSurface: AppColors.dark,
    onInverseSurface: AppColors.onDark,
    inversePrimary: AppColors.gold,
  );

  static final ThemeData appTHeme = ThemeData(
    useMaterial3: true,
    colorScheme: _colorScheme,
    primaryColor: AppColors.emerald,
    scaffoldBackgroundColor: AppColors.ivory,
    canvasColor: AppColors.ivory,
    cardColor: AppColors.surface,
    dividerColor: AppColors.stone,
    focusColor: AppColors.goldDeep,
    hoverColor: AppColors.goldSoft,
    fontFamily: fontFamily,
    textTheme: _textTheme,
    primaryTextTheme: _textTheme.apply(bodyColor: AppColors.ivory),
    visualDensity: VisualDensity.adaptivePlatformDensity,
    splashFactory: InkSparkle.splashFactory,
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.ivory,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleSpacing: AppSpacing.lg,
      toolbarHeight: 60,
      shape: const Border(bottom: BorderSide(color: AppColors.stone)),
      titleTextStyle:
          _heading(20, weight: FontWeight.w600, letterSpacing: -0.3),
      iconTheme: const IconThemeData(color: AppColors.emerald, size: 21),
      actionsIconTheme: const IconThemeData(color: AppColors.emerald),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.all(AppColors.emerald),
        foregroundColor: WidgetStateProperty.all(AppColors.ivory),
        padding: WidgetStateProperty.all(
          const EdgeInsets.symmetric(horizontal: AppSpacing.xl, vertical: 14),
        ),
        minimumSize: WidgetStateProperty.all(const Size.fromHeight(50)),
        shape: WidgetStateProperty.all(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
        ),
        overlayColor: WidgetStateProperty.all(
          AppColors.gold.withValues(alpha: 0.18),
        ),
        animationDuration: AppMotion.fast,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.emerald,
        foregroundColor: AppColors.ivory,
        elevation: 0,
        padding:
            const EdgeInsets.symmetric(horizontal: AppSpacing.xl, vertical: 14),
        minimumSize: const Size.fromHeight(50),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.emerald,
        side: const BorderSide(color: AppColors.goldHairline),
        padding:
            const EdgeInsets.symmetric(horizontal: AppSpacing.xl, vertical: 14),
        minimumSize: const Size.fromHeight(50),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.emeraldLight,
        padding:
            const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 8),
        minimumSize: const Size(0, 44),
        textStyle: const TextStyle(
          fontFamily: fontFamily,
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface,
      hintStyle: const TextStyle(color: AppColors.captionColor, fontSize: 14),
      labelStyle: const TextStyle(color: AppColors.bodyColor, fontSize: 14),
      floatingLabelStyle: const TextStyle(
        color: AppColors.goldDeep,
        fontWeight: FontWeight.w700,
      ),
      prefixIconColor: AppColors.bodyColor,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        borderSide: const BorderSide(color: AppColors.stone),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        borderSide: const BorderSide(color: AppColors.stone),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        borderSide: const BorderSide(color: AppColors.goldDeep, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        borderSide: const BorderSide(color: AppColors.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        borderSide: const BorderSide(color: AppColors.error, width: 1.5),
      ),
      errorStyle: const TextStyle(color: AppColors.error, fontSize: 12),
    ),
    cardTheme: CardThemeData(
      color: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: const BorderSide(color: AppColors.stone),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.emeraldSoft,
      selectedColor: AppColors.goldSoft,
      disabledColor: AppColors.ivory,
      showCheckmark: false,
      side: const BorderSide(color: AppColors.stone),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.pill)),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      labelStyle: const TextStyle(
        fontFamily: fontFamily,
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: AppColors.emerald,
      ),
    ),
    bottomNavigationBarTheme: BottomNavigationBarThemeData(
      backgroundColor: AppColors.surface,
      selectedItemColor: AppColors.emerald,
      unselectedItemColor: AppColors.captionColor,
      selectedLabelStyle: const TextStyle(fontWeight: FontWeight.w700),
      unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600),
      elevation: 0,
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: AppColors.emerald,
      unselectedLabelColor: AppColors.bodyColor,
      labelStyle: const TextStyle(
        fontFamily: fontFamily,
        fontSize: 14,
        fontWeight: FontWeight.w700,
      ),
      unselectedLabelStyle: const TextStyle(
        fontFamily: fontFamily,
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
      indicator: const UnderlineTabIndicator(
        borderSide: BorderSide(color: AppColors.gold, width: 2.5),
        insets: EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      ),
      dividerColor: AppColors.stone,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg)),
      titleTextStyle: _heading(22, height: 1.25),
      contentTextStyle: const TextStyle(
        fontFamily: fontFamily,
        fontSize: 14,
        height: 1.5,
        color: AppColors.bodyColor,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.dark,
      contentTextStyle: const TextStyle(
        fontFamily: fontFamily,
        fontSize: 14,
        color: AppColors.onDark,
      ),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm)),
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AppColors.emerald,
      linearTrackColor: AppColors.stone,
      linearMinHeight: 8,
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: AppColors.gold,
      foregroundColor: AppColors.dark,
      elevation: 2,
      shape: StadiumBorder(),
    ),
    dividerTheme: const DividerThemeData(
      color: AppColors.stone,
      space: 1,
      thickness: 1,
    ),
    listTileTheme: const ListTileThemeData(
      iconColor: AppColors.emerald,
      textColor: AppColors.headingColor,
      titleTextStyle: TextStyle(
        fontFamily: fontFamily,
        color: AppColors.headingColor,
        fontSize: 14,
        fontWeight: FontWeight.w700,
      ),
      subtitleTextStyle: TextStyle(
        fontFamily: fontFamily,
        color: AppColors.bodyColor,
        fontSize: 12,
      ),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: AppColors.dark,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      textStyle: const TextStyle(color: AppColors.onDark, fontSize: 12),
    ),
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: AppColors.emerald,
      selectionColor: AppColors.goldSoft,
      selectionHandleColor: AppColors.goldDeep,
    ),
  );
}
