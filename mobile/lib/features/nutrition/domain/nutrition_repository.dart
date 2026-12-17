import '../../../core/network/dto/nutrition_dto.dart';
import 'nutrition_models.dart';

/// Repository abstraction for food search, daily meal logging, hydration, and nutrition summaries.
abstract class NutritionRepository {
  /// Searches the food catalog by query string (matches English or Turkish names).
  Future<List<Food>> searchFoods(String query);

  /// Returns all available foods in the catalog.
  Future<List<Food>> getAllFoods();

  /// Returns the daily nutrition summary for a given date key (`YYYY-MM-DD`).
  Future<DailyNutritionSummary> getDailySummary(String dateKey);

  /// Adds a confirmed food item to a meal category on the specified date.
  Future<DailyNutritionSummary> addMealItem({
    required String dateKey,
    required Food food,
    required double portionGrams,
    required MealCategory category,
  });

  /// Updates an existing meal item's gram portion and/or moves it to another meal category.
  Future<DailyNutritionSummary> updateMealItem({
    required String dateKey,
    required String itemId,
    required double newPortionGrams,
    required MealCategory newCategory,
  });

  /// Deletes a meal item from the specified date.
  Future<DailyNutritionSummary> deleteMealItem({
    required String dateKey,
    required String itemId,
  });

  /// Confirms and saves a list of reviewed AI food drafts as confirmed meal items.
  Future<DailyNutritionSummary> confirmAiEstimate({
    required String dateKey,
    required AiFoodAnalysisEstimate estimate,
  });

  /// Increments or resets daily water intake in milliliters.
  Future<DailyNutritionSummary> updateWaterIntake({
    required String dateKey,
    required int waterIntakeMl,
  });

  /// Sets or clears optional daily calorie and protein targets for a date.
  ///
  /// When `calorieTargetKcal` is null, no target is assumed (never treated as zero).
  Future<DailyNutritionSummary> setOptionalTargets({
    required String dateKey,
    required double? calorieTargetKcal,
    required double? proteinTargetGrams,
  });

  /// Updates the logging completeness status for a date (e.g. 'completed', 'partial', 'confirmed_zero', 'no_records').
  Future<DailyNutritionSummary> updateLoggingStatus({
    required String dateKey,
    required String loggingStatus,
  });

  /// Retrieves full AI food analysis detail including child items and candidate catalog matches.
  Future<AIFoodAnalysisDto> getAiAnalysisDetail(String analysisId);

  /// Triggers or refreshes catalog matching across items in an AI draft.
  Future<List<AIDetectedFoodItemDto>> matchAnalysisCatalog(String analysisId);

  /// Partially updates a detected item's portion, preparation state, or matched catalog item.
  Future<AIDetectedFoodItemDto> updateAnalysisItem({
    required String analysisId,
    required String itemId,
    double? portionGrams,
    String? portionUnit,
    String? preparationState,
    String? catalogItemId,
  });

  /// Deletes a detected item from an unconfirmed draft.
  Future<void> deleteAnalysisItem({
    required String analysisId,
    required String itemId,
  });

  /// Adds a manually selected catalog food or custom food item to an AI draft.
  Future<AIDetectedFoodItemDto> addAnalysisItem({
    required String analysisId,
    required String nameEn,
    required String nameTr,
    double? portionGrams,
    String? portionUnit,
    String? preparationState,
    String? catalogItemId,
  });
}

/// Clearly identified local development implementation of [NutritionRepository].
///
/// Preserves meal logs, portion edits, hydration, and date history across screen navigation.
class LocalDevelopmentNutritionRepository implements NutritionRepository {
  LocalDevelopmentNutritionRepository({
    String initialSeedDateKey = defaultSeedDateKey,
    bool seedInitialData = true,
  }) {
    if (seedInitialData) {
      _seedInitialDay(initialSeedDateKey);
    }
  }

  static const String defaultSeedDateKey = '2026-04-06';

