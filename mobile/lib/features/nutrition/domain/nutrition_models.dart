import 'package:flutter/foundation.dart';

import 'image_acquisition_models.dart';
import 'nutrition_calculator.dart';

/// Four daily meal categories supported by CALORI.
enum MealCategory {
  breakfast,
  lunch,
  dinner,
  snacks,
}

/// Immutable macronutrient and energy values in metric units (kcal and grams).
@immutable
class MacronutrientValues {
  const MacronutrientValues({
    required this.caloriesKcal,
    required this.proteinGrams,
    required this.carbsGrams,
    required this.fatGrams,
  });

  static const MacronutrientValues zero = MacronutrientValues(
    caloriesKcal: 0,
    proteinGrams: 0,
    carbsGrams: 0,
    fatGrams: 0,
  );

  final double caloriesKcal;
  final double proteinGrams;
  final double carbsGrams;
  final double fatGrams;

  MacronutrientValues operator +(MacronutrientValues other) {
    return MacronutrientValues(
      caloriesKcal: NutritionCalculator.roundMetric(
        caloriesKcal + other.caloriesKcal,
      ),
      proteinGrams: NutritionCalculator.roundMetric(
        proteinGrams + other.proteinGrams,
      ),
      carbsGrams: NutritionCalculator.roundMetric(
        carbsGrams + other.carbsGrams,
      ),
      fatGrams: NutritionCalculator.roundMetric(
        fatGrams + other.fatGrams,
      ),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is MacronutrientValues &&
        other.caloriesKcal == caloriesKcal &&
        other.proteinGrams == proteinGrams &&
        other.carbsGrams == carbsGrams &&
        other.fatGrams == fatGrams;
  }

  @override
  int get hashCode =>
      Object.hash(caloriesKcal, proteinGrams, carbsGrams, fatGrams);
}

/// Reference serving definition for a food item in metric grams.
@immutable
class FoodServing {
  const FoodServing({
    required this.labelEn,
    required this.labelTr,
    required this.grams,
  });

  final String labelEn;
  final String labelTr;
  final double grams;

  String localizedLabel(String languageCode) {
    return languageCode == 'tr' ? labelTr : labelEn;
  }
}

/// Domain model representing a food entry in the catalog.
///
/// All nutrition reference values are stored per 100 grams (`nutritionPer100g`)
/// to enable deterministic gram-based scaling.
@immutable
class Food {
  const Food({
    required this.id,
    this.code,
    required this.nameEn,
    required this.nameTr,
    required this.nutritionPer100g,
    required this.defaultServing,
    this.category = 'general',
    this.isDevelopmentMockData = true,
  });

  static const Set<String> pieceBasedCodes = <String>{
    'out_kayseri_peynirli_sebzeli_pide',
    'out_kayseri_kiymali_pide',
    'out_lahmacun_rest',
  };

  final String id;
  final String? code;
  final String nameEn;
  final String nameTr;
  final MacronutrientValues nutritionPer100g;
  final FoodServing defaultServing;
  final String category;
  final bool isDevelopmentMockData;

  /// Whether this food defaults to piece-based (`adet`) portion selection
  /// instead of raw gram entry, converting `pieces * defaultServing.grams`.
  bool get isPieceBased {
    if (code != null && pieceBasedCodes.contains(code)) {
      return true;
    }
    final trLower = nameTr.toLowerCase();
    final enLower = nameEn.toLowerCase();
    return trLower.contains('(1 adet)') || enLower.contains('(1 piece)');
  }

  String localizedName(String languageCode) {
    return languageCode == 'tr' ? nameTr : nameEn;
  }
}

/// Single food entry within a meal category.
@immutable
class MealItem {
  const MealItem({
    required this.id,
    required this.food,
    required this.portionGrams,
    required this.category,
    required this.loggedAt,
    this.isConfirmed = true,
  });

  final String id;
  final Food food;
  final double portionGrams;
  final MealCategory category;
  final DateTime loggedAt;
  final bool isConfirmed;

  /// Deterministically scaled nutrition values for this item's gram portion.
  MacronutrientValues get calculatedNutrition =>
      NutritionCalculator.calculateFoodPortion(food, portionGrams);

  MealItem copyWith({
    String? id,
    Food? food,
    double? portionGrams,
    MealCategory? category,
    DateTime? loggedAt,
    bool? isConfirmed,
  }) {
    return MealItem(
      id: id ?? this.id,
      food: food ?? this.food,
      portionGrams: portionGrams ?? this.portionGrams,
      category: category ?? this.category,
      loggedAt: loggedAt ?? this.loggedAt,
      isConfirmed: isConfirmed ?? this.isConfirmed,
    );
  }
}

/// A meal category container (Breakfast, Lunch, Dinner, or Snacks) for a given day.
@immutable
class Meal {
  const Meal({
    required this.category,
    required this.items,
  });

  final MealCategory category;
  final List<MealItem> items;

