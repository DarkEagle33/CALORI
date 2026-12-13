import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants/app_constants.dart';
import '../core/localization/app_localizations.dart';
import '../core/routing/app_router.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/theme_persistence.dart';
import '../features/profile/application/profile_settings_controller.dart';

/// Root locale state provider (defaults to English, supports Turkish and English).
final appLocaleProvider = StateProvider<Locale?>((ref) => null);

/// Root application widget configured with Riverpod, 4-palette theme switching, and TR/EN localization.
class CaloriApp extends ConsumerWidget {
  const CaloriApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Ensure persisted language and Kibo settings are restored on startup.
    ref.watch(profileSettingsControllerProvider);
    final selectedLocale = ref.watch(appLocaleProvider);
    final selectedPalette = ref.watch(selectedThemePaletteProvider);

    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.buildTheme(selectedPalette),
      themeMode: ThemeMode.light,
      locale: selectedLocale,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('en'),
        Locale('tr'),
      ],
      initialRoute: AppRouter.initialRoute,
      routes: AppRouter.routes,
    );
  }
}
