import 'package:flutter/foundation.dart';

import '../../../features/onboarding/domain/onboarding_models.dart';

/// DTO corresponding to backend `ProfileResponse` schema.
@immutable
class UserProfileDto {
  const UserProfileDto({
    required this.id,
    this.email,
    this.displayName,
    this.birthYear,
    this.biologicalSex,
    required this.preferredLanguage,
    required this.preferredThemePalette,
    required this.preferredThemeMode,
    this.onboardingCompletedAt,
    this.createdAt,
    this.updatedAt,
    this.latestMeasurement,
    this.fitnessGoal,
  });

  final String id;
  final String? email;
  final String? displayName;
  final int? birthYear;
  final String? biologicalSex;
  final String preferredLanguage;
  final String preferredThemePalette;
  final String preferredThemeMode;
  final DateTime? onboardingCompletedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final BodyMeasurementDto? latestMeasurement;
  final FitnessGoalDto? fitnessGoal;

  factory UserProfileDto.fromJson(Map<String, dynamic> json) {
    return UserProfileDto(
      id: json['id'] as String,
      email: json['email'] as String?,
      displayName: json['display_name'] as String?,
      birthYear: json['birth_year'] as int?,
      biologicalSex: json['biological_sex'] as String?,
      preferredLanguage: (json['preferred_language'] as String?) ?? 'en',
      preferredThemePalette:
          (json['preferred_theme_palette'] as String?) ?? 'amber_warm',
      preferredThemeMode:
          (json['preferred_theme_mode'] as String?) ?? 'light',
      onboardingCompletedAt: json['onboarding_completed_at'] != null
          ? DateTime.tryParse(json['onboarding_completed_at'] as String)
          : null,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'] as String)
          : null,
      latestMeasurement: json['latest_measurement'] != null
          ? BodyMeasurementDto.fromJson(
              json['latest_measurement'] as Map<String, dynamic>)
          : null,
      fitnessGoal: json['fitness_goal'] != null
          ? FitnessGoalDto.fromJson(
              json['fitness_goal'] as Map<String, dynamic>)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      if (email != null) 'email': email,
      if (displayName != null) 'display_name': displayName,
      if (birthYear != null) 'birth_year': birthYear,
      if (biologicalSex != null) 'biological_sex': biologicalSex,
      'preferred_language': preferredLanguage,
      'preferred_theme_palette': preferredThemePalette,
      'preferred_theme_mode': preferredThemeMode,
      if (onboardingCompletedAt != null)
        'onboarding_completed_at': onboardingCompletedAt!.toIso8601String(),
      if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
      if (updatedAt != null) 'updated_at': updatedAt!.toIso8601String(),
      if (latestMeasurement != null)
        'latest_measurement': latestMeasurement!.toJson(),
      if (fitnessGoal != null) 'fitness_goal': fitnessGoal!.toJson(),
    };
  }

  /// Maps DTO to domain [UserProfile] model.
  UserProfile toDomain({double? fallbackHeightCm}) {
    BiologicalSex? sex;
    if (biologicalSex == 'male') {
      sex = BiologicalSex.male;
    } else if (biologicalSex == 'female') {
      sex = BiologicalSex.female;
    }

    return UserProfile(
      displayName: displayName ?? '',
      birthYear: birthYear ?? 1990,
      heightCm: latestMeasurement?.heightCm ?? fallbackHeightCm ?? 170.0,
      energyEstimationMethod: sex != null
          ? EnergyEstimationMethod.weightBased
          : EnergyEstimationMethod.leanMassBased,
      biologicalSex: sex,
    );
  }

  /// Creates DTO from domain [UserProfile] model.
  static UserProfileDto fromDomain({
    required String id,
    required UserProfile profile,
    String? email,
    String preferredLanguage = 'en',
    String preferredThemePalette = 'amber_warm',
    String preferredThemeMode = 'light',
    BodyMeasurementDto? measurement,
    FitnessGoalDto? goal,
  }) {
    return UserProfileDto(
      id: id,
      email: email,
      displayName: profile.displayName,
      birthYear: profile.birthYear,
      biologicalSex: profile.biologicalSex?.storageKey,
      preferredLanguage: preferredLanguage,
      preferredThemePalette: preferredThemePalette,
      preferredThemeMode: preferredThemeMode,
      latestMeasurement: measurement,
      fitnessGoal: goal,
    );
  }
}

/// DTO corresponding to backend `BodyMeasurementResponse` schema.
@immutable
class BodyMeasurementDto {
  const BodyMeasurementDto({
    this.id,
    this.userId,
    required this.heightCm,
    required this.weightKg,
    this.bodyFatPercentage,
    this.waistCm,
    this.hipCm,
    this.chestCm,
    this.neckCm,
    this.armCm,
    this.thighCm,
    this.measuredAt,
    this.createdAt,
  });

