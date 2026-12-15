import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/dto/analytics_dto.dart';
import '../../../core/network/network_providers.dart';
import '../../auth/application/auth_controller.dart';
import '../../companion/application/companion_controller.dart';
import '../../companion/domain/companion_models.dart';
import '../../nutrition/application/nutrition_controller.dart';
import '../../nutrition/domain/nutrition_models.dart';
import '../../nutrition/domain/nutrition_repository.dart';
import '../../onboarding/application/onboarding_controller.dart';
import '../../onboarding/domain/onboarding_models.dart';
import '../../onboarding/domain/onboarding_repository.dart';
import '../../workout/application/workout_controller.dart';
import '../../workout/domain/workout_calculator.dart';
import '../../workout/domain/workout_models.dart';
import '../../workout/domain/workout_repository.dart';
import '../domain/analytics_models.dart';
import '../domain/analytics_repository.dart';
import '../domain/energy_estimation_service.dart';
import '../domain/remote_analytics_repository.dart';
import '../domain/weight_trend_calculator.dart';

/// Immutable UI and domain state for the Analytics Dashboard.
@immutable
class AnalyticsDashboardState {
  const AnalyticsDashboardState({
    required this.selectedRange,
    required this.referenceDate,
    required this.weightHistory,
    required this.weightTrend,
    required this.nutritionSummary,
    required this.workoutSummary,
    required this.availableExercises,
    required this.selectedStrengthExerciseId,
    required this.strengthProgressionEntries,
    required this.calibrationStatus,
    this.energyEstimate,
    this.activeRecommendation,
    required this.isSufficientDatasetMode,
    this.energyCalculationStatus,
    this.isBackendUnavailable = false,
  });

  final AnalyticsDateRange selectedRange;
  final DateTime referenceDate;
  final WeightHistory weightHistory;
  final WeightTrendSummary weightTrend;
  final NutritionAnalyticsSummary nutritionSummary;
  final WorkoutAnalyticsSummary workoutSummary;
  final List<Exercise> availableExercises;
  final String selectedStrengthExerciseId;
  final List<ExercisePerformanceHistoryEntry> strengthProgressionEntries;
  final CalibrationStatus calibrationStatus;
  final EnergyEstimate? energyEstimate;
  final CalorieTargetRecommendation? activeRecommendation;
  final bool isSufficientDatasetMode;
  final String? energyCalculationStatus;
  final bool isBackendUnavailable;

  AnalyticsDashboardState copyWith({
    AnalyticsDateRange? selectedRange,
    DateTime? referenceDate,
    WeightHistory? weightHistory,
    WeightTrendSummary? weightTrend,
    NutritionAnalyticsSummary? nutritionSummary,
    WorkoutAnalyticsSummary? workoutSummary,
    List<Exercise>? availableExercises,
    String? selectedStrengthExerciseId,
    List<ExercisePerformanceHistoryEntry>? strengthProgressionEntries,
    CalibrationStatus? calibrationStatus,
    EnergyEstimate? energyEstimate,
    CalorieTargetRecommendation? activeRecommendation,
    bool clearActiveRecommendation = false,
    bool? isSufficientDatasetMode,
    String? energyCalculationStatus,
    bool? isBackendUnavailable,
  }) {
    return AnalyticsDashboardState(
      selectedRange: selectedRange ?? this.selectedRange,
      referenceDate: referenceDate ?? this.referenceDate,
      weightHistory: weightHistory ?? this.weightHistory,
      weightTrend: weightTrend ?? this.weightTrend,
      nutritionSummary: nutritionSummary ?? this.nutritionSummary,
      workoutSummary: workoutSummary ?? this.workoutSummary,
      availableExercises: availableExercises ?? this.availableExercises,
      selectedStrengthExerciseId:
          selectedStrengthExerciseId ?? this.selectedStrengthExerciseId,
      strengthProgressionEntries:
          strengthProgressionEntries ?? this.strengthProgressionEntries,
      calibrationStatus: calibrationStatus ?? this.calibrationStatus,
      energyEstimate: energyEstimate ?? this.energyEstimate,
      activeRecommendation: clearActiveRecommendation
          ? null
          : (activeRecommendation ?? this.activeRecommendation),
      isSufficientDatasetMode:
          isSufficientDatasetMode ?? this.isSufficientDatasetMode,
      energyCalculationStatus:
          energyCalculationStatus ?? this.energyCalculationStatus,
      isBackendUnavailable:
          isBackendUnavailable ?? this.isBackendUnavailable,
    );
  }
}

