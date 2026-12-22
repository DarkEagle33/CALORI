import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/auth/application/auth_controller.dart';
import '../config/app_config.dart';
import 'calori_theme_palette.dart';

/// Persistence contract for saving and restoring the user's selected theme.
abstract interface class ThemePersistenceRepository {
  Future<CaloriThemePalette?> loadSavedPalette();
  Future<void> savePalette(CaloriThemePalette palette);
}

/// Persistent implementation backed by `SharedPreferences`.
class SharedPreferencesThemePersistenceRepository
    implements ThemePersistenceRepository {
  SharedPreferencesThemePersistenceRepository({
    SharedPreferences? preferences,
    this.userId,
  }) : _cachedPreferences = preferences;

  static const String storageKey = 'calori.selected_theme_palette';

  final String? userId;
  SharedPreferences? _cachedPreferences;

  String get _resolvedStorageKey {
    final uid = userId?.trim();
    if (uid == null || uid.isEmpty || uid == CaloriAppConfig.developmentUserId) {
      return storageKey;
    }
    return '$storageKey.$uid';
  }

  Future<SharedPreferences> _getPreferences() async {
    return _cachedPreferences ??= await SharedPreferences.getInstance();
  }

  @override
  Future<CaloriThemePalette?> loadSavedPalette() async {
    final prefs = await _getPreferences();
    final rawKey = prefs.getString(_resolvedStorageKey);
    if (rawKey == null || rawKey.isEmpty) {
      return null;
    }
    return CaloriThemePalette.fromStorageKey(rawKey);
  }

  @override
  Future<void> savePalette(CaloriThemePalette palette) async {
    final prefs = await _getPreferences();
    await prefs.setString(_resolvedStorageKey, palette.storageKey);
  }
}

/// Session-scoped in-memory theme persistence repository for isolated testing.
class InMemoryThemePersistenceRepository implements ThemePersistenceRepository {
  InMemoryThemePersistenceRepository([this._storedPalette]);

  CaloriThemePalette? _storedPalette;

  @override
  Future<CaloriThemePalette?> loadSavedPalette() async => _storedPalette;

  @override
  Future<void> savePalette(CaloriThemePalette palette) async {
    _storedPalette = palette;
  }
}

/// Provider for the theme persistence abstraction (defaults to SharedPreferences).
final themePersistenceRepositoryProvider = Provider<ThemePersistenceRepository>(
  (ref) {
    final isDevMode = ref.watch(caloriDevelopmentModeProvider) && !kReleaseMode;
    final activeUserId = ref.watch(
      authControllerProvider.select((state) => state.currentUser?.id),
    );
    return SharedPreferencesThemePersistenceRepository(
      userId: isDevMode ? null : activeUserId,
    );
  },
);

/// Provider supplying the initial theme palette during startup (defaults to Amber Warm Premium).
final initialThemePaletteProvider = Provider<CaloriThemePalette>(
  (ref) => CaloriThemePalette.amberWarm,
);

/// Riverpod state notifier controlling and persisting the active [CaloriThemePalette].
class ThemePaletteController extends StateNotifier<CaloriThemePalette> {
  ThemePaletteController(
    this._repository, {
    CaloriThemePalette initialPalette = CaloriThemePalette.amberWarm,
  }) : super(initialPalette);

  final ThemePersistenceRepository _repository;
  bool _hasExplicitSelection = false;

  /// Restore the previously saved theme palette from persistent storage.
  /// Defaults to [CaloriThemePalette.amberWarm] when no saved preference exists.
  Future<CaloriThemePalette> restoreSavedPalette() async {
    final saved = await _repository.loadSavedPalette();
    if (!_hasExplicitSelection && mounted) {
      state = saved ?? CaloriThemePalette.amberWarm;
    }
    return state;
  }

  /// Select and persist a new [CaloriThemePalette].
  Future<void> selectPalette(CaloriThemePalette palette) async {
    _hasExplicitSelection = true;
    state = palette;
    await _repository.savePalette(palette);
  }
}

/// Active theme palette provider (defaults to Amber Warm Premium and restores saved preference).
final selectedThemePaletteProvider =
    StateNotifierProvider<ThemePaletteController, CaloriThemePalette>((ref) {
  final repository = ref.watch(themePersistenceRepositoryProvider);
  final initialPalette = ref.watch(initialThemePaletteProvider);
  final controller = ThemePaletteController(
    repository,
    initialPalette: initialPalette,
  );
  unawaited(controller.restoreSavedPalette());
  return controller;
});

/// Controller managing and persisting Light / Obsidian Dark / System [ThemeMode].
class ThemeModeController extends StateNotifier<ThemeMode> {
  ThemeModeController() : super(ThemeMode.system) {
    unawaited(_restore());
  }

  static const String storageKey = 'calori.selected_theme_mode';
  bool _hasExplicitSelection = false;

  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(storageKey);
      if (_hasExplicitSelection || !mounted || raw == null) return;
      state = switch (raw) {
        'dark' => ThemeMode.dark,
        'light' => ThemeMode.light,
        _ => ThemeMode.system,
      };
    } catch (_) {}
  }

  Future<void> selectThemeMode(ThemeMode mode) async {
    _hasExplicitSelection = true;
    state = mode;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = switch (mode) {
        ThemeMode.dark => 'dark',
        ThemeMode.light => 'light',
        ThemeMode.system => 'system',
      };
      await prefs.setString(storageKey, raw);
    } catch (_) {}
  }
}

/// Active Light / Obsidian Dark / System mode provider (defaults to System).
final selectedThemeModeProvider =
    StateNotifierProvider<ThemeModeController, ThemeMode>(
  (ref) => ThemeModeController(),
);
