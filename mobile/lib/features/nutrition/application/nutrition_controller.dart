import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exceptions.dart';
import '../../../core/network/network_providers.dart';
import '../../auth/application/auth_controller.dart';
import '../../companion/application/companion_controller.dart';
import '../../companion/domain/companion_models.dart';
import '../domain/ai_food_analysis_port.dart';
import '../domain/image_acquisition_models.dart';
import '../domain/nutrition_calculator.dart';
import '../domain/nutrition_models.dart';
import '../domain/nutrition_repository.dart';
import '../domain/remote_ai_food_analysis_service.dart';
import '../domain/remote_nutrition_repository.dart';

/// Immutable UI and domain state for the Nutrition Dashboard, Food Search, and AI Photo Analysis.
@immutable
class NutritionDashboardState {
  const NutritionDashboardState({
    required this.selectedDate,
    required this.dailySummary,
    required this.searchQuery,
    required this.searchResults,
    required this.isAnalyzingPhoto,
    this.activeAiEstimate,
    this.aiAnalysisError,
    this.aiAnalysisRequiresConsent = false,
  });

  final DateTime selectedDate;
  final DailyNutritionSummary dailySummary;
  final String searchQuery;
  final List<Food> searchResults;
  final bool isAnalyzingPhoto;
  final AiFoodAnalysisEstimate? activeAiEstimate;
  final String? aiAnalysisError;
  final bool aiAnalysisRequiresConsent;

  String get selectedDateKey => NutritionController.formatDateKey(selectedDate);

  NutritionDashboardState copyWith({
    DateTime? selectedDate,
    DailyNutritionSummary? dailySummary,
    String? searchQuery,
    List<Food>? searchResults,
    bool? isAnalyzingPhoto,
    AiFoodAnalysisEstimate? activeAiEstimate,
    bool clearAiEstimate = false,
    String? aiAnalysisError,
    bool clearAiAnalysisError = false,
    bool? aiAnalysisRequiresConsent,
  }) {
    return NutritionDashboardState(
      selectedDate: selectedDate ?? this.selectedDate,
      dailySummary: dailySummary ?? this.dailySummary,
      searchQuery: searchQuery ?? this.searchQuery,
      searchResults: searchResults ?? this.searchResults,
      isAnalyzingPhoto: isAnalyzingPhoto ?? this.isAnalyzingPhoto,
      activeAiEstimate: clearAiEstimate
          ? null
          : (activeAiEstimate ?? this.activeAiEstimate),
      aiAnalysisError: clearAiAnalysisError
          ? null
          : (aiAnalysisError ?? this.aiAnalysisError),
      aiAnalysisRequiresConsent: clearAiAnalysisError
          ? false
          : (aiAnalysisRequiresConsent ?? this.aiAnalysisRequiresConsent),
    );
  }
}

/// Controller coordinating deterministic nutrition logging, AI estimate review, and Kibo reactions.
class NutritionController extends StateNotifier<NutritionDashboardState> {
  NutritionController({
    required NutritionRepository repository,
    required AiFoodAnalysisServicePort aiAnalysisService,
    required KiboCompanionController companionController,
    DateTime? initialDate,
  }) : _nutritionRepository = repository,
       _aiServicePort = aiAnalysisService,
       _kiboCompanion = companionController,
       super(
         _buildInitialState(
           repository,
           initialDate ?? DateTime.utc(2026, 4, 6),
         ),
       );

  final NutritionRepository _nutritionRepository;
  final AiFoodAnalysisServicePort _aiServicePort;
  final KiboCompanionController _kiboCompanion;
  String? _lastSyncedRealTodayKey;
  Timer? _midnightTimer;

  static final DateTime defaultReferenceDate = DateTime.utc(2026, 4, 6);

  @override
  void dispose() {
    _midnightTimer?.cancel();
    super.dispose();
  }

