// lib/theme/app_theme.dart
// ─────────────────────────────────────────────────────────────
// Dark theme matching the original design system from §5.4

import 'package:flutter/material.dart';
import '../models/obstacle.dart';

class AppColors {
  // Background layers
  static const background     = Color(0xFF0A0A0F);
  static const surface        = Color(0xFF13131A);
  static const card           = Color(0xFF1C1C28);
  static const cardBorder     = Color(0xFF2A2A3A);

  // Text
  static const textPrimary    = Color(0xFFF0F0FF);
  static const textSecondary  = Color(0xFF8888AA);
  static const textMuted      = Color(0xFF55556A);

  // Severity colors (matches documentation tokens)
  static const danger         = Color(0xFFFF4455);   // high
  static const caution        = Color(0xFFFFAA00);   // medium
  static const safe           = Color(0xFF22DD88);   // low
  static const unknown        = Color(0xFF6666AA);

  // Brand accent
  static const primary        = Color(0xFF6C8EFF);
  static const primaryDark    = Color(0xFF3A5BCC);
}

Color severityColor(Severity s) {
  switch (s) {
    case Severity.high:    return AppColors.danger;
    case Severity.medium:  return AppColors.caution;
    case Severity.low:     return AppColors.safe;
    case Severity.unknown: return AppColors.unknown;
  }
}

Color severityBackground(Severity s) {
  switch (s) {
    case Severity.high:    return const Color(0xFF2A0A0E);
    case Severity.medium:  return const Color(0xFF2A1A00);
    case Severity.low:     return const Color(0xFF0A2A1A);
    case Severity.unknown: return const Color(0xFF15152A);
  }
}

ThemeData buildAppTheme() {
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: AppColors.background,
    colorScheme: const ColorScheme.dark(
      surface:   AppColors.surface,
      primary:   AppColors.primary,
      secondary: AppColors.safe,
      error:     AppColors.danger,
    ),
    textTheme: const TextTheme(
      displayLarge:  TextStyle(fontFamily: 'monospace', color: AppColors.textPrimary,   fontSize: 56, fontWeight: FontWeight.w700, letterSpacing: -2),
      displayMedium: TextStyle(color: AppColors.textPrimary,   fontSize: 32, fontWeight: FontWeight.w600),
      titleLarge:    TextStyle(color: AppColors.textPrimary,   fontSize: 20, fontWeight: FontWeight.w600),
      titleMedium:   TextStyle(color: AppColors.textPrimary,   fontSize: 16, fontWeight: FontWeight.w500),
      bodyLarge:     TextStyle(color: AppColors.textPrimary,   fontSize: 16),
      bodyMedium:    TextStyle(color: AppColors.textSecondary, fontSize: 14),
      bodySmall:     TextStyle(color: AppColors.textMuted,     fontSize: 12),
      labelLarge:    TextStyle(color: AppColors.textPrimary,   fontSize: 14, fontWeight: FontWeight.w600, letterSpacing: 1.2),
    ),
    cardTheme: CardThemeData(
      color: AppColors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.cardBorder, width: 1),
      ),
      elevation: 0,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor:  AppColors.background,
      foregroundColor:  AppColors.textPrimary,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: AppColors.textPrimary,
        fontSize: 20,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
      ),
    ),
    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      backgroundColor:      AppColors.surface,
      selectedItemColor:    AppColors.primary,
      unselectedItemColor:  AppColors.textMuted,
      showUnselectedLabels: true,
      type: BottomNavigationBarType.fixed,
      elevation: 0,
    ),
    dividerColor: AppColors.cardBorder,
  );
}