  /// Clearly identified local development food catalog (per 100g metric reference values).
  static const List<Food> devCatalogFoods = [
    Food(
      id: 'dev_food_oats',
      nameEn: 'Rolled Oats (Dev Catalog)',
      nameTr: 'Yulaf Ezmesi (Geliştirici Kataloğu)',
      nutritionPer100g: MacronutrientValues(
        caloriesKcal: 389.0,
        proteinGrams: 16.9,
        carbsGrams: 66.3,
        fatGrams: 6.9,
      ),
      defaultServing: FoodServing(
        labelEn: '1 bowl (60 g)',
        labelTr: '1 kase (60 g)',
        grams: 60.0,
      ),
    ),
    Food(
      id: 'dev_food_eggs',
      nameEn: 'Boiled Whole Eggs (Dev Catalog)',
      nameTr: 'Haşlanmış Yumurta (Geliştirici Kataloğu)',
      nutritionPer100g: MacronutrientValues(
        caloriesKcal: 155.0,
        proteinGrams: 13.0,
        carbsGrams: 1.1,
        fatGrams: 11.0,
      ),
      defaultServing: FoodServing(
        labelEn: '2 large eggs (100 g)',
        labelTr: '2 büyük yumurta (100 g)',
        grams: 100.0,
      ),
    ),
    Food(
      id: 'dev_food_chicken_breast',
      nameEn: 'Grilled Chicken Breast (Dev Catalog)',
      nameTr: 'Izgara Tavuk Göğsü (Geliştirici Kataloğu)',
      nutritionPer100g: MacronutrientValues(
        caloriesKcal: 165.0,
        proteinGrams: 31.0,
        carbsGrams: 0.0,
        fatGrams: 3.6,
      ),
      defaultServing: FoodServing(
        labelEn: '1 fillet (180 g)',
        labelTr: '1 fileto (180 g)',
        grams: 180.0,
      ),
    ),
    Food(
      id: 'dev_food_brown_rice',
      nameEn: 'Cooked Brown Rice (Dev Catalog)',
      nameTr: 'Pişmiş Esmer Pirinç (Geliştirici Kataloğu)',
      nutritionPer100g: MacronutrientValues(
        caloriesKcal: 123.0,
        proteinGrams: 2.7,
        carbsGrams: 25.6,
        fatGrams: 1.0,
      ),
      defaultServing: FoodServing(
        labelEn: '1 medium bowl (150 g)',
        labelTr: '1 orta kase (150 g)',
        grams: 150.0,
      ),
    ),
    Food(
      id: 'dev_food_salmon',
      nameEn: 'Baked Atlantic Salmon (Dev Catalog)',
      nameTr: 'Fırın Somon (Geliştirici Kataloğu)',
      nutritionPer100g: MacronutrientValues(
        caloriesKcal: 208.0,
        proteinGrams: 20.4,
        carbsGrams: 0.0,
        fatGrams: 13.4,
      ),
      defaultServing: FoodServing(
        labelEn: '1 fillet (160 g)',
        labelTr: '1 fileto (160 g)',
        grams: 160.0,
      ),
    ),
    Food(
      id: 'dev_food_quinoa',
      nameEn: 'Cooked Quinoa (Dev Catalog)',
      nameTr: 'Pişmiş Kinoa (Geliştirici Kataloğu)',
      nutritionPer100g: MacronutrientValues(
        caloriesKcal: 120.0,
        proteinGrams: 4.4,
        carbsGrams: 21.3,
        fatGrams: 1.9,
      ),
      defaultServing: FoodServing(
        labelEn: '1 side bowl (140 g)',
        labelTr: '1 yan kase (140 g)',
        grams: 140.0,
      ),
    ),
    Food(
      id: 'dev_food_greek_yogurt',
      nameEn: 'Strained Greek Yogurt (Dev Catalog)',
      nameTr: 'Süzme Yoğurt (Geliştirici Kataloğu)',
      nutritionPer100g: MacronutrientValues(
        caloriesKcal: 97.0,
        proteinGrams: 9.0,
        carbsGrams: 3.6,
        fatGrams: 5.0,
      ),
      defaultServing: FoodServing(
        labelEn: '1 cup (150 g)',
        labelTr: '1 kase (150 g)',
        grams: 150.0,
      ),
    ),
    Food(
      id: 'dev_food_almonds',
      nameEn: 'Raw Almonds (Dev Catalog)',
      nameTr: 'Çiğ Badem (Geliştirici Kataloğu)',
      nutritionPer100g: MacronutrientValues(
        caloriesKcal: 579.0,
        proteinGrams: 21.2,
        carbsGrams: 21.6,
        fatGrams: 49.9,
      ),
      defaultServing: FoodServing(
        labelEn: '1 handful (30 g)',
        labelTr: '1 avuç (30 g)',
        grams: 30.0,
      ),
    ),
    Food(
      id: 'out_kayseri_peynirli_sebzeli_pide',
      code: 'out_kayseri_peynirli_sebzeli_pide',
      nameEn: 'Kayseri Style Cheese & Vegetable Pide (1 Piece)',
      nameTr: 'Kayseri Usulü Peynirli & Sebzeli Pide (1 Adet)',
      category: 'out_kayseri',
      nutritionPer100g: MacronutrientValues(
        caloriesKcal: 258.0,
        proteinGrams: 10.4,
        carbsGrams: 32.4,
        fatGrams: 9.4,
      ),
      defaultServing: FoodServing(
        labelEn: '1 piece (250 g)',
        labelTr: '1 adet (250 g)',
        grams: 250.0,
      ),
    ),
    Food(
      id: 'out_kayseri_kiymali_pide',
      code: 'out_kayseri_kiymali_pide',
      nameEn: 'Kayseri Style Minced Beef Pide (1 Piece)',
      nameTr: 'Kayseri Usulü Kıymalı Pide (1 Adet)',
      category: 'out_kayseri',
      nutritionPer100g: MacronutrientValues(
        caloriesKcal: 268.0,
        proteinGrams: 12.4,
        carbsGrams: 30.0,
        fatGrams: 10.6,
      ),
      defaultServing: FoodServing(
        labelEn: '1 piece (260 g)',
        labelTr: '1 adet (260 g)',
        grams: 260.0,
      ),
    ),
  ];

