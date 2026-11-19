import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:ecom/app_colors.dart';
import 'package:ecom/ui/design_system.dart';

class AppTheme {
  static const String fontFamily = 'Plus Jakarta Sans';

  static final TextTheme _textTheme =
      Typography.material2021().black.apply(fontFamily: fontFamily).copyWith(
    displayLarge: GoogleFonts.plusJakartaSans(
      fontSize: 34,
      height: 1.12,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.8,
      color: AppColors.textColor,
    ),
    headlineLarge: GoogleFonts.plusJakartaSans(
      fontSize: 27,
      height: 1.15,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.6,
      color: AppColors.textColor,
    ),
    headlineMedium: GoogleFonts.plusJakartaSans(
      fontSize: 22,
      height: 1.2,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.4,
      color: AppColors.textColor,
    ),
    titleLarge: GoogleFonts.plusJakartaSans(
      fontSize: 18,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.2,
      color: AppColors.textColor,
    ),
    titleMedium: GoogleFonts.plusJakartaSans(
      fontSize: 15,
      fontWeight: FontWeight.w700,
      color: AppColors.textColor,
    ),
    bodyLarge: GoogleFonts.plusJakartaSans(
      fontSize: 15,
      height: 1.5,
      color: AppColors.textColor,
    ),
    bodyMedium: GoogleFonts.plusJakartaSans(
      fontSize: 13.5,
      height: 1.45,
      color: AppColors.textColor,
    ),
    bodySmall: GoogleFonts.plusJakartaSans(
      fontSize: 12,
      height: 1.4,
      color: AppColors.mutedTextColor,
    ),
    labelLarge: GoogleFonts.plusJakartaSans(
      fontSize: 14,
      fontWeight: FontWeight.w700,
      color: AppColors.textColor,
    ),
    labelMedium: GoogleFonts.plusJakartaSans(
      fontSize: 12,
      fontWeight: FontWeight.w700,
      color: AppColors.mutedTextColor,
    ),
  );

  static final ColorScheme _colorScheme = ColorScheme(
    brightness: Brightness.light,
    primary: AppColors.navyColor,
    onPrimary: Colors.white,
    primaryContainer: AppColors.navySoft,
    onPrimaryContainer: AppColors.navyColor,
    secondary: AppColors.royalBlueColor,
    onSecondary: Colors.white,
    secondaryContainer: AppColors.royalSoft,
    onSecondaryContainer: AppColors.royalBlueColor,
    tertiary: AppColors.tealAccent,
    onTertiary: Colors.white,
    tertiaryContainer: AppColors.tealSoft,
    onTertiaryContainer: AppColors.tealAccent,
    error: AppColors.errorColor,
    onError: Colors.white,
    errorContainer: AppColors.errorSoft,
    onErrorContainer: AppColors.errorColor,
    surface: AppColors.surface,
    onSurface: AppColors.textColor,
    surfaceContainerHighest: AppColors.canvasColor,
    onSurfaceVariant: AppColors.mutedTextColor,
    outline: AppColors.borderColor,
    outlineVariant: AppColors.borderColor,
    shadow: AppColors.navyColor.withValues(alpha: 0.16),
    scrim: AppColors.navyColor.withValues(alpha: 0.35),
    inverseSurface: AppColors.navyColor,
    onInverseSurface: Colors.white,
    inversePrimary: AppColors.royalBlueColor,
  );

  static final ThemeData appTHeme = ThemeData(
    useMaterial3: true,
    colorScheme: _colorScheme,
    primaryColor: AppColors.navyColor,
    scaffoldBackgroundColor: AppColors.canvasColor,
    canvasColor: AppColors.canvasColor,
    cardColor: AppColors.surface,
    dividerColor: AppColors.borderColor,
    fontFamily: fontFamily,
    textTheme: _textTheme,
    primaryTextTheme: _textTheme.apply(bodyColor: Colors.white),
    visualDensity: VisualDensity.adaptivePlatformDensity,
    splashFactory: InkSparkle.splashFactory,
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.canvasColor,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleSpacing: 16,
      titleTextStyle: GoogleFonts.plusJakartaSans(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: AppColors.navyColor,
      ),
      iconTheme: const IconThemeData(color: AppColors.navyColor, size: 21),
      actionsIconTheme: const IconThemeData(color: AppColors.navyColor),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.all(AppColors.navyColor),
        foregroundColor: WidgetStateProperty.all(Colors.white),
        padding: WidgetStateProperty.all(
          const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 14),
        ),
        minimumSize: WidgetStateProperty.all(const Size.fromHeight(50)),
        shape: WidgetStateProperty.all(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        animationDuration: const Duration(milliseconds: 180),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.navyColor,
        foregroundColor: Colors.white,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        minimumSize: const Size.fromHeight(50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.navyColor,
        side: const BorderSide(color: AppColors.borderColor),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        minimumSize: const Size.fromHeight(50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.royalBlueColor,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        textStyle: GoogleFonts.plusJakartaSans(
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface,
      hintStyle: const TextStyle(color: AppColors.mutedTextColor, fontSize: 13),
      labelStyle: const TextStyle(color: AppColors.mutedTextColor, fontSize: 13),
      floatingLabelStyle: const TextStyle(
        color: AppColors.royalBlueColor,
        fontWeight: FontWeight.w700,
      ),
      prefixIconColor: AppColors.mutedTextColor,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.borderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.royalBlueColor, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.errorColor),
      ),
    ),
    cardTheme: CardThemeData(
      color: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppColors.borderColor),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.navySoft,
      selectedColor: AppColors.royalSoft,
      disabledColor: AppColors.canvasColor,
      showCheckmark: false,
      side: BorderSide.none,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      labelStyle: GoogleFonts.plusJakartaSans(
        fontSize: 11.5,
        fontWeight: FontWeight.w700,
        color: AppColors.navyColor,
      ),
    ),
    bottomNavigationBarTheme: BottomNavigationBarThemeData(
      backgroundColor: AppColors.surface,
      selectedItemColor: AppColors.navyColor,
      unselectedItemColor: AppColors.mutedTextColor,
      selectedLabelStyle: const TextStyle(fontWeight: FontWeight.w700),
      unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600),
      elevation: 0,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      titleTextStyle: GoogleFonts.plusJakartaSans(
        fontSize: 19,
        fontWeight: FontWeight.w800,
        color: AppColors.textColor,
      ),
      contentTextStyle: GoogleFonts.plusJakartaSans(
        fontSize: 14,
        height: 1.45,
        color: AppColors.mutedTextColor,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.navyColor,
      contentTextStyle: GoogleFonts.plusJakartaSans(
        fontSize: 13,
        color: Colors.white,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AppColors.royalBlueColor,
      linearTrackColor: AppColors.borderColor,
      linearMinHeight: 8,
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: AppColors.navyColor,
      foregroundColor: Colors.white,
      elevation: 4,
      shape: StadiumBorder(),
    ),
    dividerTheme: const DividerThemeData(
      color: AppColors.borderColor,
      space: 1,
      thickness: 1,
    ),
    listTileTheme: const ListTileThemeData(
      iconColor: AppColors.navyColor,
      textColor: AppColors.textColor,
      titleTextStyle: TextStyle(
        color: AppColors.textColor,
        fontSize: 14,
        fontWeight: FontWeight.w700,
      ),
      subtitleTextStyle: TextStyle(
        color: AppColors.mutedTextColor,
        fontSize: 12,
      ),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: AppColors.navyColor,
        borderRadius: BorderRadius.circular(8),
      ),
      textStyle: const TextStyle(color: Colors.white, fontSize: 11),
    ),
  );
}
