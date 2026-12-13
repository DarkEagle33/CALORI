import 'dart:async';

import '../../../core/network/api_exceptions.dart';
import '../../../core/network/calori_api_client.dart';
import '../../../core/network/dto/json_numeric_parser.dart';
import 'onboarding_models.dart';
import 'onboarding_repository.dart';

/// Production implementation of [UserOnboardingRepository] communicating with the
/// CALORI FastAPI backend via [CaloriApiClient].
///
/// Endpoints used:
/// - `GET /api/v1/onboarding` for onboarding status checks.
/// - `PUT /api/v1/onboarding` for transactional onboarding submissions and updates.
/// - `GET /api/v1/profile` for loading complete user profile and measurements once completed.
class RemoteUserOnboardingRepository implements UserOnboardingRepository {
  RemoteUserOnboardingRepository(this._client);

  final CaloriApiClient _client;
  OnboardingRecord? _currentRecord;

  @override
  OnboardingRecord? get currentRecord => _currentRecord;

  @override
  Future<bool> isOnboardingCompleted() async {
    final response = await _client.get('/api/v1/onboarding');
    if (response is Map<String, dynamic>) {
      return response['is_completed'] as bool? ?? false;
    }
    return false;
  }

  @override
  Future<OnboardingRecord?> loadOnboardingRecord() async {
    final statusResponse = await _client.get('/api/v1/onboarding');
    if (statusResponse is! Map<String, dynamic>) {
      _currentRecord = null;
      return null;
    }

    final isCompleted = statusResponse['is_completed'] as bool? ?? false;
    if (!isCompleted) {
      _currentRecord = null;
      return null;
    }

    try {
      final profileResponse = await _client.get('/api/v1/profile');
      if (profileResponse is Map<String, dynamic>) {
        final record = mapProfileResponseToRecord(profileResponse);
        _currentRecord = record;
        return record;
      }
    } on CaloriNotFoundException {
      _currentRecord = null;
      return null;
    }

    _currentRecord = null;
    return null;
  }

  @override
  Future<void> saveOnboardingRecord(OnboardingRecord record) async {
    final payload = mapRecordToSubmitRequest(record);
    final response = await _client.put('/api/v1/onboarding', body: payload);

    if (response is Map<String, dynamic>) {
      try {
        _currentRecord = mapProfileResponseToRecord(response);
      } catch (_) {
        // Server committed onboarding (HTTP 200 OK); preserve completed state
        // locally so the client does not re-submit duplicate PUT requests.
        _currentRecord = OnboardingRecord(
          userProfile: record.userProfile,
          bodyMeasurements: record.bodyMeasurements,
          fitnessGoalPreferences: record.fitnessGoalPreferences,
          activityLevel: record.activityLevel,
          activityProfile: record.activityProfile,
          initialMeasurementId:
              (response['initial_measurement_id'] as String?) ??
              record.initialMeasurementId,
          confirmedPersonalizationNotice: record.confirmedPersonalizationNotice,
          isCompleted: true,
        );
      }
    } else {
      _currentRecord = record;
    }
  }

  @override
  Future<void> clearOnboardingRecord() async {
    _currentRecord = null;
  }

