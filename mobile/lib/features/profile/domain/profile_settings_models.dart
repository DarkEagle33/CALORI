import 'package:flutter/material.dart';

import '../../../core/localization/app_localizations.dart';
import '../../auth/domain/auth_models.dart';
import '../../onboarding/domain/onboarding_models.dart';

/// Display and input unit system preference.
///
/// Canonical domain data is ALWAYS stored in metric (`kg`, `cm`). Conversions
/// happen strictly at presentation and user-input boundaries.
enum MeasurementUnitSystem {
  metric('metric'),
  imperial('imperial');

  const MeasurementUnitSystem(this.storageKey);

  final String storageKey;

  static MeasurementUnitSystem fromStorageKey(String? key) {
    for (final value in MeasurementUnitSystem.values) {
      if (value.storageKey == key) {
        return value;
      }
    }
    return MeasurementUnitSystem.metric;
  }

  String localizedLabel(AppLocalizations l10n) {
    switch (this) {
      case MeasurementUnitSystem.metric:
        return l10n.profileUnitsMetric;
      case MeasurementUnitSystem.imperial:
        return l10n.profileUnitsImperial;
    }
  }
}

/// Supported application languages for immediate live switching and persistence.
enum SupportedAppLanguage {
  english('en', Locale('en')),
  turkish('tr', Locale('tr'));

  const SupportedAppLanguage(this.languageCode, this.locale);

  final String languageCode;
  final Locale locale;

  static SupportedAppLanguage fromLanguageCode(String? code) {
    if (code == 'tr') {
      return SupportedAppLanguage.turkish;
    }
    return SupportedAppLanguage.english;
  }

  String localizedLabel(AppLocalizations l10n) {
    switch (this) {
      case SupportedAppLanguage.english:
        return l10n.profileLanguageEnglish;
      case SupportedAppLanguage.turkish:
        return l10n.profileLanguageTurkish;
    }
  }
}

/// Pure, deterministic unit converter between canonical metric (`kg`, `cm`)
/// and imperial (`lb`, `in`, `ft/in`) representations.
///
/// Never mutates stored canonical domain objects.
abstract final class UnitConverter {
  static const double _poundsPerKg = 2.20462262185;
  static const double _cmPerInch = 2.54;

  static double kgToLb(double kg) {
    return _round1(kg * _poundsPerKg);
  }

  static double lbToKg(double lb) {
    return _round1(lb / _poundsPerKg);
  }

  static double cmToInches(double cm) {
    return _round1(cm / _cmPerInch);
  }

  static double inchesToCm(double inches) {
    return _round1(inches * _cmPerInch);
  }

  static ({int feet, double inches}) cmToFeetAndInches(double cm) {
    final totalInches = cm / _cmPerInch;
    var feet = totalInches ~/ 12;
    var remainingInches = _round1(totalInches - (feet * 12));
    if (remainingInches >= 12.0) {
      feet += 1;
      remainingInches = 0.0;
    }
    return (feet: feet, inches: remainingInches);
  }

  static double feetAndInchesToCm({
    required int feet,
    required double inches,
  }) {
    final totalInches = (feet * 12.0) + inches;
    return _round1(totalInches * _cmPerInch);
  }

  static String formatWeight(
    double canonicalKg,
    MeasurementUnitSystem unitSystem,
  ) {
    switch (unitSystem) {
      case MeasurementUnitSystem.metric:
        return '${_round1(canonicalKg).toStringAsFixed(1)} kg';
      case MeasurementUnitSystem.imperial:
        return '${kgToLb(canonicalKg).toStringAsFixed(1)} lb';
    }
  }

  static String formatHeight(
    double canonicalCm,
    MeasurementUnitSystem unitSystem,
  ) {
    switch (unitSystem) {
      case MeasurementUnitSystem.metric:
        return '${_round1(canonicalCm).toStringAsFixed(1)} cm';
      case MeasurementUnitSystem.imperial:
        final ftIn = cmToFeetAndInches(canonicalCm);
        final inchesText = ftIn.inches.toStringAsFixed(1);
        return "${ftIn.feet}' $inchesText\" (${cmToInches(canonicalCm).toStringAsFixed(1)} in)";
    }
  }

