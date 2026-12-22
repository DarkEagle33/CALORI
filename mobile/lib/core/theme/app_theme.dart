import 'package:flutter/material.dart';

import 'calori_theme_palette.dart';

/// Centralized Obsidian Ember Studio theme factory for CALORI.
///
/// All four palettes share identical component layouts, card radii, and
/// tabular typography across both Alabaster Light and Obsidian Dark modes.
abstract final class AppTheme {
  static const CaloriThemePalette defaultPalette = CaloriThemePalette.amberWarm;

  /// Default light theme (Alabaster Amber Warm).
  static ThemeData get lightTheme => buildTheme(defaultPalette);

  /// Default dark theme (Obsidian Ember Studio).
  static ThemeData get darkTheme => buildDarkTheme(defaultPalette);

  /// Build a complete Obsidian Dark [ThemeData] for any of the four palettes.
  static ThemeData buildDarkTheme(CaloriThemePalette palette) =>
      buildTheme(palette, brightness: Brightness.dark);

  /// Build a complete [ThemeData] for any of the four approved palettes in
  /// either [Brightness.light] or [Brightness.dark].
  static ThemeData buildTheme(
    CaloriThemePalette palette, {
    Brightness brightness = Brightness.light,
  }) {
    final isDark = brightness == Brightness.dark;
    final spec = CaloriPaletteSpec.of(palette, brightness: brightness);
    final tokens = CaloriThemeTokens.fromSpec(spec, brightness: brightness);

    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: spec.primary,
      onPrimary: spec.onPrimary,
      primaryContainer: spec.primaryContainer,
      onPrimaryContainer: spec.onPrimaryContainer,
      secondary: spec.secondary,
      onSecondary: spec.onSecondary,
      secondaryContainer: spec.secondaryContainer,
      onSecondaryContainer: spec.onSecondaryContainer,
      tertiary: spec.tertiary,
      onTertiary: isDark ? const Color(0xFF042617) : Colors.white,
      error: isDark ? const Color(0xFFF87171) : const Color(0xFFB42318),
      onError: isDark ? const Color(0xFF2B0707) : Colors.white,
      surface: spec.cardSurface,
      onSurface: spec.textPrimary,
      onSurfaceVariant: spec.textSecondary,
      outline: spec.borderOutline,
      outlineVariant: spec.borderOutline.withValues(alpha: isDark ? 0.8 : 0.65),
      surfaceContainerHighest: spec.mutedSurface,
    );

    final baseTextTheme = (isDark
            ? ThemeData.dark(useMaterial3: true).textTheme
            : ThemeData.light(useMaterial3: true).textTheme)
        .apply(
      bodyColor: spec.textPrimary,
      displayColor: spec.textPrimary,
    );

    const tabularFeatures = <FontFeature>[FontFeature.tabularFigures()];
    final refinedTextTheme = baseTextTheme.copyWith(
      displaySmall: baseTextTheme.displaySmall?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -0.8,
        fontFeatures: tabularFeatures,
      ),
      headlineMedium: baseTextTheme.headlineMedium?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -0.6,
        fontFeatures: tabularFeatures,
      ),
      headlineSmall: baseTextTheme.headlineSmall?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -0.4,
        fontFeatures: tabularFeatures,
      ),
      titleLarge: baseTextTheme.titleLarge?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -0.35,
        fontFeatures: tabularFeatures,
      ),
      titleMedium: baseTextTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
        fontFeatures: tabularFeatures,
      ),
      titleSmall: baseTextTheme.titleSmall?.copyWith(
        fontWeight: FontWeight.w700,
        fontFeatures: tabularFeatures,
      ),
      labelLarge: baseTextTheme.labelLarge?.copyWith(
        fontWeight: FontWeight.w700,
        fontFeatures: tabularFeatures,
      ),
      labelMedium: baseTextTheme.labelMedium?.copyWith(
        fontWeight: FontWeight.w600,
        fontFeatures: tabularFeatures,
      ),
      labelSmall: baseTextTheme.labelSmall?.copyWith(
        fontWeight: FontWeight.w600,
        fontFeatures: tabularFeatures,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: spec.scaffoldBackground,
      textTheme: refinedTextTheme,
      extensions: <ThemeExtension<dynamic>>[tokens],
      appBarTheme: AppBarTheme(
        backgroundColor: spec.scaffoldBackground,
        foregroundColor: spec.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: spec.textPrimary,
          fontSize: 20,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.4,
        ),
      ),
      cardTheme: CardThemeData(
        color: spec.cardSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: spec.borderOutline, width: 1),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: spec.cardSurface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: spec.cardSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: spec.borderOutline, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: spec.mutedSurface.withValues(alpha: isDark ? 0.9 : 0.65),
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
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        indicatorColor: spec.primaryContainer,
        indicatorShape: const StadiumBorder(),
        height: 66,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return IconThemeData(color: spec.primary, size: 23);
          }
          return IconThemeData(color: spec.textSecondary, size: 22);
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final isSelected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11.5,
            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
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
            fontWeight: FontWeight.w700,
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