  final String? id;
  final String? userId;
  final double heightCm;
  final double weightKg;
  final double? bodyFatPercentage;
  final double? waistCm;
  final double? hipCm;
  final double? chestCm;
  final double? neckCm;
  final double? armCm;
  final double? thighCm;
  final DateTime? measuredAt;
  final DateTime? createdAt;

  factory BodyMeasurementDto.fromJson(Map<String, dynamic> json) {
    return BodyMeasurementDto(
      id: json['id'] as String?,
      userId: json['user_id'] as String?,
      heightCm: (json['height_cm'] as num).toDouble(),
      weightKg: (json['weight_kg'] as num).toDouble(),
      bodyFatPercentage: (json['body_fat_percentage'] as num?)?.toDouble(),
      waistCm: (json['waist_cm'] as num?)?.toDouble(),
      hipCm: (json['hip_cm'] as num?)?.toDouble(),
      chestCm: (json['chest_cm'] as num?)?.toDouble(),
      neckCm: (json['neck_cm'] as num?)?.toDouble(),
      armCm: (json['arm_cm'] as num?)?.toDouble(),
      thighCm: (json['thigh_cm'] as num?)?.toDouble(),
      measuredAt: json['measured_at'] != null
          ? DateTime.tryParse(json['measured_at'] as String)
          : null,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      if (userId != null) 'user_id': userId,
      'height_cm': heightCm,
      'weight_kg': weightKg,
      if (bodyFatPercentage != null) 'body_fat_percentage': bodyFatPercentage,
      if (waistCm != null) 'waist_cm': waistCm,
      if (hipCm != null) 'hip_cm': hipCm,
      if (chestCm != null) 'chest_cm': chestCm,
      if (neckCm != null) 'neck_cm': neckCm,
      if (armCm != null) 'arm_cm': armCm,
      if (thighCm != null) 'thigh_cm': thighCm,
      if (measuredAt != null) 'measured_at': measuredAt!.toIso8601String(),
      if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
    };
  }

  /// Maps DTO to domain [BodyMeasurements] model.
  BodyMeasurements toDomain() {
    return BodyMeasurements(
      currentWeightKg: weightKg,
      waistCm: waistCm,
      hipCm: hipCm,
      neckCm: neckCm,
      bodyFatPercentage: bodyFatPercentage,
    );
  }

  /// Creates DTO from domain [BodyMeasurements] model and height.
  static BodyMeasurementDto fromDomain({
    required double heightCm,
    required BodyMeasurements measurements,
    String? id,
    String? userId,
    DateTime? measuredAt,
  }) {
    return BodyMeasurementDto(
      id: id,
      userId: userId,
      heightCm: heightCm,
      weightKg: measurements.currentWeightKg,
      waistCm: measurements.waistCm,
      hipCm: measurements.hipCm,
      neckCm: measurements.neckCm,
      bodyFatPercentage: measurements.bodyFatPercentage,
      measuredAt: measuredAt ?? DateTime.now(),
    );
  }
}

/// DTO corresponding to backend `FitnessGoalResponse` schema.
@immutable
class FitnessGoalDto {
  const FitnessGoalDto({
    this.id,
    this.userId,
    required this.primaryGoal,
    this.activityLevel,
    required this.goalPace,
    this.targetWeightKg,
    this.targetDate,
    this.dailyCalorieTargetKcal,
    this.dailyProteinTargetGrams,
    this.dailyCarbsTargetGrams,
    this.dailyFatTargetGrams,
    this.dailyWaterTargetMl,
    this.targetsStatus = 'not_set',
    this.targetsConfirmedAt,
    this.useAdaptiveEnergyModel = true,
    this.includeLoggedWorkoutsInExpenditure = false,
    this.createdAt,
    this.updatedAt,
  });

