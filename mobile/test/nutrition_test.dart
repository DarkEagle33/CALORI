import 'package:calori_mobile/app/calori_app.dart';
import 'package:calori_mobile/core/theme/calori_theme_palette.dart';
import 'package:calori_mobile/core/theme/theme_persistence.dart';
import 'package:calori_mobile/features/auth/application/auth_controller.dart';
import 'package:calori_mobile/features/auth/domain/auth_models.dart';
import 'package:calori_mobile/features/auth/domain/auth_repository.dart';
import 'package:calori_mobile/features/companion/application/companion_controller.dart';
import 'package:calori_mobile/features/companion/domain/companion_models.dart';
import 'package:calori_mobile/features/nutrition/application/nutrition_controller.dart';
import 'package:calori_mobile/features/nutrition/domain/ai_food_analysis_port.dart';
import 'package:calori_mobile/features/nutrition/domain/nutrition_calculator.dart';
import 'package:calori_mobile/features/nutrition/domain/nutrition_models.dart';
import 'package:calori_mobile/features/nutrition/domain/nutrition_repository.dart';
import 'package:calori_mobile/features/onboarding/application/onboarding_controller.dart';
import 'package:calori_mobile/features/onboarding/domain/onboarding_models.dart';
import 'package:calori_mobile/features/onboarding/domain/onboarding_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

