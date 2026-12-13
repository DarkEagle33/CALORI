import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/config/app_config.dart';
import '../../../core/network/calori_api_client.dart';
import '../../../core/network/network_providers.dart';
import '../../auth/application/auth_controller.dart';
import '../../companion/domain/companion_models.dart';
import 'profile_settings_models.dart';

/// Persistence contract for application settings (language, measurement units,
/// notification preferences, Kibo companion preferences, and AI provider slot).
///
/// Never stores plaintext passwords or AI API keys.
abstract interface class AppSettingsRepository {
  Future<SupportedAppLanguage?> loadLanguage();
  Future<void> saveLanguage(SupportedAppLanguage language);

  Future<MeasurementUnitSystem> loadUnitSystem();
  Future<void> saveUnitSystem(MeasurementUnitSystem unitSystem);

  Future<NotificationPreferences> loadNotificationPreferences();
  Future<void> saveNotificationPreferences(NotificationPreferences preferences);

  Future<KiboPreferences> loadKiboPreferences();
  Future<void> saveKiboPreferences(KiboPreferences preferences);

  Future<AiProviderSettingsState> loadAiProviderSettings();
  Future<void> saveAiProviderSettings(AiProviderSettingsState settings);
}

/// Persistent implementation of [AppSettingsRepository] backed by `SharedPreferences`.
class SharedPreferencesAppSettingsRepository implements AppSettingsRepository {
  SharedPreferencesAppSettingsRepository({
    SharedPreferences? preferences,
    this.userId,
  }) : _cachedPreferences = preferences;

  static const String languageKey = 'calori.settings.language';
  static const String unitSystemKey = 'calori.settings.unit_system';
  static const String notifMealsKey = 'calori.settings.notif_meals';
  static const String notifWaterKey = 'calori.settings.notif_water';
  static const String notifWorkoutKey = 'calori.settings.notif_workout';
  static const String notifProgressKey = 'calori.settings.notif_progress';
  static const String notifKiboKey = 'calori.settings.notif_kibo';
  static const String kiboFreqKey = 'calori.settings.kibo_frequency';
  static const String kiboPersonalityKey = 'calori.settings.kibo_personality';
  static const String kiboProactiveKey = 'calori.settings.kibo_proactive';
  static const String aiProviderKey = 'calori.settings.ai_provider';
  static const String aiEndpointHintKey = 'calori.settings.ai_endpoint_hint';
  static const String aiVisionConsentKey = 'calori.settings.ai_vision_consent';
  static const String aiVisionConsentAtKey =
      'calori.settings.ai_vision_consent_at';

  final String? userId;
  SharedPreferences? _cachedPreferences;

  String _scopedKey(String baseKey) {
    final uid = userId?.trim();
    if (uid == null || uid.isEmpty || uid == CaloriAppConfig.developmentUserId) {
      return baseKey;
    }
    return '$baseKey.$uid';
  }

  Future<SharedPreferences> _getPreferences() async {
    return _cachedPreferences ??= await SharedPreferences.getInstance();
  }

  @override
  Future<SupportedAppLanguage?> loadLanguage() async {
    final prefs = await _getPreferences();
    final raw = prefs.getString(_scopedKey(languageKey));
    if (raw == null || raw.isEmpty) {
      return null;
    }
    return SupportedAppLanguage.fromLanguageCode(raw);
  }

  @override
  Future<void> saveLanguage(SupportedAppLanguage language) async {
    final prefs = await _getPreferences();
    await prefs.setString(_scopedKey(languageKey), language.languageCode);
  }

  @override
  Future<MeasurementUnitSystem> loadUnitSystem() async {
    final prefs = await _getPreferences();
    final raw = prefs.getString(_scopedKey(unitSystemKey));
    return MeasurementUnitSystem.fromStorageKey(raw);
  }

  @override
  Future<void> saveUnitSystem(MeasurementUnitSystem unitSystem) async {
    final prefs = await _getPreferences();
    await prefs.setString(_scopedKey(unitSystemKey), unitSystem.storageKey);
  }

  @override
  Future<NotificationPreferences> loadNotificationPreferences() async {
    final prefs = await _getPreferences();
    return NotificationPreferences(
      mealRemindersEnabled: prefs.getBool(_scopedKey(notifMealsKey)) ?? true,
      waterRemindersEnabled: prefs.getBool(_scopedKey(notifWaterKey)) ?? true,
      workoutRemindersEnabled:
          prefs.getBool(_scopedKey(notifWorkoutKey)) ?? true,
      progressSummariesEnabled:
          prefs.getBool(_scopedKey(notifProgressKey)) ?? true,
      kiboNotificationsEnabled: prefs.getBool(_scopedKey(notifKiboKey)) ?? true,
    );
  }

