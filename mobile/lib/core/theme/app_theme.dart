import 'package:flutter/material.dart';

import 'calori_theme_palette.dart';

/// Centralized Balanced Premium theme factory for CALORI.
///
/// All four palettes share identical component layouts, card radii, and
/// typography so switching themes modifies colors only, never structure.
abstract final class AppTheme {
  static const CaloriThemePalette defaultPalette = CaloriThemePalette.amberWarm;

  /// Default light theme (Amber Warm Premium).
  static ThemeData get lightTheme => buildTheme(defaultPalette);

  /// Build a complete [ThemeData] for any of the four approved palettes.
  static ThemeData buildTheme(CaloriThemePalette palette) {
    final spec = CaloriPaletteSpec.of(palette);
    final tokens = CaloriThemeTokens.fromSpec(spec);

    final colorScheme = ColorScheme(
      brightness: Brightness.light,
      primary: spec.primary,
      onPrimary: spec.onPrimary,
      primaryContainer: spec.primaryContainer,
      onPrimaryContainer: spec.onPrimaryContainer,
      secondary: spec.secondary,
      onSecondary: spec.onSecondary,
      secondaryContainer: spec.secondaryContainer,
      onSecondaryContainer: spec.onSecondaryContainer,
      tertiary: spec.tertiary,
      onTertiary: Colors.white,
      error: const Color(0xFFB42318),
      onError: Colors.white,
      surface: spec.cardSurface,
      onSurface: spec.textPrimary,
      onSurfaceVariant: spec.textSecondary,
      outline: spec.borderOutline,
      outlineVariant: spec.borderOutline.withValues(alpha: 0.65),
      surfaceContainerHighest: spec.mutedSurface,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: spec.scaffoldBackground,
      extensions: <ThemeExtension<dynamic>>[tokens],
      appBarTheme: AppBarTheme(
        backgroundColor: spec.scaffoldBackground,
        foregroundColor: spec.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: spec.textPrimary,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: spec.cardSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: spec.borderOutline, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: spec.mutedSurface.withValues(alpha: 0.55),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: spec.borderOutline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: spec.borderOutline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: spec.primary, width: 1.5),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: spec.primary,
          side: BorderSide(color: spec.borderOutline, width: 1.2),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: spec.cardSurface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: spec.primaryContainer,
        height: 68,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return IconThemeData(color: spec.primary, size: 24);
          }
          return IconThemeData(color: spec.textSecondary, size: 22);
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final isSelected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11.5,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected ? spec.primary : spec.textSecondary,
          );
        }),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: spec.primary,
          foregroundColor: spec.onPrimary,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: spec.mutedSurface,
        selectedColor: spec.primaryContainer,
        side: BorderSide(color: spec.borderOutline),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        labelStyle: TextStyle(
          color: spec.textPrimary,
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: spec.borderOutline,
        thickness: 1,
        space: 1,
      ),
    );
  }
}
