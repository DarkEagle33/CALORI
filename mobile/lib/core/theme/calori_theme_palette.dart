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

  static const CaloriPaletteSpec amberWarmDark = CaloriPaletteSpec(
    palette: CaloriThemePalette.amberWarm,
    primary: Color(0xFFF28B45),
    onPrimary: Color(0xFF1A0D04),
    primaryContainer: Color(0xFF3A1E0C),
    onPrimaryContainer: Color(0xFFFDEEE0),
    secondary: Color(0xFFE06324),
    onSecondary: Color(0xFFFFFFFF),
    secondaryContainer: Color(0xFF2E1B10),
    onSecondaryContainer: Color(0xFFF8E8D6),
    tertiary: Color(0xFF34D399),
    scaffoldBackground: Color(0xFF0B0A09),
    cardSurface: Color(0xFF151311),
    mutedSurface: Color(0xFF1E1B18),
    borderOutline: Color(0xFF2C2722),
    textPrimary: Color(0xFFFAF7F2),
    textSecondary: Color(0xFFB2A89E),
  );

  static const CaloriPaletteSpec greenNaturalDark = CaloriPaletteSpec(
    palette: CaloriThemePalette.greenNatural,
    primary: Color(0xFF34D399),
    onPrimary: Color(0xFF042617),
    primaryContainer: Color(0xFF103324),
    onPrimaryContainer: Color(0xFFD7F0E1),
    secondary: Color(0xFF10B981),
    onSecondary: Color(0xFF042617),
    secondaryContainer: Color(0xFF142A20),
    onSecondaryContainer: Color(0xFFE0EFE5),
    tertiary: Color(0xFFF28B45),
    scaffoldBackground: Color(0xFF0A0D0B),
    cardSurface: Color(0xFF121814),
    mutedSurface: Color(0xFF1A231D),
    borderOutline: Color(0xFF26342B),
    textPrimary: Color(0xFFF3FAF5),
    textSecondary: Color(0xFFA2B5A9),
  );

  static const CaloriPaletteSpec deepBlueDark = CaloriPaletteSpec(
    palette: CaloriThemePalette.deepBlue,
    primary: Color(0xFF60A5FA),
    onPrimary: Color(0xFF071B36),
    primaryContainer: Color(0xFF122645),
    onPrimaryContainer: Color(0xFFD8E6FA),
    secondary: Color(0xFF3B82F6),
    onSecondary: Color(0xFFFFFFFF),
    secondaryContainer: Color(0xFF152236),
    onSecondaryContainer: Color(0xFFE2ECF8),
    tertiary: Color(0xFFF28B45),
    scaffoldBackground: Color(0xFF0A0C10),
    cardSurface: Color(0xFF12161E),
    mutedSurface: Color(0xFF1A212D),
    borderOutline: Color(0xFF273142),
    textPrimary: Color(0xFFF4F7FC),
    textSecondary: Color(0xFFA3B0C4),
  );

  static const CaloriPaletteSpec tealTurquoiseDark = CaloriPaletteSpec(
    palette: CaloriThemePalette.tealTurquoise,
    primary: Color(0xFF2DD4BF),
    onPrimary: Color(0xFF042622),
    primaryContainer: Color(0xFF0F322F),
    onPrimaryContainer: Color(0xFFD2F1EE),
    secondary: Color(0xFF14B8A6),
    onSecondary: Color(0xFF042622),
    secondaryContainer: Color(0xFF132927),
    onSecondaryContainer: Color(0xFFDDF3F1),
    tertiary: Color(0xFFF28B45),
    scaffoldBackground: Color(0xFF090D0D),
    cardSurface: Color(0xFF111818),
    mutedSurface: Color(0xFF192424),
    borderOutline: Color(0xFF253535),
    textPrimary: Color(0xFFF2FAFA),
    textSecondary: Color(0xFFA0B5B4),
  );

  static CaloriPaletteSpec of(
    CaloriThemePalette palette, {
    Brightness brightness = Brightness.light,
  }) {
    if (brightness == Brightness.dark) {
      switch (palette) {
        case CaloriThemePalette.greenNatural:
          return greenNaturalDark;
        case CaloriThemePalette.deepBlue:
          return deepBlueDark;
        case CaloriThemePalette.amberWarm:
          return amberWarmDark;
        case CaloriThemePalette.tealTurquoise:
          return tealTurquoiseDark;
      }
    }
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

  factory CaloriThemeTokens.fromSpec(
    CaloriPaletteSpec spec, {
    Brightness brightness = Brightness.light,
  }) {
    final isDark = brightness == Brightness.dark;
    return CaloriThemeTokens(
      palette: spec.palette,
      cardSurface: spec.cardSurface,
      mutedSurface: spec.mutedSurface,
      borderOutline: spec.borderOutline,
      softShadow: isDark
          ? Colors.black.withValues(alpha: 0.36)
          : spec.textPrimary.withValues(alpha: 0.045),
      macroProtein: spec.primary,
      macroCarbs: spec.tertiary,
      macroFat: isDark ? const Color(0xFFF2B705) : const Color(0xFFD4921E),
      hydrationAccent: isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7),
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