  final String? id;
  final String? userId;
  final String primaryGoal;
  final String? activityLevel;
  final String goalPace;
  final double? targetWeightKg;
  final String? targetDate;
  final int? dailyCalorieTargetKcal;
  final int? dailyProteinTargetGrams;
  final int? dailyCarbsTargetGrams;
  final int? dailyFatTargetGrams;
  final int? dailyWaterTargetMl;
  final String targetsStatus;
  final DateTime? targetsConfirmedAt;
  final bool useAdaptiveEnergyModel;
  final bool includeLoggedWorkoutsInExpenditure;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory FitnessGoalDto.fromJson(Map<String, dynamic> json) {
    return FitnessGoalDto(
      id: json['id'] as String?,
      userId: json['user_id'] as String?,
      primaryGoal: (json['primary_goal'] as String?) ?? 'maintain_weight',
      activityLevel: json['activity_level'] as String?,
      goalPace: (json['goal_pace'] as String?) ?? 'steady',
      targetWeightKg: (json['target_weight_kg'] as num?)?.toDouble(),
      targetDate: json['target_date'] as String?,
      dailyCalorieTargetKcal: json['daily_calorie_target_kcal'] as int?,
      dailyProteinTargetGrams: json['daily_protein_target_grams'] as int?,
      dailyCarbsTargetGrams: json['daily_carbs_target_grams'] as int?,
      dailyFatTargetGrams: json['daily_fat_target_grams'] as int?,
      dailyWaterTargetMl: json['daily_water_target_ml'] as int?,
      targetsStatus: (json['targets_status'] as String?) ?? 'not_set',
      targetsConfirmedAt: json['targets_confirmed_at'] != null
          ? DateTime.tryParse(json['targets_confirmed_at'] as String)
          : null,
      useAdaptiveEnergyModel:
          (json['use_adaptive_energy_model'] as bool?) ?? true,
      includeLoggedWorkoutsInExpenditure:
          (json['include_logged_workouts_in_expenditure'] as bool?) ?? false,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      if (userId != null) 'user_id': userId,
      'primary_goal': primaryGoal,
      if (activityLevel != null) 'activity_level': activityLevel,
      'goal_pace': goalPace,
      if (targetWeightKg != null) 'target_weight_kg': targetWeightKg,
      if (targetDate != null) 'target_date': targetDate,
      if (dailyCalorieTargetKcal != null)
        'daily_calorie_target_kcal': dailyCalorieTargetKcal,
      if (dailyProteinTargetGrams != null)
        'daily_protein_target_grams': dailyProteinTargetGrams,
      if (dailyCarbsTargetGrams != null)
        'daily_carbs_target_grams': dailyCarbsTargetGrams,
      if (dailyFatTargetGrams != null)
        'daily_fat_target_grams': dailyFatTargetGrams,
      if (dailyWaterTargetMl != null)
        'daily_water_target_ml': dailyWaterTargetMl,
      'targets_status': targetsStatus,
      if (targetsConfirmedAt != null)
        'targets_confirmed_at': targetsConfirmedAt!.toIso8601String(),
      'use_adaptive_energy_model': useAdaptiveEnergyModel,
      'include_logged_workouts_in_expenditure':
          includeLoggedWorkoutsInExpenditure,
      if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
      if (updatedAt != null) 'updated_at': updatedAt!.toIso8601String(),
    };
  }

  /// Maps DTO to domain [FitnessGoalPreferences] model.
  FitnessGoalPreferences toDomain() {
    FitnessGoalType goal = FitnessGoalType.maintainWeight;
    for (final candidate in FitnessGoalType.values) {
      if (candidate.storageKey == primaryGoal) {
        goal = candidate;
        break;
      }
    }

    GoalPace pace = GoalPace.steady;
    for (final candidate in GoalPace.values) {
      if (candidate.storageKey == goalPace) {
        pace = candidate;
        break;
      }
    }

    return FitnessGoalPreferences(
      primaryGoal: goal,
      preferredPace: pace,
      targetWeightKg: targetWeightKg,
      targetDateIso: targetDate,
    );
  }

  /// Creates DTO from domain [FitnessGoalPreferences] model.
  static FitnessGoalDto fromDomain({
    required FitnessGoalPreferences preferences,
    ActivityLevel? activityLevel,
    String? id,
    String? userId,
    int? dailyCalorieTargetKcal,
    int? dailyProteinTargetGrams,
    int? dailyWaterTargetMl,
  }) {
    return FitnessGoalDto(
      id: id,
      userId: userId,
      primaryGoal: preferences.primaryGoal.storageKey,
      activityLevel: activityLevel?.storageKey,
      goalPace: preferences.preferredPace.storageKey,
      targetWeightKg: preferences.targetWeightKg,
      targetDate: preferences.targetDateIso,
      dailyCalorieTargetKcal: dailyCalorieTargetKcal,
      dailyProteinTargetGrams: dailyProteinTargetGrams,
      dailyWaterTargetMl: dailyWaterTargetMl,
      targetsStatus:
          dailyCalorieTargetKcal != null ? 'user_set' : 'not_set',
      targetsConfirmedAt:
          dailyCalorieTargetKcal != null ? DateTime.now() : null,
    );
  }
}

