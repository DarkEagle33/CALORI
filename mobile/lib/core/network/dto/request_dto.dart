import 'package:flutter/foundation.dart';

/// Request DTOs for remote API mutations (POST, PUT, PATCH).
///
/// Designed explicitly to satisfy FastAPI / Pydantic `extra="forbid"` constraints:
/// - Excludes server-generated fields (`id`, `user_id`, `created_at`, `updated_at`, snapshot denormalizations).
/// - Enforces correct backend field keys and types.
/// - Preserves PATCH semantics: omitted optional fields are not sent unless explicitly provided.

// =============================================================================
// Profile & Settings Mutation Requests
// =============================================================================

@immutable
class ProfileUpdateRequestDto {
  const ProfileUpdateRequestDto({
    this.displayName,
    this.birthYear,
    this.biologicalSex,
    this.preferredLanguage,
    this.preferredThemePalette,
    this.preferredThemeMode,
  });

  final String? displayName;
  final int? birthYear;
  final String? biologicalSex;
  final String? preferredLanguage;
  final String? preferredThemePalette;
  final String? preferredThemeMode;

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (displayName != null) map['display_name'] = displayName;
    if (birthYear != null) map['birth_year'] = birthYear;
    if (biologicalSex != null) map['biological_sex'] = biologicalSex;
    if (preferredLanguage != null) map['preferred_language'] = preferredLanguage;
    if (preferredThemePalette != null) map['preferred_theme_palette'] = preferredThemePalette;
    if (preferredThemeMode != null) map['preferred_theme_mode'] = preferredThemeMode;
    return map;
  }
}

@immutable
class UserSettingsUpdateRequestDto {
  const UserSettingsUpdateRequestDto({
    this.preferredLanguage,
    this.preferredUnitSystem,
    this.preferredThemePalette,
    this.preferredThemeMode,
    this.kiboTone,
    this.kiboPersonalityEnabled,
    this.notificationsEnabled,
    this.notificationReminderTime,
    this.aiProviderPreference,
    this.analyticsSharingConsent,
  });

  final String? preferredLanguage;
  final String? preferredUnitSystem;
  final String? preferredThemePalette;
  final String? preferredThemeMode;
  final String? kiboTone;
  final bool? kiboPersonalityEnabled;
  final bool? notificationsEnabled;
  final String? notificationReminderTime;
  final String? aiProviderPreference;
  final bool? analyticsSharingConsent;

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (preferredLanguage != null) map['preferred_language'] = preferredLanguage;
    if (preferredUnitSystem != null) map['preferred_unit_system'] = preferredUnitSystem;
    if (preferredThemePalette != null) map['preferred_theme_palette'] = preferredThemePalette;
    if (preferredThemeMode != null) map['preferred_theme_mode'] = preferredThemeMode;
    if (kiboTone != null) map['kibo_tone'] = kiboTone;
    if (kiboPersonalityEnabled != null) map['kibo_personality_enabled'] = kiboPersonalityEnabled;
    if (notificationsEnabled != null) map['notifications_enabled'] = notificationsEnabled;
    if (notificationReminderTime != null) map['notification_reminder_time'] = notificationReminderTime;
    if (aiProviderPreference != null) map['ai_provider_preference'] = aiProviderPreference;
    if (analyticsSharingConsent != null) map['analytics_sharing_consent'] = analyticsSharingConsent;
    return map;
  }
}

@immutable
class BodyMeasurementCreateRequestDto {
  const BodyMeasurementCreateRequestDto({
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
  });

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

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{
      'height_cm': heightCm,
      'weight_kg': weightKg,
    };
    if (bodyFatPercentage != null) map['body_fat_percentage'] = bodyFatPercentage;
    if (waistCm != null) map['waist_cm'] = waistCm;
    if (hipCm != null) map['hip_cm'] = hipCm;
    if (chestCm != null) map['chest_cm'] = chestCm;
    if (neckCm != null) map['neck_cm'] = neckCm;
    if (armCm != null) map['arm_cm'] = armCm;
    if (thighCm != null) map['thigh_cm'] = thighCm;
    if (measuredAt != null) map['measured_at'] = measuredAt!.toUtc().toIso8601String();
    return map;
  }
}

@immutable
class FitnessGoalUpdateRequestDto {
  const FitnessGoalUpdateRequestDto({
    this.primaryGoal,
    this.targetWeightKg,
    this.weeklyWeightGoalKg,
    this.targetDate,
    this.calorieTarget,
    this.proteinTargetG,
    this.carbsTargetG,
    this.fatTargetG,
    this.pacePreference,
    this.dailyCalorieSurplusDeficit,
  });