  static String formatCircumference(
    double canonicalCm,
    MeasurementUnitSystem unitSystem,
  ) {
    switch (unitSystem) {
      case MeasurementUnitSystem.metric:
        return '${_round1(canonicalCm).toStringAsFixed(1)} cm';
      case MeasurementUnitSystem.imperial:
        return '${cmToInches(canonicalCm).toStringAsFixed(1)} in';
    }
  }

  static String weightInputString(
    double canonicalKg,
    MeasurementUnitSystem unitSystem,
  ) {
    switch (unitSystem) {
      case MeasurementUnitSystem.metric:
        return _round1(canonicalKg).toStringAsFixed(1);
      case MeasurementUnitSystem.imperial:
        return kgToLb(canonicalKg).toStringAsFixed(1);
    }
  }

  static String lengthInputString(
    double canonicalCm,
    MeasurementUnitSystem unitSystem,
  ) {
    switch (unitSystem) {
      case MeasurementUnitSystem.metric:
        return _round1(canonicalCm).toStringAsFixed(1);
      case MeasurementUnitSystem.imperial:
        return cmToInches(canonicalCm).toStringAsFixed(1);
    }
  }

  static double? parseWeightInputToCanonicalKg(
    String? raw,
    MeasurementUnitSystem unitSystem,
  ) {
    if (raw == null || raw.trim().isEmpty) return null;
    final parsed = double.tryParse(raw.trim().replaceAll(',', '.'));
    if (parsed == null) return null;
    return unitSystem == MeasurementUnitSystem.metric
        ? _round1(parsed)
        : lbToKg(parsed);
  }

  static double? parseLengthInputToCanonicalCm(
    String? raw,
    MeasurementUnitSystem unitSystem,
  ) {
    if (raw == null || raw.trim().isEmpty) return null;
    final parsed = double.tryParse(raw.trim().replaceAll(',', '.'));
    if (parsed == null) return null;
    return unitSystem == MeasurementUnitSystem.metric
        ? _round1(parsed)
        : inchesToCm(parsed);
  }

  static double _round1(double value) {
    return (value * 10.0).roundToDouble() / 10.0;
  }
}

/// Configurable local notification preferences (storage & UI only in Phase 2.3).
@immutable
class NotificationPreferences {
  const NotificationPreferences({
    this.mealRemindersEnabled = true,
    this.waterRemindersEnabled = true,
    this.workoutRemindersEnabled = true,
    this.progressSummariesEnabled = true,
    this.kiboNotificationsEnabled = true,
  });

  final bool mealRemindersEnabled;
  final bool waterRemindersEnabled;
  final bool workoutRemindersEnabled;
  final bool progressSummariesEnabled;
  final bool kiboNotificationsEnabled;

  NotificationPreferences copyWith({
    bool? mealRemindersEnabled,
    bool? waterRemindersEnabled,
    bool? workoutRemindersEnabled,
    bool? progressSummariesEnabled,
    bool? kiboNotificationsEnabled,
  }) {
    return NotificationPreferences(
      mealRemindersEnabled: mealRemindersEnabled ?? this.mealRemindersEnabled,
      waterRemindersEnabled:
          waterRemindersEnabled ?? this.waterRemindersEnabled,
      workoutRemindersEnabled:
          workoutRemindersEnabled ?? this.workoutRemindersEnabled,
      progressSummariesEnabled:
          progressSummariesEnabled ?? this.progressSummariesEnabled,
      kiboNotificationsEnabled:
          kiboNotificationsEnabled ?? this.kiboNotificationsEnabled,
    );
  }
}

/// Potential AI provider targets for future backend-proxied AI integration.
enum AiProviderType {
  openAi('openai'),
  googleGemini('google_gemini'),
  customApi('custom_api');

  const AiProviderType(this.storageKey);

  final String storageKey;

  static AiProviderType fromStorageKey(String? key) {
    for (final value in AiProviderType.values) {
      if (value.storageKey == key) {
        return value;
      }
    }
    return AiProviderType.googleGemini;
  }

  String localizedTitle(AppLocalizations l10n) {
    switch (this) {
      case AiProviderType.openAi:
        return l10n.profileAiProviderOpenAi;
      case AiProviderType.googleGemini:
        return l10n.profileAiProviderGemini;
      case AiProviderType.customApi:
        return l10n.profileAiProviderCustom;
    }
  }
}