  /// Only confirmed items contribute to meal totals.
  List<MealItem> get confirmedItems =>
      items.where((item) => item.isConfirmed).toList(growable: false);

  MacronutrientValues get totals =>
      NutritionCalculator.calculateMealTotals(items);

  bool get isEmpty => confirmedItems.isEmpty;
}

/// Complete daily nutrition state for a specific date (`YYYY-MM-DD`).
@immutable
class DailyNutritionSummary {
  const DailyNutritionSummary({
    required this.dateKey,
    this.loggingStatus = 'no_records',
    required this.mealsByCategory,
    required this.waterIntakeMl,
    this.optionalCalorieTargetKcal,
    this.optionalProteinTargetGrams,
  });

  final String dateKey;
  final String loggingStatus;
  final Map<MealCategory, Meal> mealsByCategory;
  final int waterIntakeMl;

  /// Optional daily calorie target. Null when no target has been configured.
  /// Never assumed to be zero when absent.
  final double? optionalCalorieTargetKcal;

  /// Optional daily protein target in grams. Null when no target has been configured.
  final double? optionalProteinTargetGrams;

  bool get isCompleted => loggingStatus == 'completed';
  bool get isConfirmedZero => loggingStatus == 'confirmed_zero';
  bool get isPartial => loggingStatus == 'partial';
  bool get isNoRecords => loggingStatus == 'no_records';

  int get totalMealItemsCount =>
      orderedMeals.fold(0, (sum, meal) => sum + meal.items.length);

  DailyNutritionSummary copyWith({
    String? dateKey,
    String? loggingStatus,
    Map<MealCategory, Meal>? mealsByCategory,
    int? waterIntakeMl,
    double? optionalCalorieTargetKcal,
    double? optionalProteinTargetGrams,
    bool clearCalorieTarget = false,
    bool clearProteinTarget = false,
  }) {
    return DailyNutritionSummary(
      dateKey: dateKey ?? this.dateKey,
      loggingStatus: loggingStatus ?? this.loggingStatus,
      mealsByCategory: mealsByCategory ?? this.mealsByCategory,
      waterIntakeMl: waterIntakeMl ?? this.waterIntakeMl,
      optionalCalorieTargetKcal: clearCalorieTarget
          ? null
          : (optionalCalorieTargetKcal ?? this.optionalCalorieTargetKcal),
      optionalProteinTargetGrams: clearProteinTarget
          ? null
          : (optionalProteinTargetGrams ?? this.optionalProteinTargetGrams),
    );
  }

  Meal mealForCategory(MealCategory category) {
    return mealsByCategory[category] ??
        Meal(category: category, items: const []);
  }

  List<Meal> get orderedMeals => [
    mealForCategory(MealCategory.breakfast),
    mealForCategory(MealCategory.lunch),
    mealForCategory(MealCategory.dinner),
    mealForCategory(MealCategory.snacks),
  ];

  MacronutrientValues get dailyTotals =>
      NutritionCalculator.calculateDailyTotals(orderedMeals);

  /// Remaining calories for the day, or `null` if no actual target exists.
  double? get remainingCaloriesKcal =>
      NutritionCalculator.calculateRemainingCalories(
        consumedCaloriesKcal: dailyTotals.caloriesKcal,
        optionalCalorieTargetKcal: optionalCalorieTargetKcal,
      );

  int get categoriesWithEntriesCount =>
      orderedMeals.where((meal) => !meal.isEmpty).length;
}

/// Draft food item detected during AI photo analysis prior to user confirmation.
@immutable
class AiDetectedFoodDraft {
  const AiDetectedFoodDraft({
    required this.id,
    required this.food,
    this.estimatedPortionGrams,
    this.rawFoodNameEn,
    this.rawFoodNameTr,
    this.preparationState = 'unknown',
    this.portionUnit = 'g',
    this.confidenceScore,
    this.uncertaintyNotes,
    this.candidateFoodCatalogItemId,
    this.matchStatus = 'exact',
    this.matchCandidates = const [],
  });

  final String id;
  final Food food;
  final double? estimatedPortionGrams;
  final String? rawFoodNameEn;
  final String? rawFoodNameTr;
  final String preparationState;
  final String portionUnit;
  final double? confidenceScore;
  final String? uncertaintyNotes;
  final String? candidateFoodCatalogItemId;
  final String matchStatus; // 'exact', 'fuzzy', 'unmatched'
  final List<Food> matchCandidates;

  bool get isPortionValid =>
      NutritionCalculator.isValidPortionGrams(estimatedPortionGrams);

  bool get isMatched =>
      matchStatus == 'exact' &&
      candidateFoodCatalogItemId != null &&
      candidateFoodCatalogItemId!.isNotEmpty;

  bool get isReadyToConfirm => isPortionValid && isMatched;

