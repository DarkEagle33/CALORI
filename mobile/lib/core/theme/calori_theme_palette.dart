import 'package:flutter/material.dart';

import '../localization/app_localizations.dart';

/// The four independent Balanced Premium theme palettes for CALORI.
enum CaloriThemePalette {
  greenNatural('green_natural'),
  deepBlue('deep_blue'),
  amberWarm('amber_warm'),
  tealTurquoise('teal_turquoise');

  const CaloriThemePalette(this.storageKey);

  final String storageKey;

  static CaloriThemePalette fromStorageKey(String? key) {
    for (final palette in CaloriThemePalette.values) {
      if (palette.storageKey == key) {
        return palette;
      }
    }
    return CaloriThemePalette.amberWarm;
  }

  String localizedName(AppLocalizations l10n) {
    switch (this) {
      case CaloriThemePalette.greenNatural:
        return l10n.themeGreenNatural;
      case CaloriThemePalette.deepBlue:
        return l10n.themeDeepBlue;
      case CaloriThemePalette.amberWarm:
        return l10n.themeAmberWarm;
      case CaloriThemePalette.tealTurquoise:
        return l10n.themeTealTurquoise;
    }
  }
}

/// Kibo's character colors remain strictly constant across all application themes.
abstract final class KiboCharacterColors {
  /// Signature orange/red panda fur.
  static const Color furOrange = Color(0xFFE06324);

  /// Warm secondary fur highlight.
  static const Color furHighlight = Color(0xFFF28B45);

  /// Cream facial markings and snout.
  static const Color furCream = Color(0xFFFFF3E2);

  /// Deep chestnut-brown ears and nose.
  static const Color earDarkBrown = Color(0xFF3E2418);

  /// Forest-green athletic jersey/outfit.
  static const Color outfitForestGreen = Color(0xFF1E5631);

  /// Deep green sports headband.
  static const Color headbandGreen = Color(0xFF174928);

  /// Golden paw emblem on Kibo's headband.
  static const Color pawGold = Color(0xFFF2B705);
}

/// Complete color specification for a single CALORI theme palette.
@immutable
class CaloriPaletteSpec {
  const CaloriPaletteSpec({
    required this.palette,
    required this.primary,
    required this.onPrimary,
    required this.primaryContainer,
    required this.onPrimaryContainer,
    required this.secondary,
    required this.onSecondary,
    required this.secondaryContainer,
    required this.onSecondaryContainer,
    required this.tertiary,
    required this.scaffoldBackground,
    required this.cardSurface,
    required this.mutedSurface,
    required this.borderOutline,
    required this.textPrimary,
    required this.textSecondary,
  });

  final CaloriThemePalette palette;
  final Color primary;
  final Color onPrimary;
  final Color primaryContainer;
  final Color onPrimaryContainer;
  final Color secondary;
  final Color onSecondary;
  final Color secondaryContainer;
  final Color onSecondaryContainer;
  final Color tertiary;
  final Color scaffoldBackground;
  final Color cardSurface;
  final Color mutedSurface;
  final Color borderOutline;
  final Color textPrimary;
  final Color textSecondary;