  final String? primaryGoal;
  final double? targetWeightKg;
  final double? weeklyWeightGoalKg;
  final String? targetDate;
  final int? calorieTarget;
  final double? proteinTargetG;
  final double? carbsTargetG;
  final double? fatTargetG;
  final String? pacePreference;
  final int? dailyCalorieSurplusDeficit;

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (primaryGoal != null) map['goal_type'] = primaryGoal;
    if (targetWeightKg != null) map['target_weight_kg'] = targetWeightKg;
    if (weeklyWeightGoalKg != null) map['weekly_weight_goal_kg'] = weeklyWeightGoalKg;
    if (targetDate != null) map['target_date'] = targetDate;
    if (calorieTarget != null) map['calorie_target'] = calorieTarget;
    if (proteinTargetG != null) map['protein_target_g'] = proteinTargetG;
    if (carbsTargetG != null) map['carbs_target_g'] = carbsTargetG;
    if (fatTargetG != null) map['fat_target_g'] = fatTargetG;
    if (pacePreference != null) map['pace_preference'] = pacePreference;
    if (dailyCalorieSurplusDeficit != null) {
      map['daily_calorie_surplus_deficit'] = dailyCalorieSurplusDeficit;
    }
    return map;
  }
}

// =============================================================================
// Nutrition Mutation Requests
// =============================================================================

@immutable
class MealEntryCreateRequestDto {
  const MealEntryCreateRequestDto({
    required this.logDate,
    required this.mealType,
    required this.portionGrams,
    this.source = 'catalog',
    this.foodCatalogItemId,
    this.foodNameEn,
    this.foodNameTr,
    this.caloriesPer100g,
    this.proteinPer100g,
    this.carbsPer100g,
    this.fatPer100g,
    this.loggedAt,
    this.notes,
  });

  final String logDate;
  final String mealType;
  final double portionGrams;
  final String source;
  final String? foodCatalogItemId;
  final String? foodNameEn;
  final String? foodNameTr;
  final double? caloriesPer100g;
  final double? proteinPer100g;
  final double? carbsPer100g;
  final double? fatPer100g;
  final DateTime? loggedAt;
  final String? notes;

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{
      'log_date': logDate,
      'meal_type': mealType,
      'source': source,
      'portion_grams': portionGrams,
    };
    if (foodCatalogItemId != null) map['food_catalog_item_id'] = foodCatalogItemId;
    if (foodNameEn != null) map['food_name_en'] = foodNameEn;
    if (foodNameTr != null) map['food_name_tr'] = foodNameTr;
    if (caloriesPer100g != null) map['calories_per_100g'] = caloriesPer100g;
    if (proteinPer100g != null) map['protein_per_100g'] = proteinPer100g;
    if (carbsPer100g != null) map['carbs_per_100g'] = carbsPer100g;
    if (fatPer100g != null) map['fat_per_100g'] = fatPer100g;
    if (loggedAt != null) map['logged_at'] = loggedAt!.toUtc().toIso8601String();
    if (notes != null) map['notes'] = notes;
    return map;
  }
}

@immutable
class MealEntryUpdateRequestDto {
  const MealEntryUpdateRequestDto({
    this.portionGrams,
    this.mealType,
    this.loggedAt,
    this.notes,
  });

  final double? portionGrams;
  final String? mealType;
  final DateTime? loggedAt;
  final String? notes;

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (portionGrams != null) map['portion_grams'] = portionGrams;
    if (mealType != null) map['meal_type'] = mealType;
    if (loggedAt != null) map['logged_at'] = loggedAt!.toUtc().toIso8601String();
    if (notes != null) map['notes'] = notes;
    return map;
  }
}

@immutable
class MealEntryMoveRequestDto {
  const MealEntryMoveRequestDto({
    required this.destinationDate,
    this.destinationMealType,
  });

  final String destinationDate;
  final String? destinationMealType;

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{
      'destination_date': destinationDate,
    };
    if (destinationMealType != null) {
      map['destination_meal_type'] = destinationMealType;
    }
    return map;
  }
}

@immutable
class HydrationUpdateRequestDto {
  const HydrationUpdateRequestDto({
    required this.waterMl,
  });

  final int waterMl;

  Map<String, dynamic> toJson() => {
        'water_ml': waterMl,
      };
}

// =============================================================================
// Workout Mutation Requests
// =============================================================================

@immutable
class WorkoutSessionCreateRequestDto {
  const WorkoutSessionCreateRequestDto({
    required this.title,
    this.startedAt,
    this.notes,
  });

