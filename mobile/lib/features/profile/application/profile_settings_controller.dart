import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/calori_app.dart';
import '../../../core/notifications/local_notification_service.dart';
import '../../companion/application/companion_controller.dart';
import '../../companion/domain/companion_models.dart';
import '../domain/app_settings_repository.dart';
import '../domain/profile_settings_models.dart';

/// Immutable state for application-wide user settings managed on the Profile screen.
@immutable
class ProfileSettingsState {
  const ProfileSettingsState({
    this.language = SupportedAppLanguage.english,
    this.unitSystem = MeasurementUnitSystem.metric,
    this.notificationPreferences = const NotificationPreferences(),
    this.kiboPreferences = const KiboPreferences(),
    this.aiProviderSettings = const AiProviderSettingsState(),
    this.isLoaded = false,
  });

  final SupportedAppLanguage language;
  final MeasurementUnitSystem unitSystem;
  final NotificationPreferences notificationPreferences;
  final KiboPreferences kiboPreferences;
  final AiProviderSettingsState aiProviderSettings;
  final bool isLoaded;

  ProfileSettingsState copyWith({
    SupportedAppLanguage? language,
    MeasurementUnitSystem? unitSystem,
    NotificationPreferences? notificationPreferences,
    KiboPreferences? kiboPreferences,
    AiProviderSettingsState? aiProviderSettings,
    bool? isLoaded,
  }) {
    return ProfileSettingsState(
      language: language ?? this.language,
      unitSystem: unitSystem ?? this.unitSystem,
      notificationPreferences:
          notificationPreferences ?? this.notificationPreferences,
      kiboPreferences: kiboPreferences ?? this.kiboPreferences,
      aiProviderSettings: aiProviderSettings ?? this.aiProviderSettings,
      isLoaded: isLoaded ?? this.isLoaded,
    );
  }
}

/// Controller coordinating persistent application settings, live language switching,
/// unit display preferences, notification toggles, Kibo preferences, and AI provider slots.
class ProfileSettingsController extends StateNotifier<ProfileSettingsState> {
  ProfileSettingsController({
    required AppSettingsRepository repository,
    required KiboCompanionController companionController,
    required void Function(SupportedAppLanguage language) onLanguageChanged,
    this.notificationService,
  }) : _settingsRepo = repository,
       _kiboCompanion = companionController,
       _languageCallback = onLanguageChanged,
       super(const ProfileSettingsState());

  final AppSettingsRepository _settingsRepo;
  final KiboCompanionController _kiboCompanion;
  final void Function(SupportedAppLanguage language) _languageCallback;
  final LocalNotificationServicePort? notificationService;
  bool _hasExplicitLanguageChange = false;
  bool _hasExplicitUnitsChange = false;
  bool _hasExplicitNotificationsChange = false;
  bool _hasExplicitKiboChange = false;
  bool _hasExplicitAiChange = false;

  /// Restores persisted settings from [AppSettingsRepository].
  Future<void> restoreSavedSettings() async {
    final savedLang = await _settingsRepo.loadLanguage();
    final savedUnits = await _settingsRepo.loadUnitSystem();
    final savedNotifs = await _settingsRepo.loadNotificationPreferences();
    final savedKibo = await _settingsRepo.loadKiboPreferences();
    final savedAi = await _settingsRepo.loadAiProviderSettings();

    if (!mounted) return;

    final nextLang = _hasExplicitLanguageChange
        ? state.language
        : (savedLang ?? SupportedAppLanguage.english);
    final nextUnits = _hasExplicitUnitsChange ? state.unitSystem : savedUnits;
    final nextNotifs = _hasExplicitNotificationsChange
        ? state.notificationPreferences
        : savedNotifs;
    final nextKibo =
        _hasExplicitKiboChange ? state.kiboPreferences : savedKibo;
    final nextAi =
        _hasExplicitAiChange ? state.aiProviderSettings : savedAi;

    state = state.copyWith(
      language: nextLang,
      unitSystem: nextUnits,
      notificationPreferences: nextNotifs,
      kiboPreferences: nextKibo,
      aiProviderSettings: nextAi,
      isLoaded: true,
    );

    if (savedLang != null && !_hasExplicitLanguageChange) {
      _languageCallback(savedLang);
    }
    _kiboCompanion.updatePreferences(nextKibo);
    final notifSvc = notificationService;
    if (notifSvc != null) {
      unawaited(
        notifSvc.syncPreferences(
          nextNotifs,
          languageCode: nextLang.languageCode,
        ),
      );
    }
  }

  /// Selects and persists the active application language, updating [appLocaleProvider] immediately.
  Future<void> selectLanguage(SupportedAppLanguage language) async {
    _hasExplicitLanguageChange = true;
    state = state.copyWith(language: language);
    _languageCallback(language);
    await _settingsRepo.saveLanguage(language);
    final notifSvc = notificationService;
    if (notifSvc != null) {
      unawaited(
        notifSvc.syncPreferences(
          state.notificationPreferences,
          languageCode: language.languageCode,
        ),
      );
    }
  }

  /// Selects and persists the active measurement unit system (`metric` or `imperial`).
  ///
  /// Never modifies canonical metric measurements stored in domain repositories.
  Future<void> selectUnitSystem(MeasurementUnitSystem unitSystem) async {
    _hasExplicitUnitsChange = true;
    state = state.copyWith(unitSystem: unitSystem);
    await _settingsRepo.saveUnitSystem(unitSystem);
  }

  /// Updates and persists notification preferences.
  Future<void> updateNotificationPreferences(
    NotificationPreferences preferences,
  ) async {
    _hasExplicitNotificationsChange = true;
    state = state.copyWith(notificationPreferences: preferences);
    await _settingsRepo.saveNotificationPreferences(preferences);
    final notifSvc = notificationService;
    if (notifSvc != null) {
      unawaited(
        notifSvc.syncPreferences(
          preferences,
          languageCode: state.language.languageCode,
        ),
      );
    }
  }

  /// Updates and persists Kibo companion preferences and synchronizes them with [KiboCompanionController].
  Future<void> updateKiboPreferences(KiboPreferences preferences) async {
    _hasExplicitKiboChange = true;
    state = state.copyWith(kiboPreferences: preferences);
    _kiboCompanion.updatePreferences(preferences);
    await _settingsRepo.saveKiboPreferences(preferences);
  }

  /// Updates and persists the architecture-only AI provider configuration.
  Future<void> updateAiProviderSettings(AiProviderSettingsState settings) async {
    _hasExplicitAiChange = true;
    state = state.copyWith(aiProviderSettings: settings);
    await _settingsRepo.saveAiProviderSettings(settings);
  }
}

/// Provider for [ProfileSettingsController].
final profileSettingsControllerProvider =
    StateNotifierProvider<ProfileSettingsController, ProfileSettingsState>((
      ref,
    ) {
      final repo = ref.watch(appSettingsRepositoryProvider);
      final companionController = ref.watch(kiboCompanionProvider.notifier);
      final notificationService = ref.watch(localNotificationServiceProvider);
      final controller = ProfileSettingsController(
        repository: repo,
        companionController: companionController,
        notificationService: notificationService,
        onLanguageChanged: (lang) {
          ref.read(appLocaleProvider.notifier).state = lang.locale;
        },
      );
      unawaited(controller.restoreSavedSettings());
      return controller;
    });