  /// Converts an [OnboardingRecord] into the exact JSON payload expected by
  /// FastAPI's `OnboardingSubmitRequest` schema.
  static Map<String, dynamic> mapRecordToSubmitRequest(
    OnboardingRecord record, {
    String preferredLanguage = 'tr',
    String preferredThemePalette = 'amber_warm',
    String preferredThemeMode = 'light',
  }) {
    final ap = record.activityProfile;
    final payload = <String, dynamic>{
      'display_name': record.userProfile.displayName,
      'birth_year': record.userProfile.birthYear,
      'height_cm': record.userProfile.heightCm,
      'biological_sex': record.userProfile.biologicalSex?.storageKey,
      'energy_estimation_method':
          record.userProfile.energyEstimationMethod.storageKey,
      'current_weight_kg': record.bodyMeasurements.currentWeightKg,
      'primary_goal': record.fitnessGoalPreferences.primaryGoal.storageKey,
      'weight_loss_strategy':
          record.fitnessGoalPreferences.effectiveWeightLossStrategy.storageKey,
      'preferred_pace':
          record.fitnessGoalPreferences.preferredPace.storageKey,
      if (record.activityLevel != null)
        'activity_level': record.activityLevel!.storageKey,
      'activity_profile': <String, dynamic>{
        'lifestyle_activity_level': ap.lifestyleActivityLevel.storageKey,
        'sports_experience_level': ap.sportsExperienceLevel.storageKey,
        'resistance_days_per_week': ap.resistanceDaysPerWeek,
        'resistance_minutes_per_session': ap.resistanceDaysPerWeek > 0
            ? ap.resistanceMinutesPerSession
            : null,
        'cardio_sessions_per_week': ap.cardioSessionsPerWeek,
        'cardio_minutes_per_session':
            ap.cardioSessionsPerWeek > 0 ? ap.cardioMinutesPerSession : null,
        'walking_days_per_week': ap.walkingDaysPerWeek,
        'walking_minutes_per_walking_day':
            ap.walkingDaysPerWeek > 0 ? ap.walkingMinutesPerWalkingDay : null,
        'other_sports': ap.otherSports
            .map(
              (s) => <String, dynamic>{
                if (s.id != null) 'id': s.id,
                'sport_code': s.sportCode.storageKey,
                'custom_label': s.sportCode == SportCode.other
                    ? s.customLabel?.trim()
                    : null,
                'sessions_per_week': s.sessionsPerWeek,
                'minutes_per_session': s.minutesPerSession,
              },
            )
            .toList(),
      },
      'confirmed_personalization_notice':
          record.confirmedPersonalizationNotice,
      'preferred_language': preferredLanguage,
      'preferred_theme_palette': preferredThemePalette,
      'preferred_theme_mode': preferredThemeMode,
    };

    if (record.bodyMeasurements.waistCm != null) {
      payload['waist_cm'] = record.bodyMeasurements.waistCm;
    }
    if (record.bodyMeasurements.hipCm != null) {
      payload['hip_cm'] = record.bodyMeasurements.hipCm;
    }
    if (record.bodyMeasurements.neckCm != null) {
      payload['neck_cm'] = record.bodyMeasurements.neckCm;
    }
    if (record.bodyMeasurements.bodyFatPercentage != null) {
      payload['body_fat_percentage'] =
          record.bodyMeasurements.bodyFatPercentage;
    }
    if (record.fitnessGoalPreferences.targetWeightKg != null) {
      payload['target_weight_kg'] =
          record.fitnessGoalPreferences.targetWeightKg;
    }
    if (record.fitnessGoalPreferences.targetDateIso != null &&
        record.fitnessGoalPreferences.targetDateIso!.isNotEmpty) {
      payload['target_date'] = record.fitnessGoalPreferences.targetDateIso;
    }

    return payload;
  }

  /// Parses a backend `ProfileResponse` JSON map into a domain [OnboardingRecord].
  static OnboardingRecord mapProfileResponseToRecord(
    Map<String, dynamic> json,
  ) {
    final displayName = (json['display_name'] as String?)?.trim() ?? '';
    final birthYear = parseNullableInt(json['birth_year']) ?? 2000;
    final bioSexStr = json['biological_sex'] as String?;
    final biologicalSex = bioSexStr != null
        ? BiologicalSex.values.cast<BiologicalSex?>().firstWhere(
            (s) => s?.storageKey == bioSexStr,
            orElse: () => null,
          )
        : null;

    final method = biologicalSex != null
        ? EnergyEstimationMethod.weightBased
        : EnergyEstimationMethod.leanMassBased;

    final measurement = json['latest_measurement'] as Map<String, dynamic>?;
    final heightCm = parseNullableDouble(measurement?['height_cm']) ?? 170.0;
    final weightKg = parseNullableDouble(measurement?['weight_kg']) ?? 70.0;
    final waistCm = parseNullableDouble(measurement?['waist_cm']);
    final hipCm = parseNullableDouble(measurement?['hip_cm']);
    final neckCm = parseNullableDouble(measurement?['neck_cm']);
    final bodyFat = parseNullableDouble(measurement?['body_fat_percentage']);

    final goal = json['fitness_goal'] as Map<String, dynamic>?;
    final primaryGoalStr = goal?['primary_goal'] as String?;
    final primaryGoal = primaryGoalStr != null
        ? FitnessGoalType.values.firstWhere(
            (g) => g.storageKey == primaryGoalStr,
            orElse: () => FitnessGoalType.maintainWeight,
          )
        : FitnessGoalType.maintainWeight;

    final paceStr = goal?['goal_pace'] as String?;
    final pace = paceStr != null
        ? GoalPace.values.firstWhere(
            (p) => p.storageKey == paceStr,
            orElse: () => GoalPace.steady,
          )
        : GoalPace.steady;

    final strategyStr = goal?['weight_loss_strategy'] as String?;
    final weightLossStrategy = strategyStr != null
        ? WeightLossStrategy.values.firstWhere(
            (s) => s.storageKey == strategyStr,
            orElse: () => WeightLossStrategy.standard,
          )
        : WeightLossStrategy.standard;

    final targetWeightKg = parseNullableDouble(goal?['target_weight_kg']);
    final targetDateIso = goal?['target_date'] as String?;

    final activityLevelStr = goal?['activity_level'] as String?;
    final activityLevel = activityLevelStr != null
        ? ActivityLevel.values.cast<ActivityLevel?>().firstWhere(
            (a) => a?.storageKey == activityLevelStr,
            orElse: () => null,
          )
        : null;

    final apJson = json['activity_profile'] as Map<String, dynamic>?;
    final activityProfile = _parseActivityProfile(apJson);

    final initialMeasurementId = json['initial_measurement_id'] as String?;
    final isCompleted = json['onboarding_completed_at'] != null;

    return OnboardingRecord(
      userProfile: UserProfile(
        displayName: displayName,
        birthYear: birthYear,
        heightCm: heightCm,
        energyEstimationMethod: method,
        biologicalSex: biologicalSex,
      ),
      bodyMeasurements: BodyMeasurements(
        currentWeightKg: weightKg,
        waistCm: waistCm,
        hipCm: hipCm,
        neckCm: neckCm,
        bodyFatPercentage: bodyFat,
      ),
      fitnessGoalPreferences: FitnessGoalPreferences(
        primaryGoal: primaryGoal,
        preferredPace: pace,
        weightLossStrategy: primaryGoal == FitnessGoalType.loseWeight
            ? weightLossStrategy
            : WeightLossStrategy.standard,
        targetWeightKg: targetWeightKg,
        targetDateIso: targetDateIso,
      ),
      activityLevel: activityLevel,
      activityProfile: activityProfile,
      initialMeasurementId: initialMeasurementId,
      confirmedPersonalizationNotice: true,
      isCompleted: isCompleted,
    );
  }