/// Controller integrating Nutrition, Workout, Weight Tracking, and Adaptive Energy Progress.
class AnalyticsController extends StateNotifier<AnalyticsDashboardState> {
  AnalyticsController({
    required AnalyticsRepository analyticsRepository,
    required NutritionRepository nutritionRepository,
    required WorkoutRepository workoutRepository,
    required UserOnboardingRepository onboardingRepository,
    required KiboCompanionController companionController,
    DateTime? referenceDate,
  }) : _analyticsRepository = analyticsRepository,
       _nutritionRepository = nutritionRepository,
       _workoutRepository = workoutRepository,
       _onboardingRepository = onboardingRepository,
       _kiboCompanion = companionController,
       super(
         _computeDashboardState(
           analyticsRepository: analyticsRepository,
           nutritionRepository: nutritionRepository,
           workoutRepository: workoutRepository,
           onboardingRepository: onboardingRepository,
           selectedRange: AnalyticsDateRange.weekly,
           referenceDate: referenceDate ?? DateTime.utc(2026, 4, 6),
           selectedStrengthExerciseId: 'ex_incline_db_press',
         ),
       ) {
    if (analyticsRepository is! LocalDevelopmentAnalyticsRepository) {
      _scheduleMidnightRollover();
      Future.microtask(() => refreshAnalytics());
    }
  }

  final AnalyticsRepository _analyticsRepository;
  final NutritionRepository _nutritionRepository;
  final WorkoutRepository _workoutRepository;
  final UserOnboardingRepository _onboardingRepository;
  final KiboCompanionController _kiboCompanion;
  String? lastWeightError;
  Timer? _midnightTimer;

  @override
  void dispose() {
    _midnightTimer?.cancel();
    super.dispose();
  }

  void _scheduleMidnightRollover() {
    _midnightTimer?.cancel();
    if (_analyticsRepository is LocalDevelopmentAnalyticsRepository) {
      return;
    }
    final now = DateTime.now();
    final nextMidnight = DateTime(now.year, now.month, now.day + 1, 0, 0, 2);
    final delay = nextMidnight.difference(now);
    _midnightTimer = Timer(delay, () async {
      if (!mounted) return;
      await syncReferenceDateToTodayIfChanged();
      if (mounted) {
        _scheduleMidnightRollover();
      }
    });
  }

  /// Syncs analytics reference date to the device's local calendar date after midnight.
  Future<void> syncReferenceDateToTodayIfChanged() async {
    if (_analyticsRepository is LocalDevelopmentAnalyticsRepository) {
      return;
    }
    final today = currentLocalTodayUtc();
    if (NutritionController.formatDateKey(state.referenceDate) ==
        NutritionController.formatDateKey(today)) {
      return;
    }
    state = state.copyWith(referenceDate: today);
    await refreshAnalytics();
    _scheduleMidnightRollover();
  }

  static DateTime currentLocalTodayUtc() {
    final now = DateTime.now();
    return DateTime.utc(now.year, now.month, now.day);
  }

