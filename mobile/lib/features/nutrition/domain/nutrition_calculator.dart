import 'package:flutter/foundation.dart';

import '../../onboarding/domain/onboarding_models.dart';
import 'nutrition_models.dart';

/// Pure deterministic nutrition calculation logic separated from UI presentation.
///
/// Rules:
/// - Scales calories and macronutrients strictly by `(portionGrams / 100.0)`.
/// - Excludes unconfirmed entries (`isConfirmed == false`) from confirmed meal and daily totals.
/// - Never invents missing food values or treats missing calorie targets as zero.
abstract final class NutritionCalculator {
  static const double minPortionGrams = 0.1;
  static const double maxPortionGrams = 5000.0;

  /// Rounds metric nutrition values to 1 decimal place for deterministic consistency.
  static double roundMetric(double value) {
    return (value * 10.0).roundToDouble() / 10.0;
  }

  /// Validates whether a user-entered gram portion is within realistic bounds.
  static bool isValidPortionGrams(double? portionGrams) {
    if (portionGrams == null || portionGrams.isNaN || portionGrams.isInfinite) {
      return false;
    }
    return portionGrams >= minPortionGrams && portionGrams <= maxPortionGrams;
  }

  /// Scales reference per-100g macronutrient values to the specified gram quantity.
  ///
  /// Returns [MacronutrientValues.zero] if [portionGrams] is less than or equal to 0.
  static MacronutrientValues scalePer100g(
    MacronutrientValues per100g,
    double portionGrams,
  ) {
    if (portionGrams <= 0 || portionGrams.isNaN || portionGrams.isInfinite) {
      return MacronutrientValues.zero;
    }
    final ratio = portionGrams / 100.0;
    return MacronutrientValues(
      caloriesKcal: roundMetric(per100g.caloriesKcal * ratio),
      proteinGrams: roundMetric(per100g.proteinGrams * ratio),
      carbsGrams: roundMetric(per100g.carbsGrams * ratio),
      fatGrams: roundMetric(per100g.fatGrams * ratio),
    );
  }

  /// Calculates nutrition for a [Food] at a specific [portionGrams].
  static MacronutrientValues calculateFoodPortion(
    Food food,
    double portionGrams,
  ) {
    return scalePer100g(food.nutritionPer100g, portionGrams);
  }

  /// Calculates total calories and macronutrients for a meal category.
  ///
  /// Unconfirmed items (`isConfirmed == false`) are strictly excluded so
  /// unconfirmed AI estimates never enter confirmed meal totals.
  static MacronutrientValues calculateMealTotals(Iterable<MealItem> items) {
    var total = MacronutrientValues.zero;
    for (final item in items) {
      if (!item.isConfirmed) {
        continue;
      }
      total = total + item.calculatedNutrition;
    }
    return total;
  }

  /// Calculates total confirmed daily calories and macronutrients across all meals.
  static MacronutrientValues calculateDailyTotals(Iterable<Meal> meals) {
    var total = MacronutrientValues.zero;
    for (final meal in meals) {
      total = total + meal.totals;
    }
    return total;
  }

  /// Calculates preview totals for a list of unconfirmed AI food drafts.
  static MacronutrientValues calculateDraftEstimateTotals(
    Iterable<AiDetectedFoodDraft> drafts,
  ) {
    var total = MacronutrientValues.zero;
    for (final draft in drafts) {
      total = total + draft.estimatedNutrition;
    }
    return total;
  }

  /// Calculates remaining calories when an actual target exists.
  ///
  /// Returns `null` when [optionalCalorieTargetKcal] is null so missing targets
  /// are never treated as zero.
  static double? calculateRemainingCalories({
    required double consumedCaloriesKcal,
    required double? optionalCalorieTargetKcal,
  }) {
    if (optionalCalorieTargetKcal == null) {
      return null;
    }
    return roundMetric(optionalCalorieTargetKcal - consumedCaloriesKcal);
  }
}

/// Computed daily calorie and macronutrient target budget derived from the user's
/// profile, body measurements, activity profile, and selected fitness goal.
@immutable
class DailyNutritionTargets {
  const DailyNutritionTargets({
    required this.caloriesKcal,
    required this.proteinGrams,
    required this.carbsGrams,
    required this.fatGrams,
  });

  final double caloriesKcal;
  final double proteinGrams;
  final double carbsGrams;
  final double fatGrams;
}

