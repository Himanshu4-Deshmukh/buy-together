import 'package:flutter/material.dart';

/// Single source of truth for the BuyTogether visual language.
///
/// All colours used by the app are defined here. Widgets should reference
/// these semantic tokens rather than raw [Color] values so the whole product
/// can be re-themed from this file.
class AppColors {
  // Brand ---------------------------------------------------------------
  static const Color emerald = Color(0xFF0F3D2E);
  static const Color emeraldLight = Color(0xFF1F5C45);
  static const Color emeraldDark = Color(0xFF0A2A20);
  static const Color gold = Color(0xFFC9A24D);
  static const Color goldDeep = Color(0xFFB38B35);
  static const Color goldSoft = Color(0xFFF3E9D2);
  static const Color goldPale = Color(0xFFE8DCC0);

  // Surfaces and neutrals ------------------------------------------------
  static const Color ivory = Color(0xFFFAF7F2);
  static const Color sand = Color(0xFFF1E9DB);
  static const Color surface = Colors.white;
  static const Color dark = Color(0xFF161513);

  // Text -----------------------------------------------------------------
  static const Color headingColor = Color(0xFF1C1C1C);
  static const Color bodyColor = Color(0xFF5F5B54);
  static const Color captionColor = Color(0xFF8C877E);
  static const Color onDark = Color(0xFFF7F3EA);

  // Lines ----------------------------------------------------------------
  static const Color stone = Color(0xFFE7E1D6);
  static const Color goldHairline = Color(0xFFDFC98F);

  // Status ---------------------------------------------------------------
  static const Color success = Color(0xFF2E7D4F);
  static const Color warning = Color(0xFFD98E04);
  static const Color error = Color(0xFFB3382C);
  static const Color emeraldSoft = Color(0xFFE5EEE8);
  static const Color successSoft = Color(0xFFE7F2EB);
  static const Color warningSoft = Color(0xFFFBF1DE);
  static const Color errorSoft = Color(0xFFF8EAE7);

  // Primary ---------------------------------------------------------------
  static const Color primaryGreenColor = Color(0xFF1F5C45);

  // Depth ----------------------------------------------------------------
  /// Warm-tinted shadow base; apply an alpha at the call site.
  static const Color shadowWarm = Color(0xFF1C140A);
}