  static AnalyticsDashboardState _computeDashboardState({
    required AnalyticsRepository analyticsRepository,
    required NutritionRepository nutritionRepository,
    required WorkoutRepository workoutRepository,
    required UserOnboardingRepository onboardingRepository,
    required AnalyticsDateRange selectedRange,
    required DateTime referenceDate,
    required String selectedStrengthExerciseId,
  }) {
    final onboardingRecord = onboardingRepository.currentRecord;
    final primaryGoal =
        onboardingRecord?.fitnessGoalPreferences.primaryGoal ??
        FitnessGoalType.loseWeight;
    final targetWeightKg =
        onboardingRecord?.fitnessGoalPreferences.targetWeightKg ?? 70.0;

    final measurements = analyticsRepository is LocalDevelopmentAnalyticsRepository
        ? analyticsRepository.getWeightMeasurementsSync()
        : const <WeightMeasurement>[];
    final weightHistory = WeightHistory(
      measurements: measurements,
      optionalTargetWeightKg: targetWeightKg,
      optionalPrimaryGoal: primaryGoal,
    );

    final rangeKeys = AnalyticsAggregator.buildDateRangeKeys(
      endDate: referenceDate,
      daysCount: selectedRange.daysCount,
    );
    final startKey = rangeKeys.first;
    final endKey = rangeKeys.last;

    // For daily view (1 day), still compute weight trend over up to the last 7 days
    // of available check-ins within the range so single-day filter shows range context,
    // while strictly filtering points to [startKey..endKey].
    final weightTrend = WeightTrendCalculator.calculateTrendSummary(
      weightHistory,
      startDateKey: startKey,
      endDateKey: endKey,
    );

    final todayNutrition = nutritionRepository is LocalDevelopmentNutritionRepository
        ? nutritionRepository.getDailySummarySync(endKey)
        : DailyNutritionSummary(
            dateKey: endKey,
            mealsByCategory: const {},
            waterIntakeMl: 0,
          );
    final confirmedTarget = (analyticsRepository is LocalDevelopmentAnalyticsRepository
            ? analyticsRepository.getConfirmedCalorieTargetKcalSync()
            : null) ??
        todayNutrition.optionalCalorieTargetKcal;

    final nutritionSummary = AnalyticsAggregator.aggregateNutrition(
      nutritionRepository: nutritionRepository,
      dateKeys: rangeKeys,
      confirmedCalorieTargetKcal: confirmedTarget,
    );

    final workoutSummary = AnalyticsAggregator.aggregateWorkouts(
      workoutRepository: workoutRepository,
      dateKeys: rangeKeys,
    );

    final allExercises = workoutRepository is LocalDevelopmentWorkoutRepository
        ? workoutRepository.getAllExercisesSync()
        : const <Exercise>[];
    final completedSessions = workoutRepository is LocalDevelopmentWorkoutRepository
        ? workoutRepository.getCompletedSessionsSync()
        : const <WorkoutSession>[];
    final strengthEntries = WorkoutCalculator.calculateExerciseHistory(
      selectedStrengthExerciseId,
      completedSessions,
    );

    // Energy estimation always evaluates over the 7-day rolling evidence window
    final evidenceKeys = AnalyticsAggregator.buildDateRangeKeys(
      endDate: referenceDate,
      daysCount: 7,
    );
    final evidenceNutrition = AnalyticsAggregator.aggregateNutrition(
      nutritionRepository: nutritionRepository,
      dateKeys: evidenceKeys,
      confirmedCalorieTargetKcal: confirmedTarget,
    );
    final evidenceWorkouts = AnalyticsAggregator.aggregateWorkouts(
      workoutRepository: workoutRepository,
      dateKeys: evidenceKeys,
    );
    final evidenceWeightTrend = WeightTrendCalculator.calculateTrendSummary(
      weightHistory,
      startDateKey: evidenceKeys.first,
      endDateKey: evidenceKeys.last,
    );

    final rejectedSignatures = analyticsRepository is LocalDevelopmentAnalyticsRepository
        ? analyticsRepository.getRejectedSignaturesSync()
        : const <String>{};
    final latestDecision = analyticsRepository is LocalDevelopmentAnalyticsRepository
        ? analyticsRepository.getLatestDecidedRecommendationSync()
        : null;

    final ({
      CalibrationStatus calibrationStatus,
      EnergyEstimate? energyEstimate,
      CalorieTargetRecommendation? recommendation,
    }) energyEvaluation;

    if (analyticsRepository is LocalDevelopmentAnalyticsRepository) {
      energyEvaluation = EnergyEstimationService.evaluateAdaptiveEnergy(
        periodStartDateKey: evidenceKeys.first,
        periodEndDateKey: evidenceKeys.last,
        observedDays: evidenceKeys.length,
        loggedNutritionDays: evidenceNutrition.loggedDaysCount,
        averageConfirmedIntakeKcal: evidenceNutrition.averageDailyCaloriesKcal,
        weightTrend: evidenceWeightTrend,
        completedWorkoutDaysCount: evidenceWorkouts.completedSessionsCount,
        currentCalorieTargetKcal: confirmedTarget,
        primaryGoal: primaryGoal,
        rejectedEvidenceSignatures: rejectedSignatures,
        existingApprovedOrRejectedDecision: latestDecision,
      );
    } else {
      // Production initialization: wait for backend authoritative evaluation via async load
      energyEvaluation = (
        calibrationStatus: const CalibrationStatus(
          initialCalibrationDaysRequired: 30,
          observedDays: 0,
          loggedNutritionDays: 0,
          weightMeasurementCount: 0,
          isCalibrationComplete: false,
          dataCompletenessRatio: 0.0,
          missingActivityDataDetected: false,
        ),
        energyEstimate: null,
        recommendation: null,
      );
    }

    return AnalyticsDashboardState(
      selectedRange: selectedRange,
      referenceDate: referenceDate,
      weightHistory: weightHistory,
      weightTrend: weightTrend,
      nutritionSummary: nutritionSummary,
      workoutSummary: workoutSummary,
      availableExercises: allExercises,
      selectedStrengthExerciseId: selectedStrengthExerciseId,
      strengthProgressionEntries: strengthEntries,
      calibrationStatus: energyEvaluation.calibrationStatus,
      energyEstimate: energyEvaluation.energyEstimate,
      activeRecommendation: energyEvaluation.recommendation,
      isSufficientDatasetMode: analyticsRepository.isSufficientDatasetMode,
    );
  }

