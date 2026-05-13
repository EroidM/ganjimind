// lib/shared/theme/app_theme.dart
//
// DESIGN SYSTEM — Single source of truth for all visual tokens.
// All UI files must import this. Never hardcode colors or text styles.
//
// COLOR SEMANTICS:
//   income  → green   (#4CAF50 family)
//   expense → red     (#EF5350 family)
//   neutral → dark gray
//   accent  → deep teal/indigo

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

// ─────────────────────────────────────────────────────────────────────────────
// COLOUR TOKENS
// ─────────────────────────────────────────────────────────────────────────────

class AppColors {
  AppColors._();

  // Brand
  static const Color brand        = Color(0xFF1A6B5A); // Deep teal
  static const Color brandLight   = Color(0xFF2ECC9B); // Mint accent
  static const Color brandDark    = Color(0xFF0D4A3E);

  // Semantic — transaction types
  static const Color income       = Color(0xFF4CAF50); // Green
  static const Color incomeLight  = Color(0xFFE8F5E9);
  static const Color incomeDark   = Color(0xFF2E7D32);

  static const Color expense      = Color(0xFFEF5350); // Red
  static const Color expenseLight = Color(0xFFFFEBEE);
  static const Color expenseDark  = Color(0xFFC62828);

  // Neutrals (dark-first for a finance app)
  static const Color bg           = Color(0xFF0F1117); // App background
  static const Color surface      = Color(0xFF1A1D27); // Card surface
  static const Color surfaceHigh  = Color(0xFF252836); // Elevated card
  static const Color border       = Color(0xFF2E3146);
  static const Color divider      = Color(0xFF1E2130);

  // Text hierarchy
  static const Color textPrimary   = Color(0xFFF0F2F8);
  static const Color textSecondary = Color(0xFF9BA3BF);
  static const Color textMuted     = Color(0xFF5C6480);
  static const Color textOnBrand   = Color(0xFFFFFFFF);

  // Category palette (for ring chart slices)
  static const List<Color> categoryPalette = [
    Color(0xFF2ECC9B), // teal
    Color(0xFF7B61FF), // purple
    Color(0xFFFFA726), // amber
    Color(0xFF42A5F5), // blue
    Color(0xFFEF5350), // red
    Color(0xFFEC407A), // pink
    Color(0xFF26C6DA), // cyan
    Color(0xFFA5D6A7), // light green
  ];
}

// ─────────────────────────────────────────────────────────────────────────────
// SPACING
// ─────────────────────────────────────────────────────────────────────────────

class AppSpacing {
  AppSpacing._();
  static const double xs  = 4;
  static const double sm  = 8;
  static const double md  = 16;
  static const double lg  = 24;
  static const double xl  = 32;
  static const double xxl = 48;
}

// ─────────────────────────────────────────────────────────────────────────────
// RADIUS
// ─────────────────────────────────────────────────────────────────────────────

class AppRadius {
  AppRadius._();
  static const double sm  = 8;
  static const double md  = 12;
  static const double lg  = 16;
  static const double xl  = 24;
  static const double pill = 100;
}

// ─────────────────────────────────────────────────────────────────────────────
// TEXT STYLES
// ─────────────────────────────────────────────────────────────────────────────

class AppTextStyles {
  AppTextStyles._();

  static TextStyle get _base => GoogleFonts.inter(color: AppColors.textPrimary);

  static TextStyle get displayLarge  => _base.copyWith(fontSize: 32, fontWeight: FontWeight.w700, letterSpacing: -0.5);
  static TextStyle get displayMedium => _base.copyWith(fontSize: 26, fontWeight: FontWeight.w700, letterSpacing: -0.3);
  static TextStyle get headlineLarge => _base.copyWith(fontSize: 22, fontWeight: FontWeight.w600);
  static TextStyle get headlineMedium=> _base.copyWith(fontSize: 18, fontWeight: FontWeight.w600);
  static TextStyle get titleLarge    => _base.copyWith(fontSize: 16, fontWeight: FontWeight.w600);
  static TextStyle get titleMedium   => _base.copyWith(fontSize: 14, fontWeight: FontWeight.w600);
  static TextStyle get body          => _base.copyWith(fontSize: 14, fontWeight: FontWeight.w400, height: 1.5);
  static TextStyle get bodySmall     => _base.copyWith(fontSize: 12, fontWeight: FontWeight.w400, color: AppColors.textSecondary);
  static TextStyle get label         => _base.copyWith(fontSize: 11, fontWeight: FontWeight.w500, letterSpacing: 0.5, color: AppColors.textMuted);

  // Semantic convenience
  static TextStyle get amount        => _base.copyWith(fontSize: 28, fontWeight: FontWeight.w700, letterSpacing: -0.5, fontFeatures: [const FontFeature.tabularFigures()]);
  static TextStyle get amountSmall   => _base.copyWith(fontSize: 16, fontWeight: FontWeight.w600, fontFeatures: [const FontFeature.tabularFigures()]);
  static TextStyle get amountMuted   => _base.copyWith(fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.textSecondary, fontFeatures: [const FontFeature.tabularFigures()]);

  static TextStyle incomeAmount()  => amount.copyWith(color: AppColors.income);
  static TextStyle expenseAmount() => amount.copyWith(color: AppColors.expense);
}

// ─────────────────────────────────────────────────────────────────────────────
// THEME DATA
// ─────────────────────────────────────────────────────────────────────────────

class AppTheme {
  AppTheme._();

  static ThemeData get dark => ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: AppColors.bg,
    colorScheme: const ColorScheme.dark(
      primary:   AppColors.brand,
      secondary: AppColors.brandLight,
      surface:   AppColors.surface,
      error:     AppColors.expense,
      onPrimary: AppColors.textOnBrand,
      onSurface: AppColors.textPrimary,
    ),
    // Cards
    cardTheme: CardTheme(
      color: AppColors.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: const BorderSide(color: AppColors.border, width: 0.5),
      ),
      margin: EdgeInsets.zero,
    ),
    // Navigation bar
    // [BUG-7] labelBehavior explicit — default changed in Flutter 3.22+
    navigationBarTheme: NavigationBarThemeData(
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      backgroundColor: AppColors.surface,
      indicatorColor: AppColors.brand.withValues(alpha: 0.2),
      labelTextStyle: WidgetStateProperty.all(AppTextStyles.label),
      iconTheme: WidgetStateProperty.all(const IconThemeData(size: 22)),
    ),
    // FAB
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: AppColors.brand,
      foregroundColor: AppColors.textOnBrand,
      elevation: 4,
      shape: CircleBorder(),
    ),
    // Input decoration
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surfaceHigh,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: const BorderSide(color: AppColors.brand, width: 1.5),
      ),
      labelStyle: AppTextStyles.bodySmall,
      hintStyle: AppTextStyles.bodySmall,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    ),
    // Divider
    dividerTheme: const DividerThemeData(
      color: AppColors.divider,
      thickness: 0.5,
      space: 1,
    ),
    // Text
    textTheme: TextTheme(
      displayLarge:  AppTextStyles.displayLarge,
      displayMedium: AppTextStyles.displayMedium,
      headlineLarge: AppTextStyles.headlineLarge,
      headlineMedium:AppTextStyles.headlineMedium,
      titleLarge:    AppTextStyles.titleLarge,
      titleMedium:   AppTextStyles.titleMedium,
      bodyLarge:     AppTextStyles.body,
      bodySmall:     AppTextStyles.bodySmall,
      labelSmall:    AppTextStyles.label,
    ),
  );
}