  @override
  Future<void> saveNotificationPreferences(
    NotificationPreferences preferences,
  ) async {
    final prefs = await _getPreferences();
    await prefs.setBool(
      _scopedKey(notifMealsKey),
      preferences.mealRemindersEnabled,
    );
    await prefs.setBool(
      _scopedKey(notifWaterKey),
      preferences.waterRemindersEnabled,
    );
    await prefs.setBool(
      _scopedKey(notifWorkoutKey),
      preferences.workoutRemindersEnabled,
    );
    await prefs.setBool(
      _scopedKey(notifProgressKey),
      preferences.progressSummariesEnabled,
    );
    await prefs.setBool(
      _scopedKey(notifKiboKey),
      preferences.kiboNotificationsEnabled,
    );
  }

  @override
  Future<KiboPreferences> loadKiboPreferences() async {
    final prefs = await _getPreferences();
    return KiboPreferences(
      interactionFrequency: KiboInteractionFrequency.fromStorageKey(
        prefs.getString(_scopedKey(kiboFreqKey)),
      ),
      personality: KiboCommunicationPersonality.fromStorageKey(
        prefs.getString(_scopedKey(kiboPersonalityKey)),
      ),
      proactiveReactionsEnabled:
          prefs.getBool(_scopedKey(kiboProactiveKey)) ?? true,
    );
  }

  @override
  Future<void> saveKiboPreferences(KiboPreferences preferences) async {
    final prefs = await _getPreferences();
    await prefs.setString(
      _scopedKey(kiboFreqKey),
      preferences.interactionFrequency.storageKey,
    );
    await prefs.setString(
      _scopedKey(kiboPersonalityKey),
      preferences.personality.storageKey,
    );
    await prefs.setBool(
      _scopedKey(kiboProactiveKey),
      preferences.proactiveReactionsEnabled,
    );
  }

  @override
  Future<AiProviderSettingsState> loadAiProviderSettings() async {
    final prefs = await _getPreferences();
    final provider = AiProviderType.fromStorageKey(
      prefs.getString(_scopedKey(aiProviderKey)),
    );
    final endpoint = prefs.getString(_scopedKey(aiEndpointHintKey));
    final consentGranted = prefs.getBool(_scopedKey(aiVisionConsentKey)) ?? false;
    final consentAtIso = prefs.getString(_scopedKey(aiVisionConsentAtKey));
    return AiProviderSettingsState(
      selectedProvider: provider,
      connectionStatus: AiProviderConnectionStatus.disconnectedNotConfigured,
      customEndpointHint:
          (endpoint == null || endpoint.trim().isEmpty) ? null : endpoint.trim(),
      aiVisionConsentGranted: consentGranted,
      aiVisionConsentAt:
          consentAtIso == null ? null : DateTime.tryParse(consentAtIso),
    );
  }

  @override
  Future<void> saveAiProviderSettings(AiProviderSettingsState settings) async {
    final prefs = await _getPreferences();
    await prefs.setString(
      _scopedKey(aiProviderKey),
      settings.selectedProvider.storageKey,
    );
    if (settings.customEndpointHint == null ||
        settings.customEndpointHint!.trim().isEmpty) {
      await prefs.remove(_scopedKey(aiEndpointHintKey));
    } else {
      await prefs.setString(
        _scopedKey(aiEndpointHintKey),
        settings.customEndpointHint!.trim(),
      );
    }
    await prefs.setBool(
      _scopedKey(aiVisionConsentKey),
      settings.aiVisionConsentGranted,
    );
    if (settings.aiVisionConsentAt == null) {
      await prefs.remove(_scopedKey(aiVisionConsentAtKey));
    } else {
      await prefs.setString(
        _scopedKey(aiVisionConsentAtKey),
        settings.aiVisionConsentAt!.toUtc().toIso8601String(),
      );
    }
  }
}

/// Wrapper repository that persists settings locally in [SharedPreferences]
/// and synchronizes supported fields with `/api/v1/settings` on the backend.
class SyncedAppSettingsRepository implements AppSettingsRepository {
  SyncedAppSettingsRepository({
    required this.local,
    required this.apiClient,
  });

  final SharedPreferencesAppSettingsRepository local;
  final CaloriApiClient apiClient;

  Future<Map<String, dynamic>?> _fetchRemoteSettings() async {
    try {
      final resp = await apiClient.get('/settings');
      if (resp is Map<String, dynamic>) {
        return resp;
      }
    } catch (_) {
      // Fallback gracefully to local cache when offline or unreachable.
    }
    return null;
  }

  Future<void> _patchRemoteSettings(Map<String, dynamic> payload) async {
    try {
      await apiClient.patch('/settings', body: payload);
    } catch (_) {
      // Local preference is already saved; remote sync retries on next change.
    }
  }