  /// Asynchronously evaluates cross-module analytics dashboard state using repository interfaces.
  static Future<AnalyticsDashboardState> _computeDashboardStateAsync({
    required AnalyticsRepository analyticsRepository,
    required NutritionRepository nutritionRepository,
    required WorkoutRepository workoutRepository,
    required UserOnboardingRepository onboardingRepository,
    required AnalyticsDateRange selectedRange,
    required DateTime referenceDate,
    required String selectedStrengthExerciseId,
  }) async {
    final onboardingRecord = onboardingRepository.currentRecord;
    final primaryGoal =
        onboardingRecord?.fitnessGoalPreferences.primaryGoal ??
        FitnessGoalType.loseWeight;
    final targetWeightKg =
        onboardingRecord?.fitnessGoalPreferences.targetWeightKg ?? 70.0;

    final measurements = await analyticsRepository.getWeightMeasurements();
    final weightHistory = WeightHistory(
      measurements: measurements,
      optionalTargetWeightKg: targetWeightKg,
      optionalPrimaryGoal: primaryGoal,
    );

    final rangeKeys = AnalyticsAggregator.buildDateRangeKeys(
      endDate: referenceDate,
      daysCount: selectedRange.daysCount,
    );
    final startKey = rangeKeys.first;
    final endKey = rangeKeys.last;

    final weightTrend = WeightTrendCalculator.calculateTrendSummary(
      weightHistory,
      startDateKey: startKey,
      endDateKey: endKey,
    );

    final todayNutrition = await nutritionRepository.getDailySummary(endKey);
    final confirmedTarget = (await analyticsRepository.getConfirmedCalorieTargetKcal()) ??
        todayNutrition.optionalCalorieTargetKcal;

    final nutritionSummary = await AnalyticsAggregator.aggregateNutritionAsync(
      nutritionRepository: nutritionRepository,
      dateKeys: rangeKeys,
      confirmedCalorieTargetKcal: confirmedTarget,
    );

    final workoutSummary = await AnalyticsAggregator.aggregateWorkoutsAsync(
      workoutRepository: workoutRepository,
      dateKeys: rangeKeys,
    );

    final allExercises = await workoutRepository.getAllExercises();
    final completedSessions = await workoutRepository.getCompletedSessions();
    final strengthEntries = WorkoutCalculator.calculateExerciseHistory(
      selectedStrengthExerciseId,
      completedSessions,
    );

    final evidenceKeys = AnalyticsAggregator.buildDateRangeKeys(
      endDate: referenceDate,
      daysCount: 7,
    );
    final evidenceNutrition = await AnalyticsAggregator.aggregateNutritionAsync(
      nutritionRepository: nutritionRepository,
      dateKeys: evidenceKeys,
      confirmedCalorieTargetKcal: confirmedTarget,
    );
    final evidenceWorkouts = await AnalyticsAggregator.aggregateWorkoutsAsync(
      workoutRepository: workoutRepository,
      dateKeys: evidenceKeys,
    );
    final evidenceWeightTrend = WeightTrendCalculator.calculateTrendSummary(
      weightHistory,
      startDateKey: evidenceKeys.first,
      endDateKey: evidenceKeys.last,
    );

    final rejectedSignatures = await analyticsRepository.getRejectedSignatures();
    final latestDecision = await analyticsRepository.getLatestDecidedRecommendation();

    EnergyEstimateDto? backendEstimate;
    bool isBackendUnavailable = false;
    String? energyCalculationStatus;

    try {
      backendEstimate = await analyticsRepository.getEnergyEstimate();
      energyCalculationStatus = backendEstimate?.calculationStatus;
    } catch (_) {
      if (analyticsRepository is! LocalDevelopmentAnalyticsRepository) {
        isBackendUnavailable = true;
        energyCalculationStatus = 'backend_unavailable';
      }
    }

    final ({
      CalibrationStatus calibrationStatus,
      EnergyEstimate? energyEstimate,
      CalorieTargetRecommendation? recommendation,
    }) energyEvaluation;

    if (backendEstimate != null) {
      energyEvaluation = EnergyEstimationService.fromBackendEstimate(
        backendEstimate: backendEstimate,
        currentCalorieTargetKcal: confirmedTarget,
        primaryGoal: primaryGoal,
        existingRecommendation: latestDecision,
      );
    } else if (analyticsRepository is LocalDevelopmentAnalyticsRepository) {
      // Offline local mock development mode ONLY
      energyEvaluation = EnergyEstimationService.evaluateAdaptiveEnergy(
        periodStartDateKey: evidenceKeys.first,
        periodEndDateKey: evidenceKeys.last,
        observedDays: evidenceKeys.length,
        loggedNutritionDays: evidenceNutrition.loggedDaysCount,
        averageConfirmedIntakeKcal: evidenceNutrition.averageDailyCaloriesKcal,
        weightTrend: evidenceWeightTrend,
        completedWorkoutDaysCount: evidenceWorkouts.completedSessionsCount,
        currentCalorieTargetKcal: confirmedTarget,
        primaryGoal: primaryGoal,
        rejectedEvidenceSignatures: rejectedSignatures,
        existingApprovedOrRejectedDecision: latestDecision,
      );
    } else {
      // Production without backend estimate: fail closed, do not calculate or fabricate
      energyEvaluation = (
        calibrationStatus: const CalibrationStatus(
          initialCalibrationDaysRequired: 30,
          observedDays: 0,
          loggedNutritionDays: 0,
          weightMeasurementCount: 0,
          isCalibrationComplete: false,
          dataCompletenessRatio: 0.0,
          missingActivityDataDetected: false,
        ),
        energyEstimate: null,
        recommendation: null,
      );
    }

    return AnalyticsDashboardState(
      selectedRange: selectedRange,
      referenceDate: referenceDate,
      weightHistory: weightHistory,
      weightTrend: weightTrend,
      nutritionSummary: nutritionSummary,
      workoutSummary: workoutSummary,
      availableExercises: allExercises,
      selectedStrengthExerciseId: selectedStrengthExerciseId,
      strengthProgressionEntries: strengthEntries,
      calibrationStatus: energyEvaluation.calibrationStatus,
      energyEstimate: energyEvaluation.energyEstimate,
      activeRecommendation: energyEvaluation.recommendation,
      isSufficientDatasetMode: analyticsRepository.isSufficientDatasetMode,
      energyCalculationStatus: energyCalculationStatus,
      isBackendUnavailable: isBackendUnavailable,
    );
  }

