import 'package:flutter/material.dart';

import 'app_theme.dart';

/// Unified design system adapter for the Tasks and Projects sections,
/// strictly bound to the active Modulix [AppTheme] and [ModulixThemeExtension].
class TasksTheme {
  TasksTheme._();

  // ─── Backgrounds (Dynamic from active Modulix preset) ───────────────
  static Color get background => AppTheme.paperBackground;
  static Color get surface => AppTheme.cardBackground;
  static Color get surfaceElevated => AppTheme.cardBackground;

  // ─── Borders & Dividers ──────────────────────────────────────────
  static Color get divider => AppTheme.borderLight;
  static Color get border => AppTheme.borderLight;

  // ─── Typography Colors ───────────────────────────────────────────
  static Color get textPrimary => AppTheme.inkForeground;
  static Color get textSecondary => AppTheme.mutedText;
  static Color get textTertiary => AppTheme.mutedText.withValues(alpha: 0.7);

  // ─── Accent (Reactive to active Modulix theme palette) ───────────
  static Color get accent => AppTheme.accentPrimary;
  static Color get accentLight => AppTheme.accentPrimary.withValues(alpha: 0.15);
  static Color get accentMuted => AppTheme.accentPrimary.withValues(alpha: 0.4);

  // ─── Priority colours ─────────────────────────────────────────────
  static const Color priorityP1 = Color(0xFFEF4444);
  static const Color priorityP2 = Color(0xFFF97316);
  static const Color priorityP3 = Color(0xFF3B82F6);
  static const Color priorityP4 = Color(0xFF9CA3AF);

  // ─── Geometry (Authentic Modulix Squircles) ───────────────────────
  static const double radiusCard = 20.0;
  static const double radiusInput = 14.0;
  static const double radiusChip = 10.0;
  static const double radiusButton = 14.0;

  // ─── Spacing ─────────────────────────────────────────────────────
  static const double pagePadding = 20.0;
  static const double sectionSpacing = 24.0;

  // ─── Elevation / Shadows ─────────────────────────────────────────
  static List<BoxShadow> get cardShadow => [
        BoxShadow(
          color: Colors.black.withValues(alpha: AppTheme.current.isDark ? 0.20 : 0.035),
          offset: const Offset(0, 3),
          blurRadius: 12,
        ),
      ];

  static List<BoxShadow> get sheetShadow => [
        BoxShadow(
          color: Colors.black.withValues(alpha: AppTheme.current.isDark ? 0.35 : 0.08),
          offset: const Offset(0, -4),
          blurRadius: 20,
        ),
      ];

  // ─── TextStyles (Authentic Modulix Editorial Typography) ─────────
  static TextStyle get headlineLarge => AppTheme.headingStyle(
        fontSize: 26,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
      );

  static TextStyle get headlineMedium => AppTheme.headingStyle(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
      );

  static TextStyle get sectionLabel => TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: AppTheme.mutedText,
        letterSpacing: 0.6,
        height: 1.4,
      );

  static TextStyle get bodyMedium => TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w400,
        color: AppTheme.inkForeground,
        height: 1.5,
      );

  static TextStyle get bodySmall => TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w400,
        color: AppTheme.mutedText,
        height: 1.4,
      );

  static TextStyle get labelAccent => TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: AppTheme.accentPrimary,
        height: 1.4,
      );

  static TextStyle get metaChip => TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: AppTheme.mutedText,
        letterSpacing: 0.1,
        height: 1.3,
      );

  // ─── Dynamic ThemeData fallback for legacy subtrees ──────────────
  static ThemeData get themeData => ThemeData(
        useMaterial3: true,
        fontFamily: 'SF Pro Display',
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppTheme.accentPrimary,
          brightness: AppTheme.current.isDark ? Brightness.dark : Brightness.light,
          primary: AppTheme.accentPrimary,
          surface: AppTheme.cardBackground,
          onSurface: AppTheme.inkForeground,
          error: priorityP1,
        ),
        scaffoldBackgroundColor: AppTheme.paperBackground,
        dividerColor: AppTheme.borderLight,
        appBarTheme: AppBarTheme(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          iconTheme: IconThemeData(color: AppTheme.inkForeground),
          titleTextStyle: AppTheme.headingStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: AppTheme.cardBackground,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(radiusInput),
            borderSide: BorderSide(color: AppTheme.borderLight, width: 0.8),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(radiusInput),
            borderSide: BorderSide(color: AppTheme.borderLight, width: 0.8),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(radiusInput),
            borderSide: BorderSide(color: AppTheme.accentPrimary, width: 1.4),
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          hintStyle: TextStyle(fontSize: 14, color: AppTheme.mutedText),
        ),
      );

  // ─── Priority helpers ─────────────────────────────────────────────
  static Color priorityColor(int level) => switch (level) {
        1 => priorityP1,
        2 => priorityP2,
        3 => priorityP3,
        _ => priorityP4,
      };

  static String priorityLabel(int level) => switch (level) {
        1 => 'Urgent',
        2 => 'High',
        3 => 'Medium',
        _ => 'Low',
      };
}