  MacronutrientValues get estimatedNutrition =>
      isReadyToConfirm && estimatedPortionGrams != null
          ? NutritionCalculator.calculateFoodPortion(food, estimatedPortionGrams!)
          : MacronutrientValues.zero;

  String localizedPreparationState(String languageCode) {
    switch (preparationState.toLowerCase()) {
      case 'raw':
        return languageCode == 'tr' ? 'Çiğ' : 'Raw';
      case 'cooked':
        return languageCode == 'tr' ? 'Pişmiş' : 'Cooked';
      case 'grilled':
        return languageCode == 'tr' ? 'Izgara' : 'Grilled';
      case 'fried':
        return languageCode == 'tr' ? 'Kızartılmış' : 'Fried';
      case 'steamed':
        return languageCode == 'tr' ? 'Buharda' : 'Steamed';
      case 'baked':
        return languageCode == 'tr' ? 'Fırında' : 'Baked';
      case 'boiled':
        return languageCode == 'tr' ? 'Haşlanmış' : 'Boiled';
      case 'roasted':
        return languageCode == 'tr' ? 'Kavrulmuş' : 'Roasted';
      default:
        return languageCode == 'tr' ? 'Standart' : 'Standard';
    }
  }

  String localizedMatchStatus(String languageCode) {
    switch (matchStatus.toLowerCase()) {
      case 'exact':
        return languageCode == 'tr' ? 'Tam Eşleşme' : 'Exact Match';
      case 'fuzzy':
        return languageCode == 'tr' ? 'Öneri' : 'Suggested';
      case 'unmatched':
      default:
        return languageCode == 'tr' ? 'Eşleşmedi' : 'Unmatched';
    }
  }

  AiDetectedFoodDraft copyWith({
    Food? food,
    double? estimatedPortionGrams,
    String? rawFoodNameEn,
    String? rawFoodNameTr,
    String? preparationState,
    String? portionUnit,
    double? confidenceScore,
    String? uncertaintyNotes,
    String? candidateFoodCatalogItemId,
    String? matchStatus,
    List<Food>? matchCandidates,
  }) {
    return AiDetectedFoodDraft(
      id: id,
      food: food ?? this.food,
      estimatedPortionGrams:
          estimatedPortionGrams ?? this.estimatedPortionGrams,
      rawFoodNameEn: rawFoodNameEn ?? this.rawFoodNameEn,
      rawFoodNameTr: rawFoodNameTr ?? this.rawFoodNameTr,
      preparationState: preparationState ?? this.preparationState,
      portionUnit: portionUnit ?? this.portionUnit,
      confidenceScore: confidenceScore ?? this.confidenceScore,
      uncertaintyNotes: uncertaintyNotes ?? this.uncertaintyNotes,
      candidateFoodCatalogItemId:
          candidateFoodCatalogItemId ?? this.candidateFoodCatalogItemId,
      matchStatus: matchStatus ?? this.matchStatus,
      matchCandidates: matchCandidates ?? this.matchCandidates,
    );
  }
}

/// Unconfirmed AI photo analysis result requiring explicit user review and confirmation.
@immutable
class AiFoodAnalysisEstimate {
  const AiFoodAnalysisEstimate({
    required this.id,
    required this.sourceType,
    required this.imageDescriptionEn,
    required this.imageDescriptionTr,
    required this.targetCategory,
    required this.detectedItems,
    this.isConfirmed = false,
    this.isDevelopmentMockEstimate = true,
    this.acquiredImage,
  });

  final String id;
  final String sourceType;
  final String imageDescriptionEn;
  final String imageDescriptionTr;
  final MealCategory targetCategory;
  final List<AiDetectedFoodDraft> detectedItems;
  final bool isConfirmed;
  final bool isDevelopmentMockEstimate;
  final AcquiredImage? acquiredImage;

  bool get canConfirm =>
      detectedItems.isNotEmpty &&
      detectedItems.every((item) => item.isReadyToConfirm);

  MacronutrientValues get totalEstimatedNutrition =>
      NutritionCalculator.calculateDraftEstimateTotals(detectedItems);

  String localizedImageDescription(String languageCode) {
    return languageCode == 'tr' ? imageDescriptionTr : imageDescriptionEn;
  }

  AiFoodAnalysisEstimate copyWith({
    MealCategory? targetCategory,
    List<AiDetectedFoodDraft>? detectedItems,
    bool? isConfirmed,
    AcquiredImage? acquiredImage,
  }) {
    return AiFoodAnalysisEstimate(
      id: id,
      sourceType: sourceType,
      imageDescriptionEn: imageDescriptionEn,
      imageDescriptionTr: imageDescriptionTr,
      targetCategory: targetCategory ?? this.targetCategory,
      detectedItems: detectedItems ?? this.detectedItems,
      isConfirmed: isConfirmed ?? this.isConfirmed,
      isDevelopmentMockEstimate: isDevelopmentMockEstimate,
      acquiredImage: acquiredImage ?? this.acquiredImage,
    );
  }
}