  Future<void> refreshAnalytics() async {
    if (!mounted) return;
    try {
      final nextState = await _computeDashboardStateAsync(
        analyticsRepository: _analyticsRepository,
        nutritionRepository: _nutritionRepository,
        workoutRepository: _workoutRepository,
        onboardingRepository: _onboardingRepository,
        selectedRange: state.selectedRange,
        referenceDate: state.referenceDate,
        selectedStrengthExerciseId: state.selectedStrengthExerciseId,
      );
      if (mounted) {
        state = nextState;
      }
    } catch (_) {
      if (mounted) {
        state = state.copyWith(isBackendUnavailable: true);
      }
    }
  }

  Future<void> selectDateRange(AnalyticsDateRange range) async {
    state = state.copyWith(selectedRange: range);
    await refreshAnalytics();

    if (range == AnalyticsDateRange.weekly &&
        state.weightTrend.hasSufficientDataForTrend) {
      _kiboCompanion.triggerContextualReaction(
        KiboContextualReaction.analyticsWeeklySummaryAvailable,
      );
    }
  }

  Future<void> selectStrengthExercise(String exerciseId) async {
    state = state.copyWith(selectedStrengthExerciseId: exerciseId);
    await refreshAnalytics();

    if (state.strengthProgressionEntries.length > 1) {
      _kiboCompanion.triggerContextualReaction(
        KiboContextualReaction.analyticsWorkoutConsistencyImproved,
      );
    }
  }