  final String title;
  final DateTime? startedAt;
  final String? notes;

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{
      'title': title,
    };
    if (startedAt != null) map['started_at'] = startedAt!.toUtc().toIso8601String();
    if (notes != null) map['notes'] = notes;
    return map;
  }
}

@immutable
class WorkoutSessionUpdateRequestDto {
  const WorkoutSessionUpdateRequestDto({
    this.title,
    this.activeDurationSeconds,
    this.notes,
  });

  final String? title;
  final int? activeDurationSeconds;
  final String? notes;

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (title != null) map['title'] = title;
    if (activeDurationSeconds != null) {
      map['active_duration_seconds'] = activeDurationSeconds;
    }
    if (notes != null) map['notes'] = notes;
    return map;
  }
}

@immutable
class WorkoutSessionCompleteRequestDto {
  const WorkoutSessionCompleteRequestDto({
    this.completedAt,
    this.activeDurationSeconds,
    this.notes,
  });

  final DateTime? completedAt;
  final int? activeDurationSeconds;
  final String? notes;

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (completedAt != null) {
      map['completed_at'] = completedAt!.toUtc().toIso8601String();
    }
    if (activeDurationSeconds != null) {
      map['active_duration_seconds'] = activeDurationSeconds;
    }
    if (notes != null) map['notes'] = notes;
    return map;
  }
}

@immutable
class WorkoutSetCreateRequestDto {
  const WorkoutSetCreateRequestDto({
    this.setNumber,
    this.setType = 'working',
    this.weightKg,
    this.reps,
    this.durationSeconds,
    this.rpe,
    this.restSecondsTarget,
    this.isCompleted = false,
    this.notes,
  });

  final int? setNumber;
  final String setType;
  final double? weightKg;
  final int? reps;
  final int? durationSeconds;
  final double? rpe;
  final int? restSecondsTarget;
  final bool isCompleted;
  final String? notes;

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{
      'set_type': setType,
      'is_completed': isCompleted,
    };
    if (setNumber != null) map['set_number'] = setNumber;
    if (weightKg != null) map['weight_kg'] = weightKg;
    if (reps != null) map['reps'] = reps;
    if (durationSeconds != null) map['duration_seconds'] = durationSeconds;
    if (rpe != null) map['rpe'] = rpe;
    if (restSecondsTarget != null) map['rest_seconds_target'] = restSecondsTarget;
    if (notes != null) map['notes'] = notes;
    return map;
  }
}

@immutable
class WorkoutSetUpdateRequestDto {
  const WorkoutSetUpdateRequestDto({
    this.setNumber,
    this.setType,
    this.weightKg,
    this.reps,
    this.durationSeconds,
    this.rpe,
    this.restSecondsTarget,
    this.isCompleted,
    this.notes,
  });

  final int? setNumber;
  final String? setType;
  final double? weightKg;
  final int? reps;
  final int? durationSeconds;
  final double? rpe;
  final int? restSecondsTarget;
  final bool? isCompleted;
  final String? notes;

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (setNumber != null) map['set_number'] = setNumber;
    if (setType != null) map['set_type'] = setType;
    if (weightKg != null) map['weight_kg'] = weightKg;
    if (reps != null) map['reps'] = reps;
    if (durationSeconds != null) map['duration_seconds'] = durationSeconds;
    if (rpe != null) map['rpe'] = rpe;
    if (restSecondsTarget != null) map['rest_seconds_target'] = restSecondsTarget;
    if (isCompleted != null) map['is_completed'] = isCompleted;
    if (notes != null) map['notes'] = notes;
    return map;
  }
}

// =============================================================================
// Analytics Mutation Requests
// =============================================================================

@immutable
class EnergyEstimateRequestDto {
  const EnergyEstimateRequestDto({
    required this.weightKg,
    required this.heightCm,
    required this.age,
    required this.biologicalSex,
    required this.activityLevel,
    this.bodyFatPercentage,
    this.calculationMethod = 'mifflin_st_jeor',
  });

  final double weightKg;
  final double heightCm;
  final int age;
  final String biologicalSex;
  final String activityLevel;
  final double? bodyFatPercentage;
  final String calculationMethod;

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{
      'weight_kg': weightKg,
      'height_cm': heightCm,
      'age': age,
      'biological_sex': biologicalSex,
      'activity_level': activityLevel,
      'calculation_method': calculationMethod,
    };
    if (bodyFatPercentage != null) {
      map['body_fat_percentage'] = bodyFatPercentage;
    }
    return map;
  }
}