/// DTO corresponding to backend `UserSettingsResponse` schema.
@immutable
class UserSettingsDto {
  const UserSettingsDto({
    this.id,
    this.userId,
    required this.themePalette,
    required this.themeMode,
    required this.languageCode,
    this.kiboVisible = true,
    this.kiboContextualTipsEnabled = true,
    this.kiboCelebrationsEnabled = true,
    this.kiboPromptStyle = 'supportive',
    this.workoutRestTimerSoundEnabled = true,
    this.workoutDefaultRestSeconds = 90,
    this.hydrationRemindersEnabled = true,
    this.mealLoggingRemindersEnabled = true,
    this.aiProviderMode = 'system_default',
    this.aiByokKeyConfigured = false,
    this.createdAt,
    this.updatedAt,
  });

  final String? id;
  final String? userId;
  final String themePalette;
  final String themeMode;
  final String languageCode;
  final bool kiboVisible;
  final bool kiboContextualTipsEnabled;
  final bool kiboCelebrationsEnabled;
  final String kiboPromptStyle;
  final bool workoutRestTimerSoundEnabled;
  final int workoutDefaultRestSeconds;
  final bool hydrationRemindersEnabled;
  final bool mealLoggingRemindersEnabled;
  final String aiProviderMode;
  final bool aiByokKeyConfigured;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory UserSettingsDto.fromJson(Map<String, dynamic> json) {
    return UserSettingsDto(
      id: json['id'] as String?,
      userId: json['user_id'] as String?,
      themePalette: (json['theme_palette'] as String?) ?? 'amber_warm',
      themeMode: (json['theme_mode'] as String?) ?? 'light',
      languageCode: (json['language_code'] as String?) ?? 'en',
      kiboVisible: (json['kibo_visible'] as bool?) ?? true,
      kiboContextualTipsEnabled:
          (json['kibo_contextual_tips_enabled'] as bool?) ?? true,
      kiboCelebrationsEnabled:
          (json['kibo_celebrations_enabled'] as bool?) ?? true,
      kiboPromptStyle:
          (json['kibo_prompt_style'] as String?) ?? 'supportive',
      workoutRestTimerSoundEnabled:
          (json['workout_rest_timer_sound_enabled'] as bool?) ?? true,
      workoutDefaultRestSeconds:
          (json['workout_default_rest_seconds'] as int?) ?? 90,
      hydrationRemindersEnabled:
          (json['hydration_reminders_enabled'] as bool?) ?? true,
      mealLoggingRemindersEnabled:
          (json['meal_logging_reminders_enabled'] as bool?) ?? true,
      aiProviderMode:
          (json['ai_provider_mode'] as String?) ?? 'system_default',
      aiByokKeyConfigured:
          (json['ai_byok_key_configured'] as bool?) ?? false,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      if (userId != null) 'user_id': userId,
      'theme_palette': themePalette,
      'theme_mode': themeMode,
      'language_code': languageCode,
      'kibo_visible': kiboVisible,
      'kibo_contextual_tips_enabled': kiboContextualTipsEnabled,
      'kibo_celebrations_enabled': kiboCelebrationsEnabled,
      'kibo_prompt_style': kiboPromptStyle,
      'workout_rest_timer_sound_enabled': workoutRestTimerSoundEnabled,
      'workout_default_rest_seconds': workoutDefaultRestSeconds,
      'hydration_reminders_enabled': hydrationRemindersEnabled,
      'meal_logging_reminders_enabled': mealLoggingRemindersEnabled,
      'ai_provider_mode': aiProviderMode,
      'ai_byok_key_configured': aiByokKeyConfigured,
      if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
      if (updatedAt != null) 'updated_at': updatedAt!.toIso8601String(),
    };
  }
}

/// DTO corresponding to backend `OnboardingStatusResponse` schema.
@immutable
class OnboardingStatusDto {
  const OnboardingStatusDto({
    required this.isCompleted,
    this.completedAt,
    required this.hasProfile,
    required this.hasMeasurements,
    required this.hasFitnessGoals,
  });

  final bool isCompleted;
  final DateTime? completedAt;
  final bool hasProfile;
  final bool hasMeasurements;
  final bool hasFitnessGoals;

  factory OnboardingStatusDto.fromJson(Map<String, dynamic> json) {
    return OnboardingStatusDto(
      isCompleted: (json['is_completed'] as bool?) ?? false,
      completedAt: json['completed_at'] != null
          ? DateTime.tryParse(json['completed_at'] as String)
          : null,
      hasProfile: (json['has_profile'] as bool?) ?? false,
      hasMeasurements: (json['has_measurements'] as bool?) ?? false,
      hasFitnessGoals: (json['has_fitness_goals'] as bool?) ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'is_completed': isCompleted,
      if (completedAt != null) 'completed_at': completedAt!.toIso8601String(),
      'has_profile': hasProfile,
      'has_measurements': hasMeasurements,
      'has_fitness_goals': hasFitnessGoals,
    };
  }
}
