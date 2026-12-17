import 'package:flutter/foundation.dart';

import '../../../features/nutrition/domain/nutrition_calculator.dart';
import '../../../features/nutrition/domain/nutrition_models.dart';
import 'json_numeric_parser.dart';

/// DTO corresponding to backend `FoodCatalogItemResponse` schema.
@immutable
class FoodCatalogItemDto {
  const FoodCatalogItemDto({
    required this.id,
    this.code,
    required this.nameEn,
    required this.nameTr,
    required this.category,
    required this.defaultPortionGrams,
    required this.caloriesPer100g,
    required this.proteinPer100g,
    required this.carbsPer100g,
    required this.fatPer100g,
    this.fiberPer100g,
    this.isVerified = true,
    this.isMockCatalogItem = false,
    this.createdByUserId,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String? code;
  final String nameEn;
  final String nameTr;
  final String category;
  final double defaultPortionGrams;
  final double caloriesPer100g;
  final double proteinPer100g;
  final double carbsPer100g;
  final double fatPer100g;
  final double? fiberPer100g;
  final bool isVerified;
  final bool isMockCatalogItem;
  final String? createdByUserId;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory FoodCatalogItemDto.fromJson(Map<String, dynamic> json) {
    return FoodCatalogItemDto(
      id: json['id'] as String,
      code: json['code'] as String?,
      nameEn: json['name_en'] as String,
      nameTr: json['name_tr'] as String,
      category: (json['category'] as String?) ?? 'general',
      defaultPortionGrams: parseRequiredDouble(
        json['default_portion_grams'],
        fieldName: 'default_portion_grams',
      ),
      caloriesPer100g: parseRequiredDouble(
        json['calories_per_100g'],
        fieldName: 'calories_per_100g',
      ),
      proteinPer100g: parseRequiredDouble(
        json['protein_per_100g'],
        fieldName: 'protein_per_100g',
      ),
      carbsPer100g: parseRequiredDouble(
        json['carbs_per_100g'],
        fieldName: 'carbs_per_100g',
      ),
      fatPer100g: parseRequiredDouble(
        json['fat_per_100g'],
        fieldName: 'fat_per_100g',
      ),
      fiberPer100g: parseNullableDouble(json['fiber_per_100g']),
      isVerified: (json['is_verified'] as bool?) ?? true,
      isMockCatalogItem: (json['is_mock_catalog_item'] as bool?) ?? false,
      createdByUserId: json['created_by_user_id'] as String?,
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
      'id': id,
      if (code != null) 'code': code,
      'name_en': nameEn,
      'name_tr': nameTr,
      'category': category,
      'default_portion_grams': defaultPortionGrams,
      'calories_per_100g': caloriesPer100g,
      'protein_per_100g': proteinPer100g,
      'carbs_per_100g': carbsPer100g,
      'fat_per_100g': fatPer100g,
      if (fiberPer100g != null) 'fiber_per_100g': fiberPer100g,
      'is_verified': isVerified,
      'is_mock_catalog_item': isMockCatalogItem,
      if (createdByUserId != null) 'created_by_user_id': createdByUserId,
      if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
      if (updatedAt != null) 'updated_at': updatedAt!.toIso8601String(),
    };
  }

  /// Converts DTO to domain [Food] model.
  Food toDomain() {
    final isPiece =
        (code != null && Food.pieceBasedCodes.contains(code)) ||
        nameTr.toLowerCase().contains('(1 adet)') ||
        nameEn.toLowerCase().contains('(1 piece)');
    final gramsRounded = defaultPortionGrams.round();
    return Food(
      id: id,
      code: code,
      nameEn: nameEn,
      nameTr: nameTr,
      nutritionPer100g: MacronutrientValues(
        caloriesKcal: caloriesPer100g,
        proteinGrams: proteinPer100g,
        carbsGrams: carbsPer100g,
        fatGrams: fatPer100g,
      ),
      defaultServing: FoodServing(
        labelEn: isPiece ? '1 piece (${gramsRounded}g)' : '${gramsRounded}g serving',
        labelTr: isPiece ? '1 adet (${gramsRounded}g)' : '${gramsRounded}g porsiyon',
        grams: defaultPortionGrams,
      ),
      category: category,
      isDevelopmentMockData: isMockCatalogItem,
    );
  }

  /// Creates DTO from domain [Food] model.
  static FoodCatalogItemDto fromDomain(Food food, {String category = 'general'}) {
    return FoodCatalogItemDto(
      id: food.id,
      code: food.code,
      nameEn: food.nameEn,
      nameTr: food.nameTr,
      category: category,
      defaultPortionGrams: food.defaultServing.grams,
      caloriesPer100g: food.nutritionPer100g.caloriesKcal,
      proteinPer100g: food.nutritionPer100g.proteinGrams,
      carbsPer100g: food.nutritionPer100g.carbsGrams,
      fatPer100g: food.nutritionPer100g.fatGrams,
      isMockCatalogItem: food.isDevelopmentMockData,
    );
  }
}

/// DTO corresponding to backend `MealEntryResponse` schema.
@immutable
class MealEntryDto {
  const MealEntryDto({
    required this.id,
    required this.nutritionDayId,
    required this.userId,
    required this.mealType,
    required this.source,
    this.foodCatalogItemId,
    this.aiFoodAnalysisId,
    required this.foodNameEnSnapshot,
    required this.foodNameTrSnapshot,
    required this.portionGrams,
    required this.caloriesKcalSnapshot,
    required this.proteinGramsSnapshot,
    required this.carbsGramsSnapshot,
    required this.fatGramsSnapshot,
    required this.loggedAt,
    this.notes,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String nutritionDayId;
  final String userId;
  final String mealType;
  final String source;
  final String? foodCatalogItemId;
  final String? aiFoodAnalysisId;
  final String foodNameEnSnapshot;
  final String foodNameTrSnapshot;
  final double portionGrams;
  final double caloriesKcalSnapshot;
  final double proteinGramsSnapshot;
  final double carbsGramsSnapshot;
  final double fatGramsSnapshot;
  final DateTime loggedAt;
  final String? notes;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory MealEntryDto.fromJson(Map<String, dynamic> json) {
    return MealEntryDto(
      id: json['id'] as String,
      nutritionDayId: json['nutrition_day_id'] as String,
      userId: json['user_id'] as String,
      mealType: json['meal_type'] as String,
      source: (json['source'] as String?) ?? 'catalog',
      foodCatalogItemId: json['food_catalog_item_id'] as String?,
      aiFoodAnalysisId: json['ai_food_analysis_id'] as String?,
      foodNameEnSnapshot: json['food_name_en_snapshot'] as String,
      foodNameTrSnapshot: json['food_name_tr_snapshot'] as String,
      portionGrams: parseRequiredDouble(
        json['portion_grams'],
        fieldName: 'portion_grams',
      ),
      caloriesKcalSnapshot: parseRequiredDouble(
        json['calories_kcal_snapshot'],
        fieldName: 'calories_kcal_snapshot',
      ),
      proteinGramsSnapshot: parseRequiredDouble(
        json['protein_grams_snapshot'],
        fieldName: 'protein_grams_snapshot',
      ),
      carbsGramsSnapshot: parseRequiredDouble(
        json['carbs_grams_snapshot'],
        fieldName: 'carbs_grams_snapshot',
      ),
      fatGramsSnapshot: parseRequiredDouble(
        json['fat_grams_snapshot'],
        fieldName: 'fat_grams_snapshot',
      ),
      loggedAt: DateTime.parse(json['logged_at'] as String),
      notes: json['notes'] as String?,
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
      'id': id,
      'nutrition_day_id': nutritionDayId,
      'user_id': userId,
      'meal_type': mealType,
      'source': source,
      if (foodCatalogItemId != null)
        'food_catalog_item_id': foodCatalogItemId,
      if (aiFoodAnalysisId != null)
        'ai_food_analysis_id': aiFoodAnalysisId,
      'food_name_en_snapshot': foodNameEnSnapshot,
      'food_name_tr_snapshot': foodNameTrSnapshot,
      'portion_grams': portionGrams,
      'calories_kcal_snapshot': caloriesKcalSnapshot,
      'protein_grams_snapshot': proteinGramsSnapshot,
      'carbs_grams_snapshot': carbsGramsSnapshot,
      'fat_grams_snapshot': fatGramsSnapshot,
      'logged_at': loggedAt.toIso8601String(),
      if (notes != null) 'notes': notes,
      if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
      if (updatedAt != null) 'updated_at': updatedAt!.toIso8601String(),
    };
  }

  /// Maps DTO to domain [MealItem] model.
  MealItem toDomain([Food? catalogFood]) {
    MealCategory category = MealCategory.lunch;
    for (final c in MealCategory.values) {
      if (c.name.toLowerCase() == mealType.toLowerCase()) {
        category = c;
        break;
      }
    }

    final double factor = portionGrams > 0 ? (100.0 / portionGrams) : 1.0;
    final fallbackFood = Food(
      id: foodCatalogItemId ?? id,
      nameEn: foodNameEnSnapshot,
      nameTr: foodNameTrSnapshot,
      nutritionPer100g: MacronutrientValues(
        caloriesKcal: NutritionCalculator.roundMetric(caloriesKcalSnapshot * factor),
        proteinGrams: NutritionCalculator.roundMetric(proteinGramsSnapshot * factor),
        carbsGrams: NutritionCalculator.roundMetric(carbsGramsSnapshot * factor),
        fatGrams: NutritionCalculator.roundMetric(fatGramsSnapshot * factor),
      ),
      defaultServing: FoodServing(
        labelEn: '${portionGrams.round()}g',
        labelTr: '${portionGrams.round()}g',
        grams: portionGrams,
      ),
    );

    return MealItem(
      id: id,
      food: catalogFood ?? fallbackFood,
      portionGrams: portionGrams,
      category: category,
      loggedAt: loggedAt,
      isConfirmed: true,
    );
  }

  /// Creates DTO from domain [MealItem] model.
  static MealEntryDto fromDomain({
    required MealItem item,
    required String nutritionDayId,
    required String userId,
    String source = 'catalog',
  }) {
    final nutrition = item.calculatedNutrition;
    return MealEntryDto(
      id: item.id,
      nutritionDayId: nutritionDayId,
      userId: userId,
      mealType: item.category.name,
      source: source,
      foodCatalogItemId: item.food.id,
      foodNameEnSnapshot: item.food.nameEn,
      foodNameTrSnapshot: item.food.nameTr,
      portionGrams: item.portionGrams,
      caloriesKcalSnapshot: nutrition.caloriesKcal,
      proteinGramsSnapshot: nutrition.proteinGrams,
      carbsGramsSnapshot: nutrition.carbsGrams,
      fatGramsSnapshot: nutrition.fatGrams,
      loggedAt: item.loggedAt,
    );
  }
}

/// DTO corresponding to backend `MealTypeSummary` schema.
@immutable
class MealTypeSummaryDto {
  const MealTypeSummaryDto({
    required this.mealType,
    required this.itemCount,
    required this.caloriesKcal,
    required this.proteinGrams,
    required this.carbsGrams,
    required this.fatGrams,
    this.items = const [],
  });

  final String mealType;
  final int itemCount;
  final double caloriesKcal;
  final double proteinGrams;
  final double carbsGrams;
  final double fatGrams;
  final List<MealEntryDto> items;

  factory MealTypeSummaryDto.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    final itemList = <MealEntryDto>[];
    if (rawItems is List) {
      for (final item in rawItems) {
        if (item is Map<String, dynamic>) {
          itemList.add(MealEntryDto.fromJson(item));
        }
      }
    }

    return MealTypeSummaryDto(
      mealType: json['meal_type'] as String,
      itemCount: parseNullableInt(json['item_count']) ?? itemList.length,
      caloriesKcal: parseRequiredDouble(
        json['calories_kcal'],
        fieldName: 'calories_kcal',
        fallback: 0.0,
      ),
      proteinGrams: parseRequiredDouble(
        json['protein_grams'],
        fieldName: 'protein_grams',
        fallback: 0.0,
      ),
      carbsGrams: parseRequiredDouble(
        json['carbs_grams'],
        fieldName: 'carbs_grams',
        fallback: 0.0,
      ),
      fatGrams: parseRequiredDouble(
        json['fat_grams'],
        fieldName: 'fat_grams',
        fallback: 0.0,
      ),
      items: itemList,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'meal_type': mealType,
      'item_count': itemCount,
      'calories_kcal': caloriesKcal,
      'protein_grams': proteinGrams,
      'carbs_grams': carbsGrams,
      'fat_grams': fatGrams,
      'items': items.map((e) => e.toJson()).toList(),
    };
  }
}

/// DTO corresponding to backend `DailyNutritionSummaryResponse` schema.
@immutable
class DailyNutritionSummaryDto {
  const DailyNutritionSummaryDto({
    required this.logDate,
    this.loggingStatus = 'no_records',
    required this.totalCaloriesKcal,
    required this.totalProteinGrams,
    required this.totalCarbsGrams,
    required this.totalFatGrams,
    this.totalFiberGrams,
    required this.mealCount,
    required this.categoriesWithEntriesCount,
    required this.breakdownByMealType,
    this.targetCaloriesKcal,
    this.targetProteinGrams,
    this.targetCarbsGrams,
    this.targetFatGrams,
    this.remainingCaloriesKcal,
    this.remainingProteinGrams,
    this.remainingCarbsGrams,
    this.remainingFatGrams,
    required this.waterIntakeMl,
    this.targetWaterMl,
  });

  final String logDate;
  final String loggingStatus;
  final double totalCaloriesKcal;
  final double totalProteinGrams;
  final double totalCarbsGrams;
  final double totalFatGrams;
  final double? totalFiberGrams;
  final int mealCount;
  final int categoriesWithEntriesCount;
  final Map<String, MealTypeSummaryDto> breakdownByMealType;
  final int? targetCaloriesKcal;
  final int? targetProteinGrams;
  final int? targetCarbsGrams;
  final int? targetFatGrams;
  final double? remainingCaloriesKcal;
  final double? remainingProteinGrams;
  final double? remainingCarbsGrams;
  final double? remainingFatGrams;
  final int waterIntakeMl;
  final int? targetWaterMl;

  factory DailyNutritionSummaryDto.fromJson(Map<String, dynamic> json) {
    final breakdown = <String, MealTypeSummaryDto>{};
    final rawBreakdown = json['breakdown_by_meal_type'];
    if (rawBreakdown is Map<String, dynamic>) {
      rawBreakdown.forEach((k, v) {
        if (v is Map<String, dynamic>) {
          breakdown[k] = MealTypeSummaryDto.fromJson(v);
        }
      });
    }

    return DailyNutritionSummaryDto(
      logDate: json['log_date'] as String,
      loggingStatus: (json['logging_status'] as String?) ?? 'no_records',
      totalCaloriesKcal: parseRequiredDouble(
        json['total_calories_kcal'],
        fieldName: 'total_calories_kcal',
        fallback: 0.0,
      ),
      totalProteinGrams: parseRequiredDouble(
        json['total_protein_grams'],
        fieldName: 'total_protein_grams',
        fallback: 0.0,
      ),
      totalCarbsGrams: parseRequiredDouble(
        json['total_carbs_grams'],
        fieldName: 'total_carbs_grams',
        fallback: 0.0,
      ),
      totalFatGrams: parseRequiredDouble(
        json['total_fat_grams'],
        fieldName: 'total_fat_grams',
        fallback: 0.0,
      ),
      totalFiberGrams: parseNullableDouble(json['total_fiber_grams']),
      mealCount: parseRequiredInt(
        json['meal_count'],
        fieldName: 'meal_count',
        fallback: 0,
      ),
      categoriesWithEntriesCount: parseRequiredInt(
        json['categories_with_entries_count'],
        fieldName: 'categories_with_entries_count',
        fallback: 0,
      ),
      breakdownByMealType: breakdown,
      targetCaloriesKcal: parseNullableInt(json['target_calories_kcal']),
      targetProteinGrams: parseNullableInt(json['target_protein_grams']),
      targetCarbsGrams: parseNullableInt(json['target_carbs_grams']),
      targetFatGrams: parseNullableInt(json['target_fat_grams']),
      remainingCaloriesKcal:
          parseNullableDouble(json['remaining_calories_kcal']),
      remainingProteinGrams:
          parseNullableDouble(json['remaining_protein_grams']),
      remainingCarbsGrams:
          parseNullableDouble(json['remaining_carbs_grams']),
      remainingFatGrams:
          parseNullableDouble(json['remaining_fat_grams']),
      waterIntakeMl: parseRequiredInt(
        json['water_intake_ml'],
        fieldName: 'water_intake_ml',
        fallback: 0,
      ),
      targetWaterMl: parseNullableInt(json['target_water_ml']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'log_date': logDate,
      'logging_status': loggingStatus,
      'total_calories_kcal': totalCaloriesKcal,
      'total_protein_grams': totalProteinGrams,
      'total_carbs_grams': totalCarbsGrams,
      'total_fat_grams': totalFatGrams,
      if (totalFiberGrams != null) 'total_fiber_grams': totalFiberGrams,
      'meal_count': mealCount,
      'categories_with_entries_count': categoriesWithEntriesCount,
      'breakdown_by_meal_type':
          breakdownByMealType.map((k, v) => MapEntry(k, v.toJson())),
      if (targetCaloriesKcal != null)
        'target_calories_kcal': targetCaloriesKcal,
      if (targetProteinGrams != null)
        'target_protein_grams': targetProteinGrams,
      if (targetCarbsGrams != null)
        'target_carbs_grams': targetCarbsGrams,
      if (targetFatGrams != null) 'target_fat_grams': targetFatGrams,
      if (remainingCaloriesKcal != null)
        'remaining_calories_kcal': remainingCaloriesKcal,
      if (remainingProteinGrams != null)
        'remaining_protein_grams': remainingProteinGrams,
      if (remainingCarbsGrams != null)
        'remaining_carbs_grams': remainingCarbsGrams,
      if (remainingFatGrams != null)
        'remaining_fat_grams': remainingFatGrams,
      'water_intake_ml': waterIntakeMl,
      if (targetWaterMl != null) 'target_water_ml': targetWaterMl,
    };
  }

  /// Maps DTO to domain [DailyNutritionSummary] model.
  DailyNutritionSummary toDomain() {
    final mealsMap = <MealCategory, Meal>{};

    for (final category in MealCategory.values) {
      final summary = breakdownByMealType[category.name];
      final items = summary?.items.map((e) => e.toDomain()).toList() ?? [];
      mealsMap[category] = Meal(
        category: category,
        items: items,
      );
    }

    return DailyNutritionSummary(
      dateKey: logDate,
      loggingStatus: loggingStatus,
      mealsByCategory: mealsMap,
      waterIntakeMl: waterIntakeMl,
      optionalCalorieTargetKcal: targetCaloriesKcal?.toDouble(),
      optionalProteinTargetGrams: targetProteinGrams?.toDouble(),
    );
  }
}

/// DTO corresponding to backend `NutritionDayDetailResponse` schema.
@immutable
class NutritionDayDetailDto {
  const NutritionDayDetailDto({
    this.id,
    required this.logDate,
    this.loggingStatus = 'no_records',
    required this.waterMl,
    required this.meals,
    this.notes,
    this.targetCaloriesKcal,
    this.targetProteinGrams,
  });

  final String? id;
  final String logDate;
  final String loggingStatus;
  final int waterMl;
  final List<MealEntryDto> meals;
  final String? notes;
  final int? targetCaloriesKcal;
  final int? targetProteinGrams;

  factory NutritionDayDetailDto.fromJson(Map<String, dynamic> json) {
    final rawMeals = json['meals'] as List<dynamic>? ?? [];
    return NutritionDayDetailDto(
      id: json['id'] as String?,
      logDate: json['log_date'] as String,
      loggingStatus: (json['logging_status'] as String?) ?? 'no_records',
      waterMl: parseRequiredInt(
        json['water_ml'],
        fieldName: 'water_ml',
        fallback: 0,
      ),
      meals: rawMeals
          .whereType<Map<String, dynamic>>()
          .map((m) => MealEntryDto.fromJson(m))
          .toList(),
      notes: json['notes'] as String?,
      targetCaloriesKcal: parseNullableInt(json['target_calories_kcal']),
      targetProteinGrams: parseNullableInt(json['target_protein_grams']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      'log_date': logDate,
      'logging_status': loggingStatus,
      'water_ml': waterMl,
      'meals': meals.map((m) => m.toJson()).toList(),
      if (notes != null) 'notes': notes,
      if (targetCaloriesKcal != null) 'target_calories_kcal': targetCaloriesKcal,
      if (targetProteinGrams != null) 'target_protein_grams': targetProteinGrams,
    };
  }
}

/// DTO corresponding to backend `HydrationResponse` schema.
@immutable
class HydrationLogDto {
  const HydrationLogDto({
    required this.logDate,
    required this.waterMl,
    this.targetWaterMl,
  });

  final String logDate;
  final int waterMl;
  final int? targetWaterMl;

  factory HydrationLogDto.fromJson(Map<String, dynamic> json) {
    return HydrationLogDto(
      logDate: json['log_date'] as String,
      waterMl: parseRequiredInt(
        json['water_ml'],
        fieldName: 'water_ml',
        fallback: 0,
      ),
      targetWaterMl: parseNullableInt(json['target_water_ml']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'log_date': logDate,
      'water_ml': waterMl,
      if (targetWaterMl != null) 'target_water_ml': targetWaterMl,
    };
  }
}

/// DTO corresponding to backend `CatalogMatchCandidateResponse` schema.
@immutable
class CatalogMatchCandidateDto {
  const CatalogMatchCandidateDto({
    required this.foodCatalogItemId,
    required this.nameEn,
    required this.nameTr,
    required this.category,
    required this.defaultPortionGrams,
    required this.caloriesPer100g,
    required this.proteinPer100g,
    required this.carbsPer100g,
    required this.fatPer100g,
    this.fiberPer100g,
    this.isVerified = true,
    required this.matchScore,
    required this.matchType,
  });

  final String foodCatalogItemId;
  final String nameEn;
  final String nameTr;
  final String category;
  final double defaultPortionGrams;
  final double caloriesPer100g;
  final double proteinPer100g;
  final double carbsPer100g;
  final double fatPer100g;
  final double? fiberPer100g;
  final bool isVerified;
  final double matchScore;
  final String matchType; // 'exact', 'fuzzy', 'unmatched'

  factory CatalogMatchCandidateDto.fromJson(Map<String, dynamic> json) {
    return CatalogMatchCandidateDto(
      foodCatalogItemId: json['food_catalog_item_id'] as String,
      nameEn: json['name_en'] as String,
      nameTr: json['name_tr'] as String,
      category: (json['category'] as String?) ?? 'general',
      defaultPortionGrams: parseRequiredDouble(
        json['default_portion_grams'],
        fieldName: 'default_portion_grams',
      ),
      caloriesPer100g: parseRequiredDouble(
        json['calories_per_100g'],
        fieldName: 'calories_per_100g',
      ),
      proteinPer100g: parseRequiredDouble(
        json['protein_per_100g'],
        fieldName: 'protein_per_100g',
      ),
      carbsPer100g: parseRequiredDouble(
        json['carbs_per_100g'],
        fieldName: 'carbs_per_100g',
      ),
      fatPer100g: parseRequiredDouble(
        json['fat_per_100g'],
        fieldName: 'fat_per_100g',
      ),
      fiberPer100g: parseNullableDouble(json['fiber_per_100g']),
      isVerified: (json['is_verified'] as bool?) ?? true,
      matchScore: parseRequiredDouble(
        json['match_score'],
        fieldName: 'match_score',
      ),
      matchType: (json['match_type'] as String?) ?? 'unmatched',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'food_catalog_item_id': foodCatalogItemId,
      'name_en': nameEn,
      'name_tr': nameTr,
      'category': category,
      'default_portion_grams': defaultPortionGrams,
      'calories_per_100g': caloriesPer100g,
      'protein_per_100g': proteinPer100g,
      'carbs_per_100g': carbsPer100g,
      'fat_per_100g': fatPer100g,
      if (fiberPer100g != null) 'fiber_per_100g': fiberPer100g,
      'is_verified': isVerified,
      'match_score': matchScore,
      'match_type': matchType,
    };
  }

  Food toFood() {
    return Food(
      id: foodCatalogItemId,
      nameEn: nameEn,
      nameTr: nameTr,
      nutritionPer100g: MacronutrientValues(
        caloriesKcal: caloriesPer100g,
        proteinGrams: proteinPer100g,
        carbsGrams: carbsPer100g,
        fatGrams: fatPer100g,
      ),
      defaultServing: FoodServing(
        labelEn: '${defaultPortionGrams.round()}g',
        labelTr: '${defaultPortionGrams.round()}g',
        grams: defaultPortionGrams,
      ),
      category: category,
      isDevelopmentMockData: false,
    );
  }
}

/// DTO corresponding to backend `AIDetectedFoodItemResponse` schema.
@immutable
class AIDetectedFoodItemDto {
  const AIDetectedFoodItemDto({
    required this.id,
    required this.aiFoodAnalysisId,
    required this.foodNameEn,
    required this.foodNameTr,
    this.description,
    this.estimatedPortionQuantity,
    this.portionUnit = 'unknown',
    this.estimatedGrams,
    this.preparationState = 'unknown',
    this.confidenceScore,
    this.uncertaintyNotes,
    this.candidateFoodCatalogItemId,
    this.candidateFoodCatalogItem,
    this.matchCandidates = const [],
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String aiFoodAnalysisId;
  final String foodNameEn;
  final String foodNameTr;
  final String? description;
  final double? estimatedPortionQuantity;
  final String portionUnit;
  final double? estimatedGrams;
  final String preparationState;
  final double? confidenceScore;
  final String? uncertaintyNotes;
  final String? candidateFoodCatalogItemId;
  final FoodCatalogItemDto? candidateFoodCatalogItem;
  final List<CatalogMatchCandidateDto> matchCandidates;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory AIDetectedFoodItemDto.fromJson(Map<String, dynamic> json) {
    return AIDetectedFoodItemDto(
      id: json['id'] as String,
      aiFoodAnalysisId: json['ai_food_analysis_id'] as String,
      foodNameEn: json['food_name_en'] as String,
      foodNameTr: json['food_name_tr'] as String,
      description: json['description'] as String?,
      estimatedPortionQuantity: parseNullableDouble(json['estimated_portion_quantity']),
      portionUnit: (json['portion_unit'] as String?) ?? 'unknown',
      estimatedGrams: parseNullableDouble(json['estimated_grams']),
      preparationState: (json['preparation_state'] as String?) ?? 'unknown',
      confidenceScore: parseNullableDouble(json['confidence_score']),
      uncertaintyNotes: json['uncertainty_notes'] as String?,
      candidateFoodCatalogItemId: json['candidate_food_catalog_item_id'] as String?,
      candidateFoodCatalogItem: json['candidate_food_catalog_item'] != null
          ? FoodCatalogItemDto.fromJson(
              json['candidate_food_catalog_item'] as Map<String, dynamic>,
            )
          : null,
      matchCandidates: json['match_candidates'] is List
          ? (json['match_candidates'] as List)
              .whereType<Map<String, dynamic>>()
              .map((c) => CatalogMatchCandidateDto.fromJson(c))
              .toList()
          : const [],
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
      'id': id,
      'ai_food_analysis_id': aiFoodAnalysisId,
      'food_name_en': foodNameEn,
      'food_name_tr': foodNameTr,
      if (description != null) 'description': description,
      if (estimatedPortionQuantity != null)
        'estimated_portion_quantity': estimatedPortionQuantity,
      'portion_unit': portionUnit,
      if (estimatedGrams != null) 'estimated_grams': estimatedGrams,
      'preparation_state': preparationState,
      if (confidenceScore != null) 'confidence_score': confidenceScore,
      if (uncertaintyNotes != null) 'uncertainty_notes': uncertaintyNotes,
      if (candidateFoodCatalogItemId != null)
        'candidate_food_catalog_item_id': candidateFoodCatalogItemId,
      if (candidateFoodCatalogItem != null)
        'candidate_food_catalog_item': candidateFoodCatalogItem!.toJson(),
      'match_candidates': matchCandidates.map((c) => c.toJson()).toList(),
      if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
      if (updatedAt != null) 'updated_at': updatedAt!.toIso8601String(),
    };
  }

  /// Converts to domain [AiDetectedFoodDraft] using resolved catalog item or candidates.
  AiDetectedFoodDraft toDraft() {
    final Food food;
    final String status;
    final String? resolvedCatalogId;

    if (candidateFoodCatalogItem != null) {
      food = candidateFoodCatalogItem!.toDomain();
      status = 'exact';
      resolvedCatalogId = candidateFoodCatalogItem!.id;
    } else if (candidateFoodCatalogItemId != null &&
        candidateFoodCatalogItemId!.isNotEmpty) {
      final matchedCandidate = matchCandidates.cast<CatalogMatchCandidateDto?>().firstWhere(
        (c) => c != null && c.foodCatalogItemId == candidateFoodCatalogItemId,
        orElse: () => null,
      );
      food = matchedCandidate?.toFood() ??
          Food(
            id: candidateFoodCatalogItemId!,
            nameEn: foodNameEn,
            nameTr: foodNameTr,
            nutritionPer100g: MacronutrientValues.zero,
            defaultServing: FoodServing(
              labelEn: '${(estimatedGrams ?? 100.0).round()}g',
              labelTr: '${(estimatedGrams ?? 100.0).round()}g',
              grams: estimatedGrams ?? 100.0,
            ),
            isDevelopmentMockData: false,
          );
      status = 'exact';
      resolvedCatalogId = candidateFoodCatalogItemId;
    } else {
      // Unresolved or fuzzy suggestions only — cannot auto-confirm without explicit user selection!
      food = Food(
        id: '',
        nameEn: foodNameEn,
        nameTr: foodNameTr,
        nutritionPer100g: MacronutrientValues.zero,
        defaultServing: FoodServing(
          labelEn: '${(estimatedGrams ?? 100.0).round()}g',
          labelTr: '${(estimatedGrams ?? 100.0).round()}g',
          grams: estimatedGrams ?? 100.0,
        ),
        isDevelopmentMockData: false,
      );
      status = matchCandidates.isNotEmpty
          ? matchCandidates.first.matchType
          : 'unmatched';
      resolvedCatalogId = null;
    }

    return AiDetectedFoodDraft(
      id: id,
      food: food,
      estimatedPortionGrams: estimatedGrams,
      rawFoodNameEn: foodNameEn,
      rawFoodNameTr: foodNameTr,
      preparationState: preparationState,
      portionUnit: portionUnit,
      confidenceScore: confidenceScore,
      uncertaintyNotes: uncertaintyNotes,
      candidateFoodCatalogItemId: resolvedCatalogId,
      matchStatus: status,
      matchCandidates: matchCandidates.map((c) => c.toFood()).toList(),
    );
  }
}

/// DTO corresponding to backend `AIFoodAnalysisResponse` schema.
@immutable
class AIFoodAnalysisDto {
  const AIFoodAnalysisDto({
    required this.id,
    required this.userId,
    required this.sourceType,
    this.inputText,
    this.imageStoragePath,
    required this.providerName,
    this.modelName,
    required this.status,
    this.recognizedNameEn,
    this.recognizedNameTr,
    this.estimatedPortionGrams,
    this.estimatedCaloriesKcal,
    this.estimatedProteinGrams,
    this.estimatedCarbsGrams,
    this.estimatedFatGrams,
    this.confidenceScore,
    this.confirmedAt,
    this.discardedAt,
    this.createdAt,
    this.updatedAt,
    this.items = const [],
  });

  final String id;
  final String userId;
  final String sourceType;
  final String? inputText;
  final String? imageStoragePath;
  final String providerName;
  final String? modelName;
  final String status;
  final String? recognizedNameEn;
  final String? recognizedNameTr;
  final double? estimatedPortionGrams;
  final double? estimatedCaloriesKcal;
  final double? estimatedProteinGrams;
  final double? estimatedCarbsGrams;
  final double? estimatedFatGrams;
  final double? confidenceScore;
  final DateTime? confirmedAt;
  final DateTime? discardedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final List<AIDetectedFoodItemDto> items;

  factory AIFoodAnalysisDto.fromJson(Map<String, dynamic> json) {
    return AIFoodAnalysisDto(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      sourceType: json['source_type'] as String,
      inputText: json['input_text'] as String?,
      imageStoragePath: json['image_storage_path'] as String?,
      providerName: json['provider_name'] as String,
      modelName: json['model_name'] as String?,
      status: json['status'] as String,
      recognizedNameEn: json['recognized_name_en'] as String?,
      recognizedNameTr: json['recognized_name_tr'] as String?,
      estimatedPortionGrams: parseNullableDouble(json['estimated_portion_grams']),
      estimatedCaloriesKcal: parseNullableDouble(json['estimated_calories_kcal']),
      estimatedProteinGrams: parseNullableDouble(json['estimated_protein_grams']),
      estimatedCarbsGrams: parseNullableDouble(json['estimated_carbs_grams']),
      estimatedFatGrams: parseNullableDouble(json['estimated_fat_grams']),
      confidenceScore: parseNullableDouble(json['confidence_score']),
      confirmedAt: json['confirmed_at'] != null
          ? DateTime.tryParse(json['confirmed_at'] as String)
          : null,
      discardedAt: json['discarded_at'] != null
          ? DateTime.tryParse(json['discarded_at'] as String)
          : null,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'] as String)
          : null,
      items: json['items'] is List
          ? (json['items'] as List)
              .whereType<Map<String, dynamic>>()
              .map((item) => AIDetectedFoodItemDto.fromJson(item))
              .toList()
          : const [],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'source_type': sourceType,
      if (inputText != null) 'input_text': inputText,
      if (imageStoragePath != null) 'image_storage_path': imageStoragePath,
      'provider_name': providerName,
      if (modelName != null) 'model_name': modelName,
      'status': status,
      if (recognizedNameEn != null) 'recognized_name_en': recognizedNameEn,
      if (recognizedNameTr != null) 'recognized_name_tr': recognizedNameTr,
      if (estimatedPortionGrams != null)
        'estimated_portion_grams': estimatedPortionGrams,
      if (estimatedCaloriesKcal != null)
        'estimated_calories_kcal': estimatedCaloriesKcal,
      if (estimatedProteinGrams != null)
        'estimated_protein_grams': estimatedProteinGrams,
      if (estimatedCarbsGrams != null)
        'estimated_carbs_grams': estimatedCarbsGrams,
      if (estimatedFatGrams != null)
        'estimated_fat_grams': estimatedFatGrams,
      if (confidenceScore != null) 'confidence_score': confidenceScore,
      if (confirmedAt != null) 'confirmed_at': confirmedAt!.toIso8601String(),
      if (discardedAt != null) 'discarded_at': discardedAt!.toIso8601String(),
      if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
      if (updatedAt != null) 'updated_at': updatedAt!.toIso8601String(),
      'items': items.map((i) => i.toJson()).toList(),
    };
  }

  /// Maps DTO to domain [AiFoodAnalysisEstimate] model.
  AiFoodAnalysisEstimate toDomain({MealCategory targetCategory = MealCategory.lunch}) {
    if (items.isNotEmpty) {
      final drafts = items.map((item) => item.toDraft()).toList();
      return AiFoodAnalysisEstimate(
        id: id,
        sourceType: sourceType,
        imageDescriptionEn: recognizedNameEn ?? (items.isNotEmpty ? items.first.foodNameEn : 'Meal Photo'),
        imageDescriptionTr: recognizedNameTr ?? (items.isNotEmpty ? items.first.foodNameTr : 'Yemek Fotoğrafı'),
        targetCategory: targetCategory,
        detectedItems: drafts,
        isConfirmed: status == 'confirmed',
        isDevelopmentMockEstimate: false,
      );
    }

    final double portion = estimatedPortionGrams ?? 100.0;
    final double cal = estimatedCaloriesKcal ?? 0.0;
    final double prot = estimatedProteinGrams ?? 0.0;
    final double carbs = estimatedCarbsGrams ?? 0.0;
    final double fat = estimatedFatGrams ?? 0.0;
    final double factor = portion > 0 ? (100.0 / portion) : 1.0;

    final draftFood = Food(
      id: id,
      nameEn: recognizedNameEn ?? 'Recognized Food',
      nameTr: recognizedNameTr ?? 'Tanınan Yemek',
      nutritionPer100g: MacronutrientValues(
        caloriesKcal: NutritionCalculator.roundMetric(cal * factor),
        proteinGrams: NutritionCalculator.roundMetric(prot * factor),
        carbsGrams: NutritionCalculator.roundMetric(carbs * factor),
        fatGrams: NutritionCalculator.roundMetric(fat * factor),
      ),
      defaultServing: FoodServing(
        labelEn: '${portion.round()}g',
        labelTr: '${portion.round()}g',
        grams: portion,
      ),
      isDevelopmentMockData: false,
    );

    return AiFoodAnalysisEstimate(
      id: id,
      sourceType: sourceType,
      imageDescriptionEn: recognizedNameEn ?? 'Recognized Meal',
      imageDescriptionTr: recognizedNameTr ?? 'Tanınan Yemek',
      targetCategory: targetCategory,
      detectedItems: [
        AiDetectedFoodDraft(
          id: id,
          food: draftFood,
          estimatedPortionGrams: portion,
        ),
      ],
      isConfirmed: status == 'confirmed',
      isDevelopmentMockEstimate: false,
    );
  }
}

