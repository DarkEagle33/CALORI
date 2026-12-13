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