  @override
  Future<SupportedAppLanguage?> loadLanguage() async {
    final remote = await _fetchRemoteSettings();
    final remoteLang = remote?['language_code'] as String?;
    if (remoteLang != null && remoteLang.trim().isNotEmpty) {
      final parsed = SupportedAppLanguage.fromLanguageCode(remoteLang);
      await local.saveLanguage(parsed);
      return parsed;
    }
    return local.loadLanguage();
  }

  @override
  Future<void> saveLanguage(SupportedAppLanguage language) async {
    await local.saveLanguage(language);
    await _patchRemoteSettings({'language_code': language.languageCode});
  }

  @override
  Future<MeasurementUnitSystem> loadUnitSystem() => local.loadUnitSystem();

  @override
  Future<void> saveUnitSystem(MeasurementUnitSystem unitSystem) =>
      local.saveUnitSystem(unitSystem);

  @override
  Future<NotificationPreferences> loadNotificationPreferences() async {
    final localPrefs = await local.loadNotificationPreferences();
    final remote = await _fetchRemoteSettings();
    if (remote == null) return localPrefs;
    final merged = localPrefs.copyWith(
      mealRemindersEnabled:
          remote['meal_logging_reminders_enabled'] as bool? ??
          localPrefs.mealRemindersEnabled,
      waterRemindersEnabled:
          remote['hydration_reminders_enabled'] as bool? ??
          localPrefs.waterRemindersEnabled,
    );
    await local.saveNotificationPreferences(merged);
    return merged;
  }

  @override
  Future<void> saveNotificationPreferences(
    NotificationPreferences preferences,
  ) async {
    await local.saveNotificationPreferences(preferences);
    await _patchRemoteSettings({
      'meal_logging_reminders_enabled': preferences.mealRemindersEnabled,
      'hydration_reminders_enabled': preferences.waterRemindersEnabled,
    });
  }

  @override
  Future<KiboPreferences> loadKiboPreferences() async {
    final localPrefs = await local.loadKiboPreferences();
    final remote = await _fetchRemoteSettings();
    if (remote == null) return localPrefs;
    final proactive =
        remote['kibo_contextual_tips_enabled'] as bool? ??
        localPrefs.proactiveReactionsEnabled;
    final merged = localPrefs.copyWith(proactiveReactionsEnabled: proactive);
    await local.saveKiboPreferences(merged);
    return merged;
  }

  @override
  Future<void> saveKiboPreferences(KiboPreferences preferences) async {
    await local.saveKiboPreferences(preferences);
    await _patchRemoteSettings({
      'kibo_contextual_tips_enabled': preferences.proactiveReactionsEnabled,
      'kibo_celebrations_enabled': preferences.proactiveReactionsEnabled,
    });
  }

  @override
  Future<AiProviderSettingsState> loadAiProviderSettings() async {
    final localSettings = await local.loadAiProviderSettings();
    final remote = await _fetchRemoteSettings();
    if (remote == null) return localSettings;
    final consentGranted =
        remote['ai_vision_consent_granted'] as bool? ??
        localSettings.aiVisionConsentGranted;
    final consentAtRaw = remote['ai_vision_consent_at'] as String?;
    final consentAt =
        consentAtRaw != null
            ? DateTime.tryParse(consentAtRaw)
            : localSettings.aiVisionConsentAt;
    final merged = localSettings.copyWith(
      aiVisionConsentGranted: consentGranted,
      aiVisionConsentAt: consentAt,
    );
    await local.saveAiProviderSettings(merged);
    return merged;
  }

  @override
  Future<void> saveAiProviderSettings(AiProviderSettingsState settings) async {
    await local.saveAiProviderSettings(settings);
    await _patchRemoteSettings({
      'ai_vision_consent_granted': settings.aiVisionConsentGranted,
      if (settings.aiVisionConsentGranted)
        'ai_vision_consent_version': 'kvkk_art9_v1',
    });
  }
}

/// Provider for the application settings persistence repository.
final appSettingsRepositoryProvider = Provider<AppSettingsRepository>((ref) {
  final isDevMode = ref.watch(caloriDevelopmentModeProvider) && !kReleaseMode;
  final target = ref.watch(repositoryTargetTypeProvider);
  final activeUserId = ref.watch(
    authControllerProvider.select((state) => state.currentUser?.id),
  );
  final localRepo = SharedPreferencesAppSettingsRepository(
    userId: isDevMode ? null : activeUserId,
  );
  if (target == RepositoryTargetType.remoteApi) {
    return SyncedAppSettingsRepository(
      local: localRepo,
      apiClient: ref.watch(caloriApiClientProvider),
    );
  }
  return localRepo;
});