  static StructuredActivityProfile _parseActivityProfile(
    Map<String, dynamic>? apJson,
  ) {
    if (apJson == null) {
      return const StructuredActivityProfile();
    }
    final lifestyleStr = apJson['lifestyle_activity_level'] as String?;
    final lifestyle = lifestyleStr != null
        ? LifestyleActivityLevel.values.firstWhere(
            (l) => l.storageKey == lifestyleStr,
            orElse: () => LifestyleActivityLevel.mostlySitting,
          )
        : LifestyleActivityLevel.mostlySitting;

    final expStr = apJson['sports_experience_level'] as String?;
    final experience = expStr != null
        ? SportsExperienceLevel.values.firstWhere(
            (e) => e.storageKey == expStr,
            orElse: () => SportsExperienceLevel.beginner,
          )
        : SportsExperienceLevel.beginner;

    final resistanceDays =
        parseNullableInt(apJson['resistance_days_per_week']) ?? 0;
    final resistanceMins =
        parseNullableInt(apJson['resistance_minutes_per_session']);

    final cardioSessions =
        parseNullableInt(apJson['cardio_sessions_per_week']) ?? 0;
    final cardioMins =
        parseNullableInt(apJson['cardio_minutes_per_session']);

    final walkingDays =
        parseNullableInt(apJson['walking_days_per_week']) ?? 0;
    final walkingMins =
        parseNullableInt(apJson['walking_minutes_per_walking_day']);

    final rawSports = apJson['other_sports'] as List<dynamic>? ?? const [];
    final otherSports = <ActivitySportEntry>[];
    for (final item in rawSports) {
      if (item is Map<String, dynamic>) {
        final codeStr = item['sport_code'] as String?;
        final sportCode = codeStr != null
            ? SportCode.values.firstWhere(
                (c) => c.storageKey == codeStr,
                orElse: () => SportCode.other,
              )
            : SportCode.other;
        otherSports.add(
          ActivitySportEntry(
            id: item['id'] as String?,
            sportCode: sportCode,
            customLabel: item['custom_label'] as String?,
            sessionsPerWeek: parseNullableInt(item['sessions_per_week']) ?? 1,
            minutesPerSession:
                parseNullableInt(item['minutes_per_session']) ?? 30,
          ),
        );
      }
    }

    return StructuredActivityProfile(
      lifestyleActivityLevel: lifestyle,
      sportsExperienceLevel: experience,
      resistanceDaysPerWeek: resistanceDays,
      resistanceMinutesPerSession: resistanceDays > 0 ? resistanceMins : null,
      cardioSessionsPerWeek: cardioSessions,
      cardioMinutesPerSession: cardioSessions > 0 ? cardioMins : null,
      walkingDaysPerWeek: walkingDays,
      walkingMinutesPerWalkingDay: walkingDays > 0 ? walkingMins : null,
      otherSports: List.unmodifiable(otherSports),
    );
  }
}