/// Connection status of the AI provider architecture slot.
///
/// Always [disconnectedNotConfigured] in Phase 2.3 because live AI calls and
/// client-side API keys are intentionally prohibited.
enum AiProviderConnectionStatus {
  disconnectedNotConfigured,
}

/// Architecture-only AI provider configuration model.
///
/// Never stores, accepts, or logs API keys in plain text.
@immutable
class AiProviderSettingsState {
  const AiProviderSettingsState({
    this.selectedProvider = AiProviderType.googleGemini,
    this.connectionStatus =
        AiProviderConnectionStatus.disconnectedNotConfigured,
    this.customEndpointHint,
    this.aiVisionConsentGranted = false,
    this.aiVisionConsentAt,
  });

  final AiProviderType selectedProvider;
  final AiProviderConnectionStatus connectionStatus;
  final String? customEndpointHint;
  final bool aiVisionConsentGranted;
  final DateTime? aiVisionConsentAt;

  bool get isConnected => false;

  AiProviderSettingsState copyWith({
    AiProviderType? selectedProvider,
    AiProviderConnectionStatus? connectionStatus,
    String? customEndpointHint,
    bool clearCustomEndpoint = false,
    bool? aiVisionConsentGranted,
    DateTime? aiVisionConsentAt,
    bool clearConsentTimestamp = false,
  }) {
    return AiProviderSettingsState(
      selectedProvider: selectedProvider ?? this.selectedProvider,
      connectionStatus: connectionStatus ?? this.connectionStatus,
      customEndpointHint: clearCustomEndpoint
          ? null
          : (customEndpointHint ?? this.customEndpointHint),
      aiVisionConsentGranted:
          aiVisionConsentGranted ?? this.aiVisionConsentGranted,
      aiVisionConsentAt: clearConsentTimestamp
          ? null
          : (aiVisionConsentAt ?? this.aiVisionConsentAt),
    );
  }
}

/// Summary of how many profile and measurement fields are populated.
///
/// Distinguishes required core fields from optional body measurements without
/// inventing missing values.
@immutable
class ProfileCompletionSummary {
  const ProfileCompletionSummary({
    required this.filledFieldsCount,
    required this.totalFieldsCount,
    required this.completionPercentage,
    required this.completionRatio,
  });

  final int filledFieldsCount;
  final int totalFieldsCount;
  final int completionPercentage;
  final double completionRatio;
}

abstract final class ProfileCompletionCalculator {
  /// Evaluates 11 canonical profile & measurement fields:
  /// 1. Email (from AuthSessionUser)
  /// 2. Display Name
  /// 3. Birth Year
  /// 4. Height
  /// 5. Current Weight
  /// 6. Primary Goal
  /// 7. Activity Level
  /// 8. Waist (optional)
  /// 9. Hip (optional)
  /// 10. Neck (optional)
  /// 11. Body Fat % (optional)
  static ProfileCompletionSummary evaluate({
    required OnboardingRecord? record,
    required AuthSessionUser? user,
    required double? latestValidWeightKg,
  }) {
    const totalFields = 11;
    var filled = 0;

    if (user?.email != null && user!.email.trim().isNotEmpty) {
      filled += 1;
    }
    if (record != null) {
      if (record.userProfile.displayName.trim().isNotEmpty) filled += 1;
      if (record.userProfile.birthYear > 0) filled += 1;
      if (record.userProfile.heightCm > 0) filled += 1;
      final weight =
          latestValidWeightKg ?? record.bodyMeasurements.currentWeightKg;
      if (weight > 0) filled += 1;
      filled += 1; // primaryGoal
      filled += 1; // activityLevel
      if (record.bodyMeasurements.waistCm != null) filled += 1;
      if (record.bodyMeasurements.hipCm != null) filled += 1;
      if (record.bodyMeasurements.neckCm != null) filled += 1;
      if (record.bodyMeasurements.bodyFatPercentage != null) filled += 1;
    }

    final ratio = filled / totalFields;
    final percent = (ratio * 100).round();

    return ProfileCompletionSummary(
      filledFieldsCount: filled,
      totalFieldsCount: totalFields,
      completionPercentage: percent,
      completionRatio: ratio,
    );
  }
}