List<Override> _returningUserOverrides({
  AiFoodAnalysisServicePort? aiService,
}) {
  const mockUser = AuthSessionUser(
    id: 'dev-mock-user-001',
    email: 'alex@calori.local',
    isDevelopmentMockUser: true,
  );
  const completedRecord = OnboardingRecord(
    userProfile: UserProfile(
      displayName: 'Alex Mercer',
      birthYear: 1996,
      heightCm: 178.0,
      energyEstimationMethod: EnergyEstimationMethod.weightBased,
      biologicalSex: BiologicalSex.male,
    ),
    bodyMeasurements: BodyMeasurements(
      currentWeightKg: 74.2,
    ),
    fitnessGoalPreferences: FitnessGoalPreferences(
      primaryGoal: FitnessGoalType.loseWeight,
      preferredPace: GoalPace.steady,
      targetWeightKg: 70.0,
    ),
    activityLevel: ActivityLevel.moderatelyActive,
    confirmedPersonalizationNotice: true,
    isCompleted: true,
  );

  return [
    authRepositoryProvider.overrideWithValue(
      DevelopmentMockAuthRepository(initialUser: mockUser),
    ),
    userOnboardingRepositoryProvider.overrideWithValue(
      LocalDevelopmentUserOnboardingRepository(initialRecord: completedRecord),
    ),
    if (aiService != null)
      aiFoodAnalysisServiceProvider.overrideWithValue(aiService),
  ];
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('NutritionCalculator & Domain Unit Tests', () {
    const sampleFood = Food(
      id: 'sample_chicken',
      nameEn: 'Grilled Chicken Breast',
      nameTr: 'Izgara Tavuk Göğsü',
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
    );

    test(
      'Scales calories and macronutrients deterministically by gram portion',
      () {
        final scaled150g = NutritionCalculator.calculateFoodPortion(
          sampleFood,
          150.0,
        );
        expect(scaled150g.caloriesKcal, 247.5);
        expect(scaled150g.proteinGrams, 46.5);
        expect(scaled150g.carbsGrams, 0.0);
        expect(scaled150g.fatGrams, 5.4);

        final scaledZero = NutritionCalculator.calculateFoodPortion(
          sampleFood,
          0.0,
        );
        expect(scaledZero, MacronutrientValues.zero);

        final scaledNegative = NutritionCalculator.calculateFoodPortion(
          sampleFood,
          -50.0,
        );
        expect(scaledNegative, MacronutrientValues.zero);
      },
    );

    test(
      'Validates portion grams bounds and rejects invalid inputs',
      () {
        expect(NutritionCalculator.isValidPortionGrams(null), isFalse);
        expect(NutritionCalculator.isValidPortionGrams(0.0), isFalse);
        expect(NutritionCalculator.isValidPortionGrams(-10.0), isFalse);
        expect(NutritionCalculator.isValidPortionGrams(double.nan), isFalse);
        expect(NutritionCalculator.isValidPortionGrams(6000.0), isFalse);
        expect(NutritionCalculator.isValidPortionGrams(120.0), isTrue);
      },
    );

    test(
      'Excludes unconfirmed items from meal and daily totals',
      () {
        final confirmedItem = MealItem(
          id: 'confirmed_1',
          food: sampleFood,
          portionGrams: 100.0,
          category: MealCategory.lunch,
          loggedAt: DateTime.utc(2026, 4, 6),
          isConfirmed: true,
        );
        final unconfirmedItem = MealItem(
          id: 'unconfirmed_2',
          food: sampleFood,
          portionGrams: 200.0,
          category: MealCategory.lunch,
          loggedAt: DateTime.utc(2026, 4, 6),
          isConfirmed: false,
        );

        final meal = Meal(
          category: MealCategory.lunch,
          items: [confirmedItem, unconfirmedItem],
        );

        expect(meal.confirmedItems.length, 1);
        expect(meal.totals.caloriesKcal, 165.0);
        expect(meal.totals.proteinGrams, 31.0);
      },
    );

    test(
      'Does not treat missing calorie target as zero',
      () {
        expect(
          NutritionCalculator.calculateRemainingCalories(
            consumedCaloriesKcal: 1450.0,
            optionalCalorieTargetKcal: null,
          ),
          isNull,
        );
        expect(
          NutritionCalculator.calculateRemainingCalories(
            consumedCaloriesKcal: 1450.0,
            optionalCalorieTargetKcal: 2000.0,
          ),
          550.0,
        );
      },
    );

    test(
      'Controller updates totals when entries are added, edited, moved, or deleted, and triggers Kibo reactions',
      () async {
        final repository = LocalDevelopmentNutritionRepository();
        final aiService = DevelopmentMockAiFoodAnalysisService(
          simulatedDelay: Duration.zero,
        );
        final companion = KiboCompanionController();
        final controller = NutritionController(
          repository: repository,
          aiAnalysisService: aiService,
          companionController: companion,
        );

        // Switch to a clean date with no entries
        await controller.selectNextDay();
        expect(controller.state.dailySummary.dailyTotals.caloriesKcal, 0.0);
        expect(controller.state.dailySummary.remainingCaloriesKcal, isNull);

        // Search food in Turkish
        await controller.updateSearchQuery('Tavuk');
        expect(controller.state.searchResults.length, 1);
        final chicken = controller.state.searchResults.first;

        // Add 200g chicken to Breakfast (330 kcal, 62g protein)
        final added = await controller.addFoodToMeal(
          food: chicken,
          portionGrams: 200.0,
          category: MealCategory.breakfast,
        );
        expect(added, isTrue);
        expect(
          controller.state.dailySummary
              .mealForCategory(MealCategory.breakfast)
              .totals
              .caloriesKcal,
          330.0,
        );
        expect(
          companion.state.contextualReaction,
          KiboContextualReaction.mealConfirmed,
        );
        expect(companion.state.animationState, KiboAnimationState.happy);

        // Edit portion to 100g and move to Lunch
        final itemId = controller.state.dailySummary
            .mealForCategory(MealCategory.breakfast)
            .items
            .first
            .id;
        await controller.updateMealItem(
          itemId: itemId,
          newPortionGrams: 100.0,
          newCategory: MealCategory.lunch,
        );
        expect(
          controller.state.dailySummary
              .mealForCategory(MealCategory.breakfast)
              .isEmpty,
          isTrue,
        );
        expect(
          controller.state.dailySummary
              .mealForCategory(MealCategory.lunch)
              .totals
              .caloriesKcal,
          165.0,
        );

        // Delete item
        await controller.deleteMealItem(itemId);
        expect(controller.state.dailySummary.dailyTotals.caloriesKcal, 0.0);

        // AI photo analysis does NOT enter confirmed totals until explicitly confirmed
        await controller.startAiPhotoAnalysis(
          sourceType: 'Camera',
          targetCategory: MealCategory.dinner,
        );
        expect(controller.state.activeAiEstimate, isNotNull);
        expect(controller.state.dailySummary.dailyTotals.caloriesKcal, 0.0);
        expect(
          companion.state.contextualReaction,
          KiboContextualReaction.photoAnalysisCompleted,
        );
        expect(companion.state.animationState, KiboAnimationState.thinking);
        expect(companion.state.expression, KiboFacialExpression.curious);

        // Edit AI draft portion before confirming
        final firstDraft =
            controller.state.activeAiEstimate!.detectedItems.first;
        controller.updateAiDraftPortion(
          draftId: firstDraft.id,
          newPortionGrams: 200.0,
        );
        expect(
          controller.state.activeAiEstimate!.detectedItems.first
              .estimatedPortionGrams,
          200.0,
        );

        // Confirm AI estimate -> now enters confirmed Dinner totals
        await controller.confirmAndSaveAiEstimate();
        expect(controller.state.activeAiEstimate, isNull);
        expect(
          controller.state.dailySummary
              .mealForCategory(MealCategory.dinner)
              .isEmpty,
          isFalse,
        );
        expect(
          controller.state.dailySummary.dailyTotals.caloriesKcal,
          greaterThan(0.0),
        );

        // Enable dev sample target (2100 kcal / 140g protein) and verify Kibo protein goal reaction
        await controller.toggleDevSampleTarget();
        expect(
          controller.state.dailySummary.optionalCalorieTargetKcal,
          2100.0,
        );
        await controller.addFoodToMeal(
          food: chicken,
          portionGrams: 350.0,
          category: MealCategory.lunch,
        );
        expect(
          companion.state.contextualReaction,
          KiboContextualReaction.proteinGoalReached,
        );
        expect(companion.state.animationState, KiboAnimationState.happy);

        // Exceed calorie target -> supportive analytical Kibo reaction (never shaming)
        final almonds = (await repository.searchFoods('Almonds')).first;
        await controller.addFoodToMeal(
          food: almonds,
          portionGrams: 300.0,
          category: MealCategory.snacks,
        );
        expect(
          companion.state.contextualReaction,
          KiboContextualReaction.overCalorieTarget,
        );
        expect(companion.state.animationState, KiboAnimationState.thinking);
        expect(companion.state.expression, KiboFacialExpression.motivating);
      },
    );

    test(
      'Controller and Repository enforce nutrition logging state machine transitions (Phase 2.4)',
      () async {
        final repository = LocalDevelopmentNutritionRepository(
          seedInitialData: false,
        );
        final companion = KiboCompanionController();
        final controller = NutritionController(
          repository: repository,
          aiAnalysisService: DevelopmentMockAiFoodAnalysisService(),
          companionController: companion,
          initialDate: DateTime.utc(2026, 8, 15),
        );

        // 1. Initial empty day starts as no_records
        expect(controller.state.dailySummary.loggingStatus, 'no_records');
        expect(controller.state.dailySummary.isNoRecords, isTrue);

        // 2. Cannot complete an empty day
        final completeEmptyOk = await controller.completeDay();
        expect(completeEmptyOk, isFalse);
        expect(controller.state.dailySummary.loggingStatus, 'no_records');

        // 3. Explicitly confirm zero intake on empty day
        final confirmZeroOk = await controller.confirmZeroIntake();
        expect(confirmZeroOk, isTrue);
        expect(controller.state.dailySummary.loggingStatus, 'confirmed_zero');
        expect(controller.state.dailySummary.isConfirmedZero, isTrue);

        // 4. Adding a food to confirmed_zero reopens the day to partial
        final chicken = (await repository.searchFoods('Chicken')).first;
        final addFoodOk = await controller.addFoodToMeal(
          food: chicken,
          portionGrams: 150.0,
          category: MealCategory.lunch,
        );
        expect(addFoodOk, isTrue);
        expect(controller.state.dailySummary.loggingStatus, 'partial');
        expect(controller.state.dailySummary.isPartial, isTrue);

        // 5. Complete day with meals
        final completeWithMealsOk = await controller.completeDay();
        expect(completeWithMealsOk, isTrue);
        expect(controller.state.dailySummary.loggingStatus, 'completed');
        expect(controller.state.dailySummary.isCompleted, isTrue);

        // 6. Adding another food reopens completed day to partial
        final oats = (await repository.searchFoods('Oats')).first;
        await controller.addFoodToMeal(
          food: oats,
          portionGrams: 60.0,
          category: MealCategory.breakfast,
        );
        expect(controller.state.dailySummary.loggingStatus, 'partial');

        // 7. Re-complete and then explicitly reopen day
        await controller.completeDay();
        expect(controller.state.dailySummary.loggingStatus, 'completed');
        final reopenOk = await controller.reopenDay();
        expect(reopenOk, isTrue);
        expect(controller.state.dailySummary.loggingStatus, 'partial');

        // 8. Delete meals: deleting first meal keeps partial (1 left)
        final lunchItemId = controller.state.dailySummary
            .mealForCategory(MealCategory.lunch)
            .items
            .first
            .id;
        await controller.deleteMealItem(lunchItemId);
        expect(controller.state.dailySummary.loggingStatus, 'partial');

        // Deleting the last meal transitions to no_records
        final breakfastItemId = controller.state.dailySummary
            .mealForCategory(MealCategory.breakfast)
            .items
            .first
            .id;
        await controller.deleteMealItem(breakfastItemId);
        expect(controller.state.dailySummary.loggingStatus, 'no_records');
      },
    );
  });

  group('NutritionScreen Widget, Localization & Theme Tests', () {
    testWidgets(
      'Renders Nutrition Dashboard, empty Snacks state, food search, portion edit, and AI photo confirmation flow',
      (WidgetTester tester) async {
        final aiService = DevelopmentMockAiFoodAnalysisService(
          simulatedDelay: Duration.zero,
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: _returningUserOverrides(aiService: aiService),
            child: const CaloriApp(),
          ),
        );
        await tester.pumpAndSettle();

        // Navigate to Nutrition tab
        await tester.tap(find.text('Nutrition'));
        await tester.pumpAndSettle();

        // Verify Kibo companion and Daily Meal Overview are rendered
        expect(
          find.byKey(const ValueKey('kibo_companion_nutrition')),
          findsOneWidget,
        );
        expect(find.text('Daily Meal Overview'), findsOneWidget);

        // Verify logging status card is rendered
        expect(
          find.byKey(const ValueKey('nutrition_logging_status_card')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('nutrition_status_badge')),
          findsOneWidget,
        );

        // Verify missing calorie target note is displayed by default (not treated as zero)
        expect(
          find.byKey(const ValueKey('nutrition_no_target_note')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('nutrition_daily_remaining_value')),
          findsNothing,
        );

        // Toggle sample target and verify target & remaining calories appear
        await tester.ensureVisible(
          find.byKey(const ValueKey('nutrition_toggle_sample_target_button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('nutrition_toggle_sample_target_button')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('nutrition_daily_target_value')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('nutrition_daily_remaining_value')),
          findsOneWidget,
        );

        // Open Food Search sheet while at the top of the dashboard
        await tester.ensureVisible(
          find.byKey(const ValueKey('nutrition_open_search_button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('nutrition_open_search_button')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Food Search & Details'), findsOneWidget);
        await tester.enterText(
          find.byKey(const ValueKey('food_search_input')),
          'Almonds',
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey('food_search_result_dev_food_almonds')),
        );
        await tester.pumpAndSettle();

        // Enter 40g portion and add to Breakfast
        await tester.ensureVisible(
          find.byKey(const ValueKey('food_portion_grams_input')),
        );
        await tester.enterText(
          find.byKey(const ValueKey('food_portion_grams_input')),
          '40',
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const ValueKey('confirm_add_food_button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('confirm_add_food_button')),
        );
        await tester.pumpAndSettle();

        // Trigger AI Photo Analysis sheet and confirm estimate
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('nutrition_ai_camera_button')),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(
          find.byKey(const ValueKey('nutrition_ai_camera_button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('nutrition_ai_camera_button')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('ai_photo_image_preview')),
          findsOneWidget,
        );
        await tester.ensureVisible(
          find.byKey(const ValueKey('ai_confirm_save_button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('ai_confirm_save_button')),
        );
        await tester.pumpAndSettle();

        // Scroll down to Snacks category and verify empty state is rendered
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('empty_meal_state_snacks')),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(
          find.byKey(const ValueKey('empty_meal_state_snacks')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Supports Turkish and English localization and all 4 themes on NutritionScreen',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: _returningUserOverrides(),
            child: const CaloriApp(),
          ),
        );
        await tester.pumpAndSettle();

        final element = tester.element(find.byType(CaloriApp));
        final container = ProviderScope.containerOf(element);

        // Navigate to Nutrition tab
        await tester.tap(find.text('Nutrition'));
        await tester.pumpAndSettle();

        // Switch to Turkish
        container.read(appLocaleProvider.notifier).state = const Locale('tr');
        await tester.pumpAndSettle();

        expect(find.text('Günlük Öğün Özeti'), findsOneWidget);

        await tester.scrollUntilVisible(
          find.text('Su Tüketimi'),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Su Tüketimi'), findsOneWidget);

        await tester.scrollUntilVisible(
          find.text('AI Fotoğrafla Öğün Analizi'),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('AI Fotoğrafla Öğün Analizi'), findsOneWidget);

        // Verify all 4 themes preserve layout and Kibo colors
        for (final palette in CaloriThemePalette.values) {
          await container
              .read(selectedThemePaletteProvider.notifier)
              .selectPalette(palette);
          await tester.pumpAndSettle();
          expect(
            KiboCharacterColors.furOrange,
            const Color(0xFFE06324),
          );
          expect(
            KiboCharacterColors.outfitForestGreen,
            const Color(0xFF1E5631),
          );
        }
      },
    );
  });
}
