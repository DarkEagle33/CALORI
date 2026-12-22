import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/config/app_config.dart';
import '../core/constants/app_constants.dart';
import '../core/localization/app_localizations.dart';
import '../core/network/network_providers.dart';
import '../core/routing/app_router.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/theme_persistence.dart';
import '../features/profile/application/profile_settings_controller.dart';
import '../features/workout/application/workout_controller.dart';

/// Root locale state provider (defaults to English, supports Turkish and English).
final appLocaleProvider = StateProvider<Locale?>((ref) => null);

/// Root application widget configured with Riverpod, 4-palette theme switching, and TR/EN localization.
class CaloriApp extends ConsumerStatefulWidget {
  const CaloriApp({super.key});

  @override
  ConsumerState<CaloriApp> createState() => _CaloriAppState();
}

class _CaloriAppState extends ConsumerState<CaloriApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _triggerBackendWarmUp();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _triggerBackendWarmUp();
      try {
        unawaited(
          ref
              .read(workoutControllerProvider.notifier)
              .syncPendingLockScreenActions(),
        );
      } catch (_) {
        // Ignore if user is unauthenticated and workout repository is blocked.
      }
    }
  }

  void _triggerBackendWarmUp() {
    // Only warm up the remote backend when not running in offline Development Mode.
    final isDevMode = ref.read(caloriDevelopmentModeProvider) && !kReleaseMode;
    if (isDevMode) return;
    try {
      unawaited(ref.read(caloriApiClientProvider).warmUpBackend());
    } catch (_) {
      // Non-fatal: individual API calls still have automatic cold-start retry.
    }
  }

  @override
  Widget build(BuildContext context) {
    // Ensure persisted language and Kibo settings are restored on startup.
    ref.watch(profileSettingsControllerProvider);
    final selectedLocale = ref.watch(appLocaleProvider);
    final selectedPalette = ref.watch(selectedThemePaletteProvider);
    final selectedThemeMode = ref.watch(selectedThemeModeProvider);

    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.buildTheme(selectedPalette),
      darkTheme: AppTheme.buildDarkTheme(selectedPalette),
      themeMode: selectedThemeMode,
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