  /// Adds a weight measurement if valid and non-duplicate.
  Future<bool> addWeightMeasurement({
    required String dateKey,
    required double weightKg,
    String? notes,
  }) async {
    lastWeightError = null;
    try {
      final added = await _analyticsRepository.addWeightMeasurement(
        dateKey: dateKey,
        weightKg: weightKg,
        notes: notes,
      );
      if (added == null) {
        lastWeightError = 'duplicate';
        return false;
      }
      await refreshAnalytics();
      _kiboCompanion.triggerContextualReaction(
        KiboContextualReaction.analyticsWeightRecorded,
      );
      return true;
    } catch (e) {
      lastWeightError = e.toString();
      return false;
    }
  }

  /// Updates an existing weight measurement if valid and non-duplicate.
  Future<bool> updateWeightMeasurement({
    required String id,
    required String dateKey,
    required double weightKg,
    String? notes,
  }) async {
    lastWeightError = null;
    try {
      final updated = await _analyticsRepository.updateWeightMeasurement(
        id: id,
        dateKey: dateKey,
        weightKg: weightKg,
        notes: notes,
      );
      if (updated == null) {
        lastWeightError = 'duplicate';
        return false;
      }
      await refreshAnalytics();
      _kiboCompanion.triggerContextualReaction(
        KiboContextualReaction.analyticsWeightRecorded,
      );
      return true;
    } catch (e) {
      lastWeightError = e.toString();
      return false;
    }
  }

  Future<void> deleteWeightMeasurement(String id) async {
    try {
      await _analyticsRepository.deleteWeightMeasurement(id);
      await refreshAnalytics();
    } catch (_) {}
  }

  /// Synchronizes the user's current weight from Profile Body Measurements into
  /// the weight tracking repository without creating duplicate weight records.
  Future<bool> syncCurrentWeightFromProfile({
    required double weightKg,
    String? dateKey,
  }) async {
    final effectiveDateKey = dateKey ??
        (_analyticsRepository is LocalDevelopmentAnalyticsRepository
            ? '2026-04-06'
            : NutritionController.formatDateKey(currentLocalTodayUtc()));
    final existingList = await _analyticsRepository.getWeightMeasurements();
    WeightMeasurement? matchingForDate;
    for (final item in existingList) {
      if (item.dateKey == effectiveDateKey) {
        matchingForDate = item;
        break;
      }
    }
    if (matchingForDate != null) {
      return updateWeightMeasurement(
        id: matchingForDate.id,
        dateKey: effectiveDateKey,
        weightKg: weightKg,
        notes: matchingForDate.notes,
      );
    }
    return addWeightMeasurement(
      dateKey: effectiveDateKey,
      weightKg: weightKg,
      notes: 'Profile measurement sync',
    );
  }