/// Deterministic daily calorie & macro target calculator based on onboarding profile.
abstract final class DailyNutritionTargetCalculator {
  static DailyNutritionTargets? calculateFromProfile({
    required OnboardingRecord? record,
    double? latestWeightKg,
    double? overrideCalorieTargetKcal,
    double? overrideProteinTargetGrams,
    double? overrideCarbsTargetGrams,
    double? overrideFatTargetGrams,
  }) {
    final hasOverrideCal =
        overrideCalorieTargetKcal != null && overrideCalorieTargetKcal > 0;
    if (record == null && !hasOverrideCal) {
      return null;
    }

    final weightKg = latestWeightKg ??
        record?.bodyMeasurements.currentWeightKg ??
        70.0;
    final targetWeightKg = record?.fitnessGoalPreferences.targetWeightKg;
    final goal = record?.fitnessGoalPreferences.primaryGoal ??
        FitnessGoalType.maintainWeight;
    final pace =
        record?.fitnessGoalPreferences.preferredPace ?? GoalPace.steady;
    final strategy =
        record?.fitnessGoalPreferences.effectiveWeightLossStrategy ??
            WeightLossStrategy.standard;

    final double targetCalories;
    if (hasOverrideCal) {
      targetCalories = overrideCalorieTargetKcal.roundToDouble();
    } else {
      final profile = record!.userProfile;
      final heightCm = profile.heightCm;
      final now = DateTime.now();
      int age = now.year - profile.birthYear;
      if (profile.dateOfBirth != null) {
        final dob = profile.dateOfBirth!;
        age = now.year - dob.year;
        if (now.month < dob.month ||
            (now.month == dob.month && now.day < dob.day)) {
          age -= 1;
        }
      }
      age = age.clamp(18, 100);

      // 1. Resting energy (BMR): Katch-McArdle if lean-mass with body fat %, else Mifflin-St Jeor
      final double bmr;
      final bodyFat = record.bodyMeasurements.bodyFatPercentage;
      if (profile.energyEstimationMethod ==
              EnergyEstimationMethod.leanMassBased &&
          bodyFat != null &&
          bodyFat > 3 &&
          bodyFat < 60) {
        final leanBodyMassKg = weightKg * (1.0 - (bodyFat / 100.0));
        bmr = 370.0 + (21.6 * leanBodyMassKg);
      } else {
        final sexOffset = switch (profile.biologicalSex) {
          BiologicalSex.male => 5.0,
          BiologicalSex.female => -161.0,
          null => -78.0,
        };
        bmr = (10.0 * weightKg) + (6.25 * heightCm) - (5.0 * age) + sexOffset;
      }

      // 2. Activity multiplier
      final activityMultiplier = _resolveActivityMultiplier(record);
      final tdee = bmr * activityMultiplier;

      // 3. Goal & strategy adjustment
      final double adjustment = switch (goal) {
        FitnessGoalType.loseWeight =>
          strategy == WeightLossStrategy.musclePreservation
              ? switch (pace) {
                  GoalPace.gradual => -300.0,
                  GoalPace.steady => -400.0,
                  GoalPace.focused => -500.0,
                }
              : switch (pace) {
                  GoalPace.gradual => -350.0,
                  GoalPace.steady => -500.0,
                  GoalPace.focused => -650.0,
                },
        FitnessGoalType.gainWeight => switch (pace) {
            GoalPace.gradual => 250.0,
            GoalPace.steady => 350.0,
            GoalPace.focused => 500.0,
          },
        FitnessGoalType.buildMuscle => switch (pace) {
            GoalPace.gradual => 200.0,
            GoalPace.steady => 300.0,
            GoalPace.focused => 400.0,
          },
        FitnessGoalType.maintainWeight ||
        FitnessGoalType.improveGeneralFitness =>
          0.0,
      };

      final minFloor = profile.biologicalSex == BiologicalSex.female
          ? 1200.0
          : (profile.biologicalSex == BiologicalSex.male ? 1500.0 : 1350.0);
      targetCalories = ((tdee + adjustment) < minFloor
              ? minFloor
              : (tdee + adjustment))
          .roundToDouble();
    }

    // 4. Protein target (g)
    // When losing weight with a lower target weight, scale protein off target weight
    // (approximating lean mass) so heavier users get a realistic, sustainable target (~1.8 g/kg total, ~2.15 g/kg target).
    final bool hasLowerTargetWeight = goal == FitnessGoalType.loseWeight &&
        targetWeightKg != null &&
        targetWeightKg >= 35.0 &&
        targetWeightKg < weightKg;
    final referenceWeightKg = hasLowerTargetWeight ? targetWeightKg : weightKg;

    double proteinGrams;
    if (overrideProteinTargetGrams != null && overrideProteinTargetGrams > 0) {
      proteinGrams = overrideProteinTargetGrams.roundToDouble();
    } else {
      final rawProtein = switch (goal) {
        FitnessGoalType.loseWeight =>
          strategy == WeightLossStrategy.musclePreservation
              ? (hasLowerTargetWeight ? targetWeightKg * 2.15 : weightKg * 1.85)
              : (hasLowerTargetWeight ? targetWeightKg * 1.8 : weightKg * 1.6),
        FitnessGoalType.buildMuscle => weightKg * 2.0,
        FitnessGoalType.gainWeight ||
        FitnessGoalType.maintainWeight ||
        FitnessGoalType.improveGeneralFitness =>
          weightKg * 1.6,
      };
      final maxProteinFromCalories = (targetCalories * 0.40) / 4.0;
      proteinGrams =
          rawProtein.clamp(50.0, maxProteinFromCalories).roundToDouble();
    }

    // 5. Fat target (g) — 26% of calories (28% for maintenance/fitness), min 0.75 g/kg reference weight
    final double fatGrams;
    if (overrideFatTargetGrams != null && overrideFatTargetGrams > 0) {
      fatGrams = overrideFatTargetGrams.roundToDouble();
    } else {
      final fatShare = (goal == FitnessGoalType.maintainWeight ||
              goal == FitnessGoalType.improveGeneralFitness)
          ? 0.28
          : 0.26;
      final fatFromShare = (targetCalories * fatShare) / 9.0;
      final minFat = referenceWeightKg * 0.75;
      final maxFat = ((targetCalories - (proteinGrams * 4.0)) * 0.65) / 9.0;
      fatGrams = (fatFromShare < minFat ? minFat : fatFromShare)
          .clamp(30.0, maxFat > 30.0 ? maxFat : 30.0)
          .roundToDouble();
    }

    // 6. Carbs target (g) — remaining calories (or explicit manual override)
    final double carbsGrams;
    if (overrideCarbsTargetGrams != null && overrideCarbsTargetGrams >= 0) {
      carbsGrams = overrideCarbsTargetGrams.roundToDouble();
    } else {
      final remainingForCarbs =
          targetCalories - (proteinGrams * 4.0) - (fatGrams * 9.0);
      carbsGrams =
          (remainingForCarbs > 0 ? remainingForCarbs / 4.0 : 0.0).roundToDouble();
    }

    return DailyNutritionTargets(
      caloriesKcal: targetCalories,
      proteinGrams: proteinGrams,
      carbsGrams: carbsGrams,
      fatGrams: fatGrams,
    );
  }