  /// Schedules an automatic rollover timer synced to the device's local clock
  /// at 00:00:01 so the app transitions cleanly to the next calendar day.
  void scheduleMidnightRollover() {
    _midnightTimer?.cancel();
    if (_nutritionRepository is LocalDevelopmentNutritionRepository) {
      return;
    }
    final now = DateTime.now();
    final nextMidnight = DateTime(now.year, now.month, now.day + 1, 0, 0, 1);
    final delay = nextMidnight.difference(now);
    _midnightTimer = Timer(delay, () async {
      if (!mounted) return;
      await syncToTodayIfDayChanged();
      if (mounted) {
        scheduleMidnightRollover();
      }
    });
  }

  static DateTime currentLocalTodayUtc() {
    final now = DateTime.now();
    return DateTime.utc(now.year, now.month, now.day);
  }

  static String formatDateKey(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  static NutritionDashboardState _buildInitialState(
    NutritionRepository repository,
    DateTime date,
  ) {
    final dateKey = formatDateKey(date);
    DailyNutritionSummary initialSummary;
    List<Food> initialFoods;

    if (repository is LocalDevelopmentNutritionRepository) {
      initialSummary = repository.getDailySummarySync(dateKey);
      initialFoods = repository.getAllFoodsSync();
    } else {
      initialSummary = DailyNutritionSummary(
        dateKey: dateKey,
        mealsByCategory: const {},
        waterIntakeMl: 0,
      );
      initialFoods = const [];
    }

    return NutritionDashboardState(
      selectedDate: date,
      dailySummary: initialSummary,
      searchQuery: '',
      searchResults: initialFoods,
      isAnalyzingPhoto: false,
    );
  }

  Future<void> selectDate(DateTime date) async {
    final normalized = DateTime.utc(date.year, date.month, date.day);
    final dateKey = formatDateKey(normalized);
    try {
      final summary = await _nutritionRepository.getDailySummary(dateKey);
      if (mounted) {
        state = state.copyWith(
          selectedDate: normalized,
          dailySummary: summary,
        );
      }
    } catch (_) {}
  }

  Future<void> selectPreviousDay() {
    return selectDate(state.selectedDate.subtract(const Duration(days: 1)));
  }

  Future<void> selectNextDay() {
    return selectDate(state.selectedDate.add(const Duration(days: 1)));
  }

  Future<void> selectReferenceToday() {
    if (_nutritionRepository is LocalDevelopmentNutritionRepository) {
      return selectDate(defaultReferenceDate);
    }
    final today = currentLocalTodayUtc();
    _lastSyncedRealTodayKey = formatDateKey(today);
    return selectDate(today);
  }

  /// Automatically rolls over to the new calendar day in real API mode when midnight passes,
  /// auto-closing the prior partial day if needed and resetting daily budgets for the new day.
  Future<void> syncToTodayIfDayChanged() async {
    if (_nutritionRepository is LocalDevelopmentNutritionRepository) {
      return;
    }
    final today = currentLocalTodayUtc();
    final todayKey = formatDateKey(today);
    if (_lastSyncedRealTodayKey == todayKey) {
      return;
    }
    final previousDateKey = state.selectedDateKey;
    final shouldAutoClosePriorDay =
        previousDateKey != todayKey &&
        state.dailySummary.isPartial &&
        state.dailySummary.totalMealItemsCount > 0;
    if (shouldAutoClosePriorDay) {
      try {
        await _nutritionRepository.updateLoggingStatus(
          dateKey: previousDateKey,
          loggingStatus: 'completed',
        );
      } catch (_) {}
    }
    _lastSyncedRealTodayKey = todayKey;
    if (state.selectedDateKey != todayKey) {
      await selectDate(today);
    }
    scheduleMidnightRollover();
  }

  Future<void> refreshCurrentDay() async {
    await selectDate(state.selectedDate);
    try {
      final foods = await _nutritionRepository.getAllFoods();
      if (mounted) {
        state = state.copyWith(searchResults: foods);
      }
    } catch (_) {}
  }

  Future<void> updateSearchQuery(String query) async {
    state = state.copyWith(searchQuery: query);
    try {
      final results = await _nutritionRepository.searchFoods(query);
      if (mounted) {
        state = state.copyWith(searchResults: results);
      }
    } catch (_) {}
  }

  Future<bool> addFoodToMeal({
    required Food food,
    required double portionGrams,
    required MealCategory category,
  }) async {
    if (!NutritionCalculator.isValidPortionGrams(portionGrams)) {
      return false;
    }
    try {
      final nextSummary = await _nutritionRepository.addMealItem(
        dateKey: state.selectedDateKey,
        food: food,
        portionGrams: portionGrams,
        category: category,
      );
      if (mounted) {
        state = state.copyWith(dailySummary: nextSummary);
        _evaluateKiboMealFeedback(nextSummary);
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Logs a pre-calculated calorie-only (or optional macro) meal entry such as
  /// a KYK cafeteria menu or restaurant meal without needing a catalog item.
  Future<bool> addQuickCalorieEntry({
    required double caloriesKcal,
    required MealCategory category,
    String? label,
    double proteinGrams = 0.0,
    double carbsGrams = 0.0,
    double fatGrams = 0.0,
  }) async {
    if (caloriesKcal.isNaN ||
        caloriesKcal.isInfinite ||
        caloriesKcal <= 0 ||
        caloriesKcal > 10000) {
      return false;
    }
    final cleanLabel = label?.trim() ?? '';
    final quickFood = Food(
      id: 'quick_cal_${DateTime.now().millisecondsSinceEpoch}',
      nameEn: cleanLabel.isNotEmpty ? cleanLabel : 'Quick Calorie Entry',
      nameTr: cleanLabel.isNotEmpty ? cleanLabel : 'Hızlı Kalori Girişi',
      nutritionPer100g: MacronutrientValues(
        caloriesKcal: NutritionCalculator.roundMetric(caloriesKcal),
        proteinGrams:
            NutritionCalculator.roundMetric(proteinGrams < 0 ? 0.0 : proteinGrams),
        carbsGrams:
            NutritionCalculator.roundMetric(carbsGrams < 0 ? 0.0 : carbsGrams),
        fatGrams: NutritionCalculator.roundMetric(fatGrams < 0 ? 0.0 : fatGrams),
      ),
      defaultServing: const FoodServing(
        labelEn: '1 meal',
        labelTr: '1 öğün',
        grams: 100.0,
      ),
    );
    return addFoodToMeal(
      food: quickFood,
      portionGrams: 100.0,
      category: category,
    );
  }

  /// Copies all confirmed meal items from the previous calendar day into the
  /// currently selected day. Returns the number of items copied.
  Future<int> copyYesterdayMeals() async {
    final current = DateTime.tryParse(state.selectedDateKey);
    if (current == null) return 0;
    final yesterday = current.subtract(const Duration(days: 1));
    final prevKey =
        '${yesterday.year.toString().padLeft(4, '0')}-${yesterday.month.toString().padLeft(2, '0')}-${yesterday.day.toString().padLeft(2, '0')}';

    try {
      final prevSummary = await _nutritionRepository.getDailySummary(prevKey);
      var copiedCount = 0;
      for (final meal in prevSummary.orderedMeals) {
        for (final item in meal.confirmedItems) {
          final ok = await addFoodToMeal(
            food: item.food,
            portionGrams: item.portionGrams,
            category: meal.category,
          );
          if (ok) copiedCount += 1;
        }
      }
      return copiedCount;
    } catch (_) {
      return 0;
    }
  }

  Future<bool> updateMealItem({
    required String itemId,
    required double newPortionGrams,
    required MealCategory newCategory,
  }) async {
    if (!NutritionCalculator.isValidPortionGrams(newPortionGrams)) {
      return false;
    }
    try {
      final nextSummary = await _nutritionRepository.updateMealItem(
        dateKey: state.selectedDateKey,
        itemId: itemId,
        newPortionGrams: newPortionGrams,
        newCategory: newCategory,
      );
      if (mounted) {
        state = state.copyWith(dailySummary: nextSummary);
        _evaluateKiboMealFeedback(nextSummary);
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> deleteMealItem(String itemId) async {
    try {
      final nextSummary = await _nutritionRepository.deleteMealItem(
        dateKey: state.selectedDateKey,
        itemId: itemId,
      );
      if (mounted) {
        state = state.copyWith(dailySummary: nextSummary);
      }
    } catch (_) {}
  }

  Future<int?> addWaterMl(int deltaMl, {int? targetMl}) async {
    final prevWater = state.dailySummary.waterIntakeMl;
    final nextWater = (prevWater + deltaMl).clamp(0, 20000);
    try {
      final nextSummary = await _nutritionRepository.updateWaterIntake(
        dateKey: state.selectedDateKey,
        waterIntakeMl: nextWater,
      );
      if (mounted) {
        state = state.copyWith(dailySummary: nextSummary);
        if (targetMl != null &&
            targetMl > 0 &&
            prevWater < targetMl &&
            nextSummary.waterIntakeMl >= targetMl) {
          _kiboCompanion.setAnimationState(KiboAnimationState.happy);
        }
      }
      return nextSummary.waterIntakeMl;
    } catch (_) {
      return null;
    }
  }

  Future<void> addWater250Ml() async {
    await addWaterMl(250);
  }

  Future<void> resetWaterIntake() async {
    try {
      final nextSummary = await _nutritionRepository.updateWaterIntake(
        dateKey: state.selectedDateKey,
        waterIntakeMl: 0,
      );
      if (mounted) {
        state = state.copyWith(dailySummary: nextSummary);
      }
    } catch (_) {}
  }

  Future<bool> completeDay() async {
    if (state.dailySummary.totalMealItemsCount == 0) {
      return false;
    }
    try {
      final nextSummary = await _nutritionRepository.updateLoggingStatus(
        dateKey: state.selectedDateKey,
        loggingStatus: 'completed',
      );
      if (mounted) {
        state = state.copyWith(dailySummary: nextSummary);
        _kiboCompanion.triggerContextualReaction(
          KiboContextualReaction.mealConfirmed,
        );
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> reopenDay() async {
    try {
      final nextSummary = await _nutritionRepository.updateLoggingStatus(
        dateKey: state.selectedDateKey,
        loggingStatus: 'partial',
      );
      if (mounted) {
        state = state.copyWith(dailySummary: nextSummary);
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> confirmZeroIntake() async {
    if (state.dailySummary.totalMealItemsCount > 0) {
      return false;
    }
    try {
      final nextSummary = await _nutritionRepository.updateLoggingStatus(
        dateKey: state.selectedDateKey,
        loggingStatus: 'confirmed_zero',
      );
      if (mounted) {
        state = state.copyWith(dailySummary: nextSummary);
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> clearFasting() async {
    try {
      final nextSummary = await _nutritionRepository.updateLoggingStatus(
        dateKey: state.selectedDateKey,
        loggingStatus: 'no_records',
      );
      if (mounted) {
        state = state.copyWith(dailySummary: nextSummary);
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Toggles an explicitly marked development sample target (2100 kcal / 140g protein)
  /// so both missing-target and active-target states can be inspected and tested.
  Future<void> toggleDevSampleTarget() async {
    final hasTarget = state.dailySummary.optionalCalorieTargetKcal != null;
    final targetKcal = hasTarget ? null : 2100.0;
    final targetProtein = hasTarget ? null : 140.0;

    try {
      final nextSummary = await _nutritionRepository.setOptionalTargets(
        dateKey: state.selectedDateKey,
        calorieTargetKcal: targetKcal,
        proteinTargetGrams: targetProtein,
      );
      if (mounted) {
        state = state.copyWith(dailySummary: nextSummary);
        if (!hasTarget) {
          _evaluateKiboMealFeedback(nextSummary);
        }
      }
    } catch (_) {}
  }

  /// Initiates AI food photo analysis without saving anything to the confirmed meal diary.
  Future<void> startAiPhotoAnalysis({
    required String sourceType,
    MealCategory targetCategory = MealCategory.dinner,
    AcquiredImage? acquiredImage,
  }) async {
    _kiboCompanion.triggerContextualReaction(
      KiboContextualReaction.photoAnalysisStarted,
    );
    state = state.copyWith(
      isAnalyzingPhoto: true,
      clearAiEstimate: true,
      clearAiAnalysisError: true,
    );

    try {
      final estimate = await _aiServicePort.analyzeMealPhoto(
        sourceType: sourceType,
        targetCategory: targetCategory,
        acquiredImage: acquiredImage,
      );

      if (!mounted) {
        return;
      }

      state = state.copyWith(
        isAnalyzingPhoto: false,
        activeAiEstimate: estimate.copyWith(acquiredImage: acquiredImage),
        clearAiAnalysisError: true,
      );
      _kiboCompanion.triggerContextualReaction(
        KiboContextualReaction.photoAnalysisCompleted,
      );
    } on CaloriForbiddenException catch (e) {
      if (!mounted) {
        return;
      }
      state = state.copyWith(
        isAnalyzingPhoto: false,
        aiAnalysisError: e.message,
        aiAnalysisRequiresConsent: true,
      );
    } on CaloriApiException catch (e) {
      if (!mounted) {
        return;
      }
      state = state.copyWith(
        isAnalyzingPhoto: false,
        aiAnalysisError: e.message,
        aiAnalysisRequiresConsent: false,
      );
    } catch (e) {
      if (!mounted) {
        return;
      }
      state = state.copyWith(
        isAnalyzingPhoto: false,
        aiAnalysisError: e.toString(),
        aiAnalysisRequiresConsent: false,
      );
    }
  }

  Future<void> updateAiDraftPortion({
    required String draftId,
    required double newPortionGrams,
  }) async {
    final currentEstimate = state.activeAiEstimate;
    if (currentEstimate == null ||
        !NutritionCalculator.isValidPortionGrams(newPortionGrams)) {
      return;
    }
    final updatedDrafts = currentEstimate.detectedItems.map((draft) {
      if (draft.id == draftId) {
        return draft.copyWith(estimatedPortionGrams: newPortionGrams);
      }
      return draft;
    }).toList(growable: false);

    state = state.copyWith(
      activeAiEstimate: currentEstimate.copyWith(detectedItems: updatedDrafts),
    );

    if (!currentEstimate.isDevelopmentMockEstimate) {
      try {
        await _nutritionRepository.updateAnalysisItem(
          analysisId: currentEstimate.id,
          itemId: draftId,
          portionGrams: newPortionGrams,
        );
      } catch (_) {}
    }
  }

  Future<void> updateAiDraftCatalogMatch({
    required String draftId,
    required Food selectedFood,
    String matchStatus = 'exact',
  }) async {
    final currentEstimate = state.activeAiEstimate;
    if (currentEstimate == null) {
      return;
    }
    final updatedDrafts = currentEstimate.detectedItems.map((draft) {
      if (draft.id == draftId) {
        return draft.copyWith(
          food: selectedFood,
          candidateFoodCatalogItemId: selectedFood.id,
          matchStatus: matchStatus,
        );
      }
      return draft;
    }).toList(growable: false);

    state = state.copyWith(
      activeAiEstimate: currentEstimate.copyWith(detectedItems: updatedDrafts),
    );

    if (!currentEstimate.isDevelopmentMockEstimate) {
      try {
        await _nutritionRepository.updateAnalysisItem(
          analysisId: currentEstimate.id,
          itemId: draftId,
          catalogItemId: selectedFood.id,
        );
      } catch (_) {}
    }
  }

  Future<void> updateAiDraftPreparationState({
    required String draftId,
    required String preparationState,
  }) async {
    final currentEstimate = state.activeAiEstimate;
    if (currentEstimate == null) {
      return;
    }
    final updatedDrafts = currentEstimate.detectedItems.map((draft) {
      if (draft.id == draftId) {
        return draft.copyWith(preparationState: preparationState);
      }
      return draft;
    }).toList(growable: false);

    state = state.copyWith(
      activeAiEstimate: currentEstimate.copyWith(detectedItems: updatedDrafts),
    );

    if (!currentEstimate.isDevelopmentMockEstimate) {
      try {
        await _nutritionRepository.updateAnalysisItem(
          analysisId: currentEstimate.id,
          itemId: draftId,
          preparationState: preparationState,
        );
      } catch (_) {}
    }
  }

  Future<void> removeAiDraftItem(String draftId) async {
    final currentEstimate = state.activeAiEstimate;
    if (currentEstimate == null) {
      return;
    }
    final updatedDrafts = currentEstimate.detectedItems
        .where((draft) => draft.id != draftId)
        .toList(growable: false);

    state = state.copyWith(
      activeAiEstimate: currentEstimate.copyWith(detectedItems: updatedDrafts),
    );

    if (!currentEstimate.isDevelopmentMockEstimate) {
      try {
        await _nutritionRepository.deleteAnalysisItem(
          analysisId: currentEstimate.id,
          itemId: draftId,
        );
      } catch (_) {}
    }
  }

  Future<void> addFoodToAiDraft(
    Food food, {
    double portionGrams = 100.0,
    String preparationState = 'cooked',
  }) async {
    final currentEstimate = state.activeAiEstimate;
    if (currentEstimate == null) {
      return;
    }

    String newItemId = 'draft_item_${DateTime.now().millisecondsSinceEpoch}';

    if (!currentEstimate.isDevelopmentMockEstimate) {
      try {
        final created = await _nutritionRepository.addAnalysisItem(
          analysisId: currentEstimate.id,
          nameEn: food.nameEn,
          nameTr: food.nameTr,
          portionGrams: portionGrams,
          preparationState: preparationState,
          catalogItemId: food.id,
        );
        newItemId = created.id;
      } catch (_) {}
    }

    final newDraft = AiDetectedFoodDraft(
      id: newItemId,
      food: food,
      estimatedPortionGrams: portionGrams,
      rawFoodNameEn: food.nameEn,
      rawFoodNameTr: food.nameTr,
      preparationState: preparationState,
      candidateFoodCatalogItemId: food.id,
      matchStatus: 'exact',
    );

    state = state.copyWith(
      activeAiEstimate: currentEstimate.copyWith(
        detectedItems: [...currentEstimate.detectedItems, newDraft],
      ),
    );
  }

  Future<void> refreshAiDraftCatalogMatching() async {
    final currentEstimate = state.activeAiEstimate;
    if (currentEstimate == null || currentEstimate.isDevelopmentMockEstimate) {
      return;
    }
    try {
      final updatedItems =
          await _nutritionRepository.matchAnalysisCatalog(currentEstimate.id);
      final drafts = updatedItems.map((item) => item.toDraft()).toList();
      state = state.copyWith(
        activeAiEstimate: currentEstimate.copyWith(detectedItems: drafts),
      );
    } catch (_) {}
  }

  Future<void> loadAiAnalysisDetail(String analysisId) async {
    try {
      final detail = await _nutritionRepository.getAiAnalysisDetail(analysisId);
      final estimate = detail.toDomain();
      state = state.copyWith(activeAiEstimate: estimate);
    } catch (_) {}
  }

  void updateAiTargetCategory(MealCategory category) {
    final currentEstimate = state.activeAiEstimate;
    if (currentEstimate == null) {
      return;
    }
    state = state.copyWith(
      activeAiEstimate: currentEstimate.copyWith(targetCategory: category),
    );
  }

  void discardAiEstimate() {
    state = state.copyWith(
      isAnalyzingPhoto: false,
      clearAiEstimate: true,
      clearAiAnalysisError: true,
    );
  }

  /// Explicitly confirms and saves the reviewed AI food estimate into the user's meal diary.
  /// Fails closed if any item has an invalid portion or lacks a catalog match.
  Future<bool> confirmAndSaveAiEstimate() async {
    final currentEstimate = state.activeAiEstimate;
    if (currentEstimate == null || !currentEstimate.canConfirm) {
      return false;
    }
    final confirmedEstimate = currentEstimate.copyWith(isConfirmed: true);
    try {
      final nextSummary = await _nutritionRepository.confirmAiEstimate(
        dateKey: state.selectedDateKey,
        estimate: confirmedEstimate,
      );
      if (mounted) {
        state = state.copyWith(
          dailySummary: nextSummary,
          clearAiEstimate: true,
        );
        _evaluateKiboMealFeedback(nextSummary);
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  void _evaluateKiboMealFeedback(DailyNutritionSummary summary) {
    final totals = summary.dailyTotals;
    final calorieTarget = summary.optionalCalorieTargetKcal;
    final proteinTarget = summary.optionalProteinTargetGrams;

    if (calorieTarget != null && totals.caloriesKcal > calorieTarget) {
      _kiboCompanion.triggerContextualReaction(
        KiboContextualReaction.overCalorieTarget,
      );
      return;
    }
    if (proteinTarget != null && totals.proteinGrams >= proteinTarget) {
      _kiboCompanion.triggerContextualReaction(
        KiboContextualReaction.proteinGoalReached,
      );
      return;
    }
    _kiboCompanion.triggerContextualReaction(
      KiboContextualReaction.mealConfirmed,
    );
  }
}

/// Repository provider preserving nutrition data across screen navigation.
///
/// Follows the strict repository selection matrix:
/// - Debug + Dev Mode Enabled -> Local mock repository
/// - Authenticated -> Remote API repository (in Task 04)
/// - Unauthenticated with Dev Mode disabled -> Blocked; never falls back to mock
final nutritionRepositoryProvider = Provider<NutritionRepository>((ref) {
  final target = ref.watch(repositoryTargetTypeProvider);
  ref.watch(authControllerProvider.select((state) => state.currentUser?.id));
  switch (target) {
    case RepositoryTargetType.localMock:
      return LocalDevelopmentNutritionRepository(seedInitialData: true);
    case RepositoryTargetType.remoteApi:
      return RemoteNutritionRepository(ref.watch(caloriApiClientProvider));
    case RepositoryTargetType.unauthenticatedBlock:
      throw const CaloriUnauthenticatedRepositoryAccessException(
        'Cannot access NutritionRepository while unauthenticated when Development Mode is disabled.',
      );
  }
});

/// AI food analysis service port provider.
///
/// Follows the strict repository selection matrix:
/// - Debug + Dev Mode Enabled -> [DevelopmentMockAiFoodAnalysisService]
/// - Authenticated -> [RemoteAiFoodAnalysisService] (`POST /api/v1/nutrition/ai/recognize`)
/// - Unauthenticated with Dev Mode disabled -> Blocked; never falls back to mock
final aiFoodAnalysisServiceProvider = Provider<AiFoodAnalysisServicePort>((ref) {
  final target = ref.watch(repositoryTargetTypeProvider);
  switch (target) {
    case RepositoryTargetType.localMock:
      return DevelopmentMockAiFoodAnalysisService();
    case RepositoryTargetType.remoteApi:
      return RemoteAiFoodAnalysisService(ref.watch(caloriApiClientProvider));
    case RepositoryTargetType.unauthenticatedBlock:
      throw const CaloriUnauthenticatedRepositoryAccessException(
        'Cannot access AI food analysis while unauthenticated when Development Mode is disabled.',
      );
  }
});

/// Main Nutrition Dashboard state notifier provider.
final nutritionControllerProvider =
    StateNotifierProvider<NutritionController, NutritionDashboardState>((ref) {
  final target = ref.watch(repositoryTargetTypeProvider);
  final companionController = ref.watch(kiboCompanionProvider.notifier);
  if (target == RepositoryTargetType.unauthenticatedBlock) {
    return NutritionController(
      repository: LocalDevelopmentNutritionRepository(seedInitialData: false),
      aiAnalysisService: DevelopmentMockAiFoodAnalysisService(),
      companionController: companionController,
    );
  }
  final repository = ref.watch(nutritionRepositoryProvider);
  final aiService = ref.watch(aiFoodAnalysisServiceProvider);
  final isRemote = target == RepositoryTargetType.remoteApi;
  final controller = NutritionController(
    repository: repository,
    aiAnalysisService: aiService,
    companionController: companionController,
    initialDate: isRemote ? NutritionController.currentLocalTodayUtc() : null,
  );
  if (isRemote) {
    controller._lastSyncedRealTodayKey =
        NutritionController.formatDateKey(NutritionController.currentLocalTodayUtc());
    controller.scheduleMidnightRollover();
    Future.microtask(() => controller.refreshCurrentDay());
  }
  return controller;
});