  /// Explicitly approves the active recommendation and applies the proposed calorie target.
  Future<bool> approveActiveRecommendation() async {
    final rec = state.activeRecommendation;
    if (rec == null || rec.status != RecommendationStatus.pendingUserApproval) {
      return false;
    }
    try {
      await _analyticsRepository.approveRecommendation(rec);
      await refreshAnalytics();
      _kiboCompanion.triggerContextualReaction(
        KiboContextualReaction.analyticsWeeklySummaryAvailable,
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Explicitly rejects the active recommendation without changing the calorie target.
  Future<bool> rejectActiveRecommendation() async {
    final rec = state.activeRecommendation;
    if (rec == null || rec.status != RecommendationStatus.pendingUserApproval) {
      return false;
    }
    try {
      await _analyticsRepository.rejectRecommendation(rec);
      await refreshAnalytics();
      _kiboCompanion.triggerContextualReaction(
        KiboContextualReaction.analyticsNutritionLoggingIncomplete,
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Toggles between sufficient and insufficient dataset modes for UI verification.
  Future<void> toggleDatasetMode() async {
    try {
      final isSufficient =
          await _analyticsRepository.toggleDevelopmentDatasetMode();
      await refreshAnalytics();
      if (isSufficient) {
        _kiboCompanion.triggerContextualReaction(
          KiboContextualReaction.analyticsCalorieRecommendationAvailable,
        );
      } else {
        _kiboCompanion.triggerContextualReaction(
          KiboContextualReaction.analyticsInsufficientEnergyEvidence,
        );
      }
    } catch (_) {}
  }
}

/// Repository provider for weight tracking and recommendation persistence.
///
/// Follows the strict repository selection matrix:
/// - Debug + Dev Mode Enabled -> Local mock repository
/// - Authenticated -> Remote API repository (in Task 07)
/// - Unauthenticated with Dev Mode disabled -> Blocked; never falls back to mock
final analyticsRepositoryProvider = Provider<AnalyticsRepository>((ref) {
  final target = ref.watch(repositoryTargetTypeProvider);
  ref.watch(authControllerProvider.select((state) => state.currentUser?.id));
  final nutritionRepo = ref.watch(nutritionRepositoryProvider);
  switch (target) {
    case RepositoryTargetType.localMock:
      return LocalDevelopmentAnalyticsRepository(
        nutritionRepository: nutritionRepo,
        seedInitialData: true,
      );
    case RepositoryTargetType.remoteApi:
      // Production mode: remote API repository powered by CaloriApiClient.
      final client = ref.watch(caloriApiClientProvider);
      return RemoteAnalyticsRepository(client);
    case RepositoryTargetType.unauthenticatedBlock:
      throw const CaloriUnauthenticatedRepositoryAccessException(
        'Cannot access AnalyticsRepository while unauthenticated when Development Mode is disabled.',
      );
  }
});

/// Main Analytics Dashboard state notifier provider.
///
/// Re-evaluates automatically whenever nutrition, workout, or onboarding state changes.
final analyticsControllerProvider =
    StateNotifierProvider<AnalyticsController, AnalyticsDashboardState>((ref) {
  final target = ref.watch(repositoryTargetTypeProvider);
  final companionController = ref.watch(kiboCompanionProvider.notifier);
  if (target == RepositoryTargetType.unauthenticatedBlock) {
    final emptyNutrition =
        LocalDevelopmentNutritionRepository(seedInitialData: false);
    return AnalyticsController(
      analyticsRepository: LocalDevelopmentAnalyticsRepository(
        nutritionRepository: emptyNutrition,
        seedInitialData: false,
      ),
      nutritionRepository: emptyNutrition,
      workoutRepository:
          LocalDevelopmentWorkoutRepository(seedInitialHistory: false),
      onboardingRepository: LocalDevelopmentUserOnboardingRepository(),
      companionController: companionController,
    );
  }

  final analyticsRepo = ref.watch(analyticsRepositoryProvider);
  final nutritionRepo = ref.watch(nutritionRepositoryProvider);
  final workoutRepo = ref.watch(workoutRepositoryProvider);
  final onboardingRepo = ref.watch(userOnboardingRepositoryProvider);

  final isRemote = target == RepositoryTargetType.remoteApi;
  final controller = AnalyticsController(
    analyticsRepository: analyticsRepo,
    nutritionRepository: nutritionRepo,
    workoutRepository: workoutRepo,
    onboardingRepository: onboardingRepo,
    companionController: companionController,
    referenceDate: isRemote ? AnalyticsController.currentLocalTodayUtc() : null,
  );

  // Listen to upstream controllers so edits in Nutrition, Workout or Onboarding trigger analytics updates without recreating the controller.
  ref.listen(nutritionControllerProvider, (previous, next) {
    controller.refreshAnalytics();
  });
  ref.listen(workoutControllerProvider, (previous, next) {
    controller.refreshAnalytics();
  });
  ref.listen(onboardingControllerProvider, (previous, next) {
    controller.refreshAnalytics();
  });

  return controller;
});