  static double _resolveActivityMultiplier(OnboardingRecord record) {
    if (record.activityLevel != null) {
      return switch (record.activityLevel!) {
        ActivityLevel.sedentary => 1.2,
        ActivityLevel.lightlyActive => 1.35,
        ActivityLevel.moderatelyActive => 1.45,
        ActivityLevel.veryActive => 1.6,
        ActivityLevel.extremelyActive => 1.75,
      };
    }

    final profile = record.activityProfile;
    final base = switch (profile.lifestyleActivityLevel) {
      LifestyleActivityLevel.mostlySitting => 1.2,
      LifestyleActivityLevel.lightlyActive => 1.25,
      LifestyleActivityLevel.mostlyStanding => 1.38,
      LifestyleActivityLevel.physicallyDemanding => 1.55,
    };

    var weeklyExerciseMinutes = 0;
    if (profile.resistanceDaysPerWeek > 0 &&
        profile.resistanceMinutesPerSession != null) {
      weeklyExerciseMinutes +=
          profile.resistanceDaysPerWeek * profile.resistanceMinutesPerSession!;
    }
    if (profile.cardioSessionsPerWeek > 0 &&
        profile.cardioMinutesPerSession != null) {
      weeklyExerciseMinutes +=
          profile.cardioSessionsPerWeek * profile.cardioMinutesPerSession!;
    }
    if (profile.walkingDaysPerWeek > 0 &&
        profile.walkingMinutesPerWalkingDay != null) {
      weeklyExerciseMinutes +=
          (profile.walkingDaysPerWeek *
                  profile.walkingMinutesPerWalkingDay! *
                  0.5)
              .round();
    }
    for (final sport in profile.otherSports) {
      weeklyExerciseMinutes += sport.sessionsPerWeek * sport.minutesPerSession;
    }

    final exerciseBonus = ((weeklyExerciseMinutes / 60.0) * 0.032).clamp(0.0, 0.35);
    return (base + exerciseBonus).clamp(1.2, 1.85);
  }
}