  final Map<String, DailyNutritionSummary> _dailySummaries = {};
  int _idSequence = 100;

  String _nextItemId() {
    _idSequence += 1;
    return 'meal_item_$_idSequence';
  }

  void _seedInitialDay(String dateKey) {
    final timestamp = DateTime.utc(2026, 4, 6, 8, 30);
    final oats = devCatalogFoods[0];
    final eggs = devCatalogFoods[1];
    final chicken = devCatalogFoods[2];
    final rice = devCatalogFoods[3];
    final salmon = devCatalogFoods[4];
    final quinoa = devCatalogFoods[5];

    _dailySummaries[dateKey] = DailyNutritionSummary(
      dateKey: dateKey,
      waterIntakeMl: 1500,
      optionalCalorieTargetKcal: null,
      optionalProteinTargetGrams: null,
      mealsByCategory: {
        MealCategory.breakfast: Meal(
          category: MealCategory.breakfast,
          items: [
            MealItem(
              id: 'seed_item_1',
              food: oats,
              portionGrams: 60.0,
              category: MealCategory.breakfast,
              loggedAt: timestamp,
            ),
            MealItem(
              id: 'seed_item_2',
              food: eggs,
              portionGrams: 100.0,
              category: MealCategory.breakfast,
              loggedAt: timestamp,
            ),
          ],
        ),
        MealCategory.lunch: Meal(
          category: MealCategory.lunch,
          items: [
            MealItem(
              id: 'seed_item_3',
              food: chicken,
              portionGrams: 180.0,
              category: MealCategory.lunch,
              loggedAt: timestamp.add(const Duration(hours: 4)),
            ),
            MealItem(
              id: 'seed_item_4',
              food: rice,
              portionGrams: 150.0,
              category: MealCategory.lunch,
              loggedAt: timestamp.add(const Duration(hours: 4)),
            ),
          ],
        ),
        MealCategory.dinner: Meal(
          category: MealCategory.dinner,
          items: [
            MealItem(
              id: 'seed_item_5',
              food: salmon,
              portionGrams: 160.0,
              category: MealCategory.dinner,
              loggedAt: timestamp.add(const Duration(hours: 10)),
            ),
            MealItem(
              id: 'seed_item_6',
              food: quinoa,
              portionGrams: 140.0,
              category: MealCategory.dinner,
              loggedAt: timestamp.add(const Duration(hours: 10)),
            ),
          ],
        ),
        MealCategory.snacks: const Meal(
          category: MealCategory.snacks,
          items: [],
        ),
      },
    );
  }