  static const CaloriPaletteSpec amberWarm = CaloriPaletteSpec(
    palette: CaloriThemePalette.amberWarm,
    primary: Color(0xFFC8641E),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFFDEEE0),
    onPrimaryContainer: Color(0xFF4A2104),
    secondary: Color(0xFF9C5D26),
    onSecondary: Color(0xFFFFFFFF),
    secondaryContainer: Color(0xFFF8E8D6),
    onSecondaryContainer: Color(0xFF3A1F09),
    tertiary: Color(0xFF257A63),
    scaffoldBackground: Color(0xFFFAF7F2),
    cardSurface: Color(0xFFFFFFFF),
    mutedSurface: Color(0xFFF5EFE6),
    borderOutline: Color(0xFFEDE5D8),
    textPrimary: Color(0xFF1E1813),
    textSecondary: Color(0xFF6B5F53),
  );

  static const CaloriPaletteSpec greenNatural = CaloriPaletteSpec(
    palette: CaloriThemePalette.greenNatural,
    primary: Color(0xFF1F7A4C),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFD7F0E1),
    onPrimaryContainer: Color(0xFF0A361F),
    secondary: Color(0xFF4B7B5E),
    onSecondary: Color(0xFFFFFFFF),
    secondaryContainer: Color(0xFFE0EFE5),
    onSecondaryContainer: Color(0xFF173524),
    tertiary: Color(0xFFC97A2B),
    scaffoldBackground: Color(0xFFF7FAF7),
    cardSurface: Color(0xFFFFFFFF),
    mutedSurface: Color(0xFFEEF5F0),
    borderOutline: Color(0xFFD8E5DC),
    textPrimary: Color(0xFF18241D),
    textSecondary: Color(0xFF52665A),
  );

  static const CaloriPaletteSpec deepBlue = CaloriPaletteSpec(
    palette: CaloriThemePalette.deepBlue,
    primary: Color(0xFF1E4E8C),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFD8E6FA),
    onPrimaryContainer: Color(0xFF0B2548),
    secondary: Color(0xFF3E6799),
    onSecondary: Color(0xFFFFFFFF),
    secondaryContainer: Color(0xFFE2ECF8),
    onSecondaryContainer: Color(0xFF162E4D),
    tertiary: Color(0xFFD4882A),
    scaffoldBackground: Color(0xFFF7F9FC),
    cardSurface: Color(0xFFFFFFFF),
    mutedSurface: Color(0xFFEEF3FA),
    borderOutline: Color(0xFFD7E2EF),
    textPrimary: Color(0xFF17202E),
    textSecondary: Color(0xFF536278),
  );

  static const CaloriPaletteSpec tealTurquoise = CaloriPaletteSpec(
    palette: CaloriThemePalette.tealTurquoise,
    primary: Color(0xFF0F766E),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFD2F1EE),
    onPrimaryContainer: Color(0xFF063733),
    secondary: Color(0xFF287D78),
    onSecondary: Color(0xFFFFFFFF),
    secondaryContainer: Color(0xFFDDF3F1),
    onSecondaryContainer: Color(0xFF0F3835),
    tertiary: Color(0xFFD97724),
    scaffoldBackground: Color(0xFFF6FAF9),
    cardSurface: Color(0xFFFFFFFF),
    mutedSurface: Color(0xFFECF5F4),
    borderOutline: Color(0xFFD4E6E4),
    textPrimary: Color(0xFF152423),
    textSecondary: Color(0xFF4F6664),
  );

  static CaloriPaletteSpec of(CaloriThemePalette palette) {
    switch (palette) {
      case CaloriThemePalette.greenNatural:
        return greenNatural;
      case CaloriThemePalette.deepBlue:
        return deepBlue;
      case CaloriThemePalette.amberWarm:
        return amberWarm;
      case CaloriThemePalette.tealTurquoise:
        return tealTurquoise;
    }
  }
}

/// Semantic theme extension providing surface tokens and Kibo's fixed palette.
@immutable
class CaloriThemeTokens extends ThemeExtension<CaloriThemeTokens> {
  const CaloriThemeTokens({
    required this.palette,
    required this.cardSurface,
    required this.mutedSurface,
    required this.borderOutline,
    required this.softShadow,
    required this.macroProtein,
    required this.macroCarbs,
    required this.macroFat,
    required this.hydrationAccent,
    required this.kiboFurOrange,
    required this.kiboOutfitGreen,
    required this.kiboHeadbandGreen,
    required this.kiboPawGold,
  });

