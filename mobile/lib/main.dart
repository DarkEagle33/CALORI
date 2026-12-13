import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/calori_app.dart';
import 'core/config/app_config.dart';
import 'core/config/app_environment_config.dart';
import 'core/config/supabase_client_manager.dart';
import 'core/theme/calori_theme_palette.dart';
import 'core/theme/theme_persistence.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final envConfig = AppEnvironmentConfig.current();
  await SupabaseClientManager.initialize(
    config: envConfig.supabase,
    isDevelopmentMode: CaloriAppConfig.caloriDevelopmentMode,
  );

  final preferences = await SharedPreferences.getInstance();
  final themeRepository = SharedPreferencesThemePersistenceRepository(
    preferences: preferences,
  );
  final restoredPalette =
      await themeRepository.loadSavedPalette() ?? CaloriThemePalette.amberWarm;

  runApp(
    ProviderScope(
      overrides: [
        themePersistenceRepositoryProvider.overrideWithValue(themeRepository),
        initialThemePaletteProvider.overrideWithValue(restoredPalette),
      ],
      child: const CaloriApp(),
    ),
  );
}