  DailyNutritionSummary _emptyDay(String dateKey) {
    return DailyNutritionSummary(
      dateKey: dateKey,
      waterIntakeMl: 0,
      optionalCalorieTargetKcal: null,
      optionalProteinTargetGrams: null,
      mealsByCategory: {
        for (final category in MealCategory.values)
          category: Meal(category: category, items: const []),
      },
    );
  }

  List<Food> getAllFoodsSync() => List.unmodifiable(devCatalogFoods);

  List<Food> searchFoodsSync(String query) {
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) {
      return getAllFoodsSync();
    }
    return devCatalogFoods
        .where(
          (food) =>
              food.nameEn.toLowerCase().contains(normalized) ||
              food.nameTr.toLowerCase().contains(normalized),
        )
        .toList(growable: false);
  }

  DailyNutritionSummary getDailySummarySync(String dateKey) {
    return _dailySummaries.putIfAbsent(dateKey, () => _emptyDay(dateKey));
  }

  DailyNutritionSummary addMealItemSync({
    required String dateKey,
    required Food food,
    required double portionGrams,
    required MealCategory category,
  }) {
    final current = getDailySummarySync(dateKey);
    final targetMeal = current.mealForCategory(category);
    final newItem = MealItem(
      id: _nextItemId(),
      food: food,
      portionGrams: portionGrams,
      category: category,
      loggedAt: DateTime.now(),
      isConfirmed: true,
    );

    final updatedMeals = Map<MealCategory, Meal>.from(current.mealsByCategory);
    updatedMeals[category] = Meal(
      category: category,
      items: [...targetMeal.items, newItem],
    );

    var nextStatus = current.loggingStatus;
    if (nextStatus == 'no_records' ||
        nextStatus == 'confirmed_zero' ||
        nextStatus == 'completed') {
      nextStatus = 'partial';
    }

    final nextSummary = DailyNutritionSummary(
      dateKey: dateKey,
      loggingStatus: nextStatus,
      mealsByCategory: updatedMeals,
      waterIntakeMl: current.waterIntakeMl,
      optionalCalorieTargetKcal: current.optionalCalorieTargetKcal,
      optionalProteinTargetGrams: current.optionalProteinTargetGrams,
    );
    _dailySummaries[dateKey] = nextSummary;
    return nextSummary;
  }

  DailyNutritionSummary updateMealItemSync({
    required String dateKey,
    required String itemId,
    required double newPortionGrams,
    required MealCategory newCategory,
  }) {
    final current = getDailySummarySync(dateKey);
    MealItem? existingItem;

    final updatedMeals = <MealCategory, Meal>{};
    for (final category in MealCategory.values) {
      final meal = current.mealForCategory(category);
      final remaining = <MealItem>[];
      for (final item in meal.items) {
        if (item.id == itemId) {
          existingItem = item;
        } else {
          remaining.add(item);
        }
      }
      updatedMeals[category] = Meal(category: category, items: remaining);
    }

    if (existingItem != null) {
      final movedItem = existingItem.copyWith(
        portionGrams: newPortionGrams,
        category: newCategory,
      );
      final targetMeal = updatedMeals[newCategory]!;
      updatedMeals[newCategory] = Meal(
        category: newCategory,
        items: [...targetMeal.items, movedItem],
      );
    }

    var nextStatus = current.loggingStatus;
    if (nextStatus == 'completed') {
      nextStatus = 'partial';
    }

    final nextSummary = DailyNutritionSummary(
      dateKey: dateKey,
      loggingStatus: nextStatus,
      mealsByCategory: updatedMeals,
      waterIntakeMl: current.waterIntakeMl,
      optionalCalorieTargetKcal: current.optionalCalorieTargetKcal,
      optionalProteinTargetGrams: current.optionalProteinTargetGrams,
    );
    _dailySummaries[dateKey] = nextSummary;
    return nextSummary;
  }

  DailyNutritionSummary deleteMealItemSync({
    required String dateKey,
    required String itemId,
  }) {
    final current = getDailySummarySync(dateKey);
    final updatedMeals = <MealCategory, Meal>{};

    for (final category in MealCategory.values) {
      final meal = current.mealForCategory(category);
      updatedMeals[category] = Meal(
        category: category,
        items: meal.items.where((item) => item.id != itemId).toList(),
      );
    }

    final remainingItems =
        updatedMeals.values.fold(0, (sum, m) => sum + m.items.length);
    var nextStatus = current.loggingStatus;
    if (remainingItems == 0) {
      if (nextStatus != 'confirmed_zero') {
        nextStatus = 'no_records';
      }
    } else {
      if (nextStatus == 'completed') {
        nextStatus = 'partial';
      }
    }

    final nextSummary = DailyNutritionSummary(
      dateKey: dateKey,
      loggingStatus: nextStatus,
      mealsByCategory: updatedMeals,
      waterIntakeMl: current.waterIntakeMl,
      optionalCalorieTargetKcal: current.optionalCalorieTargetKcal,
      optionalProteinTargetGrams: current.optionalProteinTargetGrams,
    );
    _dailySummaries[dateKey] = nextSummary;
    return nextSummary;
  }

  DailyNutritionSummary updateLoggingStatusSync({
    required String dateKey,
    required String loggingStatus,
  }) {
    final current = getDailySummarySync(dateKey);
    final mealCount = current.totalMealItemsCount;

    if (loggingStatus == 'completed' && mealCount == 0) {
      throw StateError('Cannot mark day as completed when no meal entries exist.');
    }
    if (loggingStatus == 'confirmed_zero' && mealCount > 0) {
      throw StateError('Cannot mark day as confirmed_zero when meal entries exist.');
    }
    if (loggingStatus == 'no_records' && mealCount > 0) {
      throw StateError('Cannot mark day as no_records when meal entries exist.');
    }

    final nextSummary = current.copyWith(loggingStatus: loggingStatus);
    _dailySummaries[dateKey] = nextSummary;
    return nextSummary;
  }

  DailyNutritionSummary confirmAiEstimateSync({
    required String dateKey,
    required AiFoodAnalysisEstimate estimate,
  }) {
    var summary = getDailySummarySync(dateKey);
    for (final draft in estimate.detectedItems) {
      if (!draft.isReadyToConfirm || draft.estimatedPortionGrams == null) {
        continue;
      }
      summary = addMealItemSync(
        dateKey: dateKey,
        food: draft.food,
        portionGrams: draft.estimatedPortionGrams!,
        category: estimate.targetCategory,
      );
    }
    return summary;
  }

  DailyNutritionSummary updateWaterIntakeSync({
    required String dateKey,
    required int waterIntakeMl,
  }) {
    final current = getDailySummarySync(dateKey);
    final sanitizedMl = waterIntakeMl < 0 ? 0 : waterIntakeMl;
    final nextSummary = DailyNutritionSummary(
      dateKey: dateKey,
      mealsByCategory: current.mealsByCategory,
      waterIntakeMl: sanitizedMl,
      optionalCalorieTargetKcal: current.optionalCalorieTargetKcal,
      optionalProteinTargetGrams: current.optionalProteinTargetGrams,
    );
    _dailySummaries[dateKey] = nextSummary;
    return nextSummary;
  }

  DailyNutritionSummary setOptionalTargetsSync({
    required String dateKey,
    required double? calorieTargetKcal,
    required double? proteinTargetGrams,
  }) {
    final current = getDailySummarySync(dateKey);
    final nextSummary = DailyNutritionSummary(
      dateKey: dateKey,
      mealsByCategory: current.mealsByCategory,
      waterIntakeMl: current.waterIntakeMl,
      optionalCalorieTargetKcal: calorieTargetKcal,
      optionalProteinTargetGrams: proteinTargetGrams,
    );
    _dailySummaries[dateKey] = nextSummary;
    return nextSummary;
  }

  // ===========================================================================
  // Asynchronous NutritionRepository Overrides (Option B)
  // ===========================================================================

  @override
  Future<List<Food>> getAllFoods() async => getAllFoodsSync();

  @override
  Future<List<Food>> searchFoods(String query) async => searchFoodsSync(query);

  @override
  Future<DailyNutritionSummary> getDailySummary(String dateKey) async =>
      getDailySummarySync(dateKey);

  @override
  Future<DailyNutritionSummary> addMealItem({
    required String dateKey,
    required Food food,
    required double portionGrams,
    required MealCategory category,
  }) async =>
      addMealItemSync(
        dateKey: dateKey,
        food: food,
        portionGrams: portionGrams,
        category: category,
      );

  @override
  Future<DailyNutritionSummary> updateMealItem({
    required String dateKey,
    required String itemId,
    required double newPortionGrams,
    required MealCategory newCategory,
  }) async =>
      updateMealItemSync(
        dateKey: dateKey,
        itemId: itemId,
        newPortionGrams: newPortionGrams,
        newCategory: newCategory,
      );

  @override
  Future<DailyNutritionSummary> deleteMealItem({
    required String dateKey,
    required String itemId,
  }) async =>
      deleteMealItemSync(dateKey: dateKey, itemId: itemId);

  @override
  Future<DailyNutritionSummary> confirmAiEstimate({
    required String dateKey,
    required AiFoodAnalysisEstimate estimate,
  }) async =>
      confirmAiEstimateSync(dateKey: dateKey, estimate: estimate);

  @override
  Future<DailyNutritionSummary> updateWaterIntake({
    required String dateKey,
    required int waterIntakeMl,
  }) async =>
      updateWaterIntakeSync(dateKey: dateKey, waterIntakeMl: waterIntakeMl);

  @override
  Future<DailyNutritionSummary> setOptionalTargets({
    required String dateKey,
    required double? calorieTargetKcal,
    required double? proteinTargetGrams,
  }) async =>
      setOptionalTargetsSync(
        dateKey: dateKey,
        calorieTargetKcal: calorieTargetKcal,
        proteinTargetGrams: proteinTargetGrams,
      );

  @override
  Future<DailyNutritionSummary> updateLoggingStatus({
    required String dateKey,
    required String loggingStatus,
  }) async =>
      updateLoggingStatusSync(dateKey: dateKey, loggingStatus: loggingStatus);

  @override
  Future<AIFoodAnalysisDto> getAiAnalysisDetail(String analysisId) async {
    return AIFoodAnalysisDto(
      id: analysisId,
      userId: 'mock-user-id',
      sourceType: 'meal_photo',
      providerName: 'mock_vision',
      status: 'pending_confirmation',
      items: [
        AIDetectedFoodItemDto(
          id: 'mock-item-1',
          aiFoodAnalysisId: analysisId,
          foodNameEn: 'Grilled Chicken Breast',
          foodNameTr: 'Izgara Tavuk Göğsü',
          estimatedGrams: 160.0,
          portionUnit: 'g',
          preparationState: 'grilled',
        ),
      ],
    );
  }

  @override
  Future<List<AIDetectedFoodItemDto>> matchAnalysisCatalog(String analysisId) async {
    return [
      AIDetectedFoodItemDto(
        id: 'mock-item-1',
        aiFoodAnalysisId: analysisId,
        foodNameEn: 'Grilled Chicken Breast',
        foodNameTr: 'Izgara Tavuk Göğsü',
        estimatedGrams: 160.0,
        portionUnit: 'g',
        preparationState: 'grilled',
      ),
    ];
  }

  @override
  Future<AIDetectedFoodItemDto> updateAnalysisItem({
    required String analysisId,
    required String itemId,
    double? portionGrams,
    String? portionUnit,
    String? preparationState,
    String? catalogItemId,
  }) async {
    return AIDetectedFoodItemDto(
      id: itemId,
      aiFoodAnalysisId: analysisId,
      foodNameEn: 'Grilled Chicken Breast',
      foodNameTr: 'Izgara Tavuk Göğsü',
      estimatedGrams: portionGrams ?? 160.0,
      portionUnit: portionUnit ?? 'g',
      preparationState: preparationState ?? 'grilled',
      candidateFoodCatalogItemId: catalogItemId,
    );
  }

  @override
  Future<void> deleteAnalysisItem({
    required String analysisId,
    required String itemId,
  }) async {}

  @override
  Future<AIDetectedFoodItemDto> addAnalysisItem({
    required String analysisId,
    required String nameEn,
    required String nameTr,
    double? portionGrams,
    String? portionUnit,
    String? preparationState,
    String? catalogItemId,
  }) async {
    return AIDetectedFoodItemDto(
      id: 'mock-added-item-${DateTime.now().millisecondsSinceEpoch}',
      aiFoodAnalysisId: analysisId,
      foodNameEn: nameEn,
      foodNameTr: nameTr,
      estimatedGrams: portionGrams,
      portionUnit: portionUnit ?? 'g',
      preparationState: preparationState ?? 'unknown',
      candidateFoodCatalogItemId: catalogItemId,
    );
  }
}