  factory CaloriThemeTokens.fromSpec(CaloriPaletteSpec spec) {
    return CaloriThemeTokens(
      palette: spec.palette,
      cardSurface: spec.cardSurface,
      mutedSurface: spec.mutedSurface,
      borderOutline: spec.borderOutline,
      softShadow: spec.textPrimary.withValues(alpha: 0.045),
      macroProtein: spec.primary,
      macroCarbs: spec.tertiary,
      macroFat: const Color(0xFFD4921E),
      hydrationAccent: const Color(0xFF0284C7),
      kiboFurOrange: KiboCharacterColors.furOrange,
      kiboOutfitGreen: KiboCharacterColors.outfitForestGreen,
      kiboHeadbandGreen: KiboCharacterColors.headbandGreen,
      kiboPawGold: KiboCharacterColors.pawGold,
    );
  }

  final CaloriThemePalette palette;
  final Color cardSurface;
  final Color mutedSurface;
  final Color borderOutline;
  final Color softShadow;
  final Color macroProtein;
  final Color macroCarbs;
  final Color macroFat;
  final Color hydrationAccent;

  // Theme-independent Kibo companion colors
  final Color kiboFurOrange;
  final Color kiboOutfitGreen;
  final Color kiboHeadbandGreen;
  final Color kiboPawGold;

  @override
  CaloriThemeTokens copyWith({
    CaloriThemePalette? palette,
    Color? cardSurface,
    Color? mutedSurface,
    Color? borderOutline,
    Color? softShadow,
    Color? macroProtein,
    Color? macroCarbs,
    Color? macroFat,
    Color? hydrationAccent,
    Color? kiboFurOrange,
    Color? kiboOutfitGreen,
    Color? kiboHeadbandGreen,
    Color? kiboPawGold,
  }) {
    return CaloriThemeTokens(
      palette: palette ?? this.palette,
      cardSurface: cardSurface ?? this.cardSurface,
      mutedSurface: mutedSurface ?? this.mutedSurface,
      borderOutline: borderOutline ?? this.borderOutline,
      softShadow: softShadow ?? this.softShadow,
      macroProtein: macroProtein ?? this.macroProtein,
      macroCarbs: macroCarbs ?? this.macroCarbs,
      macroFat: macroFat ?? this.macroFat,
      hydrationAccent: hydrationAccent ?? this.hydrationAccent,
      kiboFurOrange: kiboFurOrange ?? this.kiboFurOrange,
      kiboOutfitGreen: kiboOutfitGreen ?? this.kiboOutfitGreen,
      kiboHeadbandGreen: kiboHeadbandGreen ?? this.kiboHeadbandGreen,
      kiboPawGold: kiboPawGold ?? this.kiboPawGold,
    );
  }

  @override
  CaloriThemeTokens lerp(ThemeExtension<CaloriThemeTokens>? other, double t) {
    if (other is! CaloriThemeTokens) {
      return this;
    }
    return CaloriThemeTokens(
      palette: t < 0.5 ? palette : other.palette,
      cardSurface: Color.lerp(cardSurface, other.cardSurface, t)!,
      mutedSurface: Color.lerp(mutedSurface, other.mutedSurface, t)!,
      borderOutline: Color.lerp(borderOutline, other.borderOutline, t)!,
      softShadow: Color.lerp(softShadow, other.softShadow, t)!,
      macroProtein: Color.lerp(macroProtein, other.macroProtein, t)!,
      macroCarbs: Color.lerp(macroCarbs, other.macroCarbs, t)!,
      macroFat: Color.lerp(macroFat, other.macroFat, t)!,
      hydrationAccent: Color.lerp(hydrationAccent, other.hydrationAccent, t)!,
      // Kibo's character colors never change across theme transitions
      kiboFurOrange: KiboCharacterColors.furOrange,
      kiboOutfitGreen: KiboCharacterColors.outfitForestGreen,
      kiboHeadbandGreen: KiboCharacterColors.headbandGreen,
      kiboPawGold: KiboCharacterColors.pawGold,
    );
  }
}
