import '../../../core/network/dto/analytics_dto.dart';
import '../../nutrition/domain/nutrition_models.dart';
import '../../nutrition/domain/nutrition_repository.dart';
import '../../workout/domain/workout_calculator.dart';
import '../../workout/domain/workout_models.dart';
import '../../workout/domain/workout_repository.dart';
import 'analytics_models.dart';
import 'weight_trend_calculator.dart';

/// Repository abstraction for weight measurements, recommendation decisions,
/// and deterministic cross-module analytics aggregation.
abstract class AnalyticsRepository {
  /// Fetches authoritative energy expenditure estimate from backend.
  Future<EnergyEstimateDto?> getEnergyEstimate({
    DateTime? startDate,
    DateTime? endDate,
  });

  /// Returns all weight measurements sorted chronologically (oldest-first).
  Future<List<WeightMeasurement>> getWeightMeasurements();

  /// Adds a new weight measurement. Returns `null` if duplicate date or invalid weight/date.
  Future<WeightMeasurement?> addWeightMeasurement({
    required String dateKey,
    required double weightKg,
    String? notes,
  });

  /// Updates an existing weight measurement by ID.
  Future<WeightMeasurement?> updateWeightMeasurement({
    required String id,
    required String dateKey,
    required double weightKg,
    String? notes,
  });

  /// Deletes a weight measurement by ID.
  Future<void> deleteWeightMeasurement(String id);

  /// Returns the set of rejected recommendation evidence signatures.
  Future<Set<String>> getRejectedSignatures();

  /// Returns the latest user decision (approved or rejected recommendation), if any.
  Future<CalorieTargetRecommendation?> getLatestDecidedRecommendation();

  /// Returns historical decided recommendations (distinguished from active targets).
  Future<List<CalorieTargetRecommendation>> getRecommendationHistory();

  /// Returns the explicitly user-approved calorie target, or null if none approved.
  Future<double?> getConfirmedCalorieTargetKcal();

  /// Records explicit user approval of a recommendation and updates the confirmed target.
  Future<CalorieTargetRecommendation> approveRecommendation(
    CalorieTargetRecommendation recommendation,
  );

  /// Records explicit user rejection of a recommendation without changing the target.
  Future<CalorieTargetRecommendation> rejectRecommendation(
    CalorieTargetRecommendation recommendation,
  );

  /// Toggles between a populated 7-day development dataset and an insufficient/empty dataset.
  Future<bool> toggleDevelopmentDatasetMode();

  bool get isSufficientDatasetMode;
}

/// Local development implementation of [AnalyticsRepository].
///
/// Documented as local development in-memory storage, not production cloud synchronization.
class LocalDevelopmentAnalyticsRepository implements AnalyticsRepository {
  LocalDevelopmentAnalyticsRepository({
    required NutritionRepository nutritionRepository,
    bool seedInitialData = true,
  }) : _nutritionRepo = nutritionRepository {
    if (seedInitialData) {
      _seedSufficientDevelopmentData();
    } else {
      _isSufficientDatasetMode = false;
    }
  }

  final NutritionRepository _nutritionRepo;
  final List<WeightMeasurement> _measurements = [];
  final Set<String> _rejectedSignatures = {};
  final List<CalorieTargetRecommendation> _recommendationHistory = [];
  CalorieTargetRecommendation? _latestDecision;
  double? _confirmedCalorieTargetKcal;
  bool _isSufficientDatasetMode = true;
  int _idCounter = 300;

  String _nextId() {
    _idCounter += 1;
    return 'weight_$_idCounter';
  }

  void _seedSufficientDevelopmentData() {
    _isSufficientDatasetMode = true;
    _measurements
      ..clear()
      ..addAll([
        WeightMeasurement(
          id: 'seed_w_1',
          dateKey: '2026-03-31',
          measuredAt: DateTime.utc(2026, 3, 31, 7, 30),
          weightKg: 74.8,
          notes: 'Morning baseline check-in (Dev Mock)',
        ),
        WeightMeasurement(
          id: 'seed_w_2',
          dateKey: '2026-04-02',
          measuredAt: DateTime.utc(2026, 4, 2, 7, 30),
          weightKg: 74.6,
          notes: 'Post-rest day check-in (Dev Mock)',
        ),
        WeightMeasurement(
          id: 'seed_w_3',
          dateKey: '2026-04-04',
          measuredAt: DateTime.utc(2026, 4, 4, 7, 30),
          weightKg: 74.4,
          notes: 'Training day morning weight (Dev Mock)',
        ),
        WeightMeasurement(
          id: 'seed_w_4',
          dateKey: '2026-04-06',
          measuredAt: DateTime.utc(2026, 4, 6, 7, 30),
          weightKg: 74.2,
          notes: 'Steady weekly trend check-in (Dev Mock)',
        ),
      ]);

    // Ensure 5 of the last 7 days in NutritionRepository have confirmed entries
    // (leaving 2 days unlogged to demonstrate non-zero missing-day handling).
    if (_nutritionRepo is LocalDevelopmentNutritionRepository) {
      final devRepo = _nutritionRepo;
      final foods = devRepo.getAllFoodsSync();
      if (foods.length >= 5) {
        final priorDays = <String>[
          '2026-04-01',
          '2026-04-02',
          '2026-04-03',
          '2026-04-05',
        ];
        for (final dateKey in priorDays) {
          final existing = devRepo.getDailySummarySync(dateKey);
          if (existing.categoriesWithEntriesCount == 0) {
            devRepo.addMealItemSync(
              dateKey: dateKey,
              food: foods[0], // Oats
              portionGrams: 80.0,
              category: MealCategory.breakfast,
            );
            devRepo.addMealItemSync(
              dateKey: dateKey,
              food: foods[2], // Chicken
              portionGrams: 220.0,
              category: MealCategory.lunch,
            );
            devRepo.addMealItemSync(
              dateKey: dateKey,
              food: foods[4], // Salmon
              portionGrams: 180.0,
              category: MealCategory.dinner,
            );
            devRepo.addMealItemSync(
              dateKey: dateKey,
              food: foods[7], // Almonds
              portionGrams: 40.0,
              category: MealCategory.snacks,
            );
            devRepo.updateWaterIntakeSync(
              dateKey: dateKey,
              waterIntakeMl: 2000,
            );
          }
        }
      }
    }
  }

  @override
  bool get isSufficientDatasetMode => _isSufficientDatasetMode;

  List<WeightMeasurement> getWeightMeasurementsSync() {
    final sorted = List<WeightMeasurement>.from(_measurements)
      ..sort((a, b) => a.dateKey.compareTo(b.dateKey));
    return List.unmodifiable(sorted);
  }

  WeightMeasurement? addWeightMeasurementSync({
    required String dateKey,
    required double weightKg,
    String? notes,
  }) {
    final trimmedDate = dateKey.trim();
    if (!WeightTrendCalculator.isValidDateKey(trimmedDate) ||
        !WeightTrendCalculator.isValidWeightKg(weightKg)) {
      return null;
    }

    final duplicateExists = _measurements.any((m) => m.dateKey == trimmedDate);
    if (duplicateExists) {
      return null;
    }

    final created = WeightMeasurement(
      id: _nextId(),
      dateKey: trimmedDate,
      measuredAt: DateTime.parse('${trimmedDate}T07:30:00Z'),
      weightKg: WeightTrendCalculator.roundMetric(weightKg),
      notes: notes,
    );
    _measurements.add(created);
    return created;
  }

  WeightMeasurement? updateWeightMeasurementSync({
    required String id,
    required String dateKey,
    required double weightKg,
    String? notes,
  }) {
    final trimmedDate = dateKey.trim();
    if (!WeightTrendCalculator.isValidDateKey(trimmedDate) ||
        !WeightTrendCalculator.isValidWeightKg(weightKg)) {
      return null;
    }

    final duplicateOther = _measurements.any(
      (m) => m.id != id && m.dateKey == trimmedDate,
    );
    if (duplicateOther) {
      return null;
    }

    final index = _measurements.indexWhere((m) => m.id == id);
    if (index < 0) {
      return null;
    }

    final updated = _measurements[index].copyWith(
      dateKey: trimmedDate,
      measuredAt: DateTime.parse('${trimmedDate}T07:30:00Z'),
      weightKg: WeightTrendCalculator.roundMetric(weightKg),
      notes: notes,
    );
    _measurements[index] = updated;
    return updated;
  }

  void deleteWeightMeasurementSync(String id) {
    _measurements.removeWhere((m) => m.id == id);
  }

  Set<String> getRejectedSignaturesSync() =>
      Set.unmodifiable(_rejectedSignatures);

  CalorieTargetRecommendation? getLatestDecidedRecommendationSync() =>
      _latestDecision;

  List<CalorieTargetRecommendation> getRecommendationHistorySync() =>
      List.unmodifiable(_recommendationHistory);

  double? getConfirmedCalorieTargetKcalSync() => _confirmedCalorieTargetKcal;

  CalorieTargetRecommendation approveRecommendationSync(
    CalorieTargetRecommendation recommendation,
  ) {
    final approved = recommendation.copyWith(
      status: RecommendationStatus.approvedByUser,
      decidedAt: DateTime.utc(2026, 4, 6, 20, 0),
    );
    _latestDecision = approved;
    _recommendationHistory.add(approved);
    _confirmedCalorieTargetKcal = approved.proposedTargetKcal;
    _nutritionRepo.setOptionalTargets(
      dateKey: '2026-04-06',
      calorieTargetKcal: approved.proposedTargetKcal,
      proteinTargetGrams: 140.0,
    );
    return approved;
  }

  CalorieTargetRecommendation rejectRecommendationSync(
    CalorieTargetRecommendation recommendation,
  ) {
    final rejected = recommendation.copyWith(
      status: RecommendationStatus.rejectedByUser,
      decidedAt: DateTime.utc(2026, 4, 6, 20, 0),
    );
    _latestDecision = rejected;
    _recommendationHistory.add(rejected);
    _rejectedSignatures.add(recommendation.evidenceSignature);
    // Explicitly preserve existing target without applying the rejected proposal.
    return rejected;
  }

  bool toggleDevelopmentDatasetModeSync() {
    if (_isSufficientDatasetMode) {
      _isSufficientDatasetMode = false;
      // Leave only 1 weight measurement so trend & energy estimation enter insufficient-data state.
      if (_measurements.length > 1) {
        final latest = _measurements.last;
        _measurements
          ..clear()
          ..add(latest);
      }
    } else {
      _seedSufficientDevelopmentData();
    }
    return _isSufficientDatasetMode;
  }

  // ===========================================================================
  // Asynchronous AnalyticsRepository Overrides (Option B)
  // ===========================================================================

  @override
  Future<EnergyEstimateDto?> getEnergyEstimate({
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    // Isolated local development mock implementation: returns null to indicate uncalibrated
    // or unapproved state without fabricating an estimate.
    return null;
  }

  @override
  Future<List<WeightMeasurement>> getWeightMeasurements() async =>
      getWeightMeasurementsSync();

  @override
  Future<WeightMeasurement?> addWeightMeasurement({
    required String dateKey,
    required double weightKg,
    String? notes,
  }) async =>
      addWeightMeasurementSync(
        dateKey: dateKey,
        weightKg: weightKg,
        notes: notes,
      );

  @override
  Future<WeightMeasurement?> updateWeightMeasurement({
    required String id,
    required String dateKey,
    required double weightKg,
    String? notes,
  }) async =>
      updateWeightMeasurementSync(
        id: id,
        dateKey: dateKey,
        weightKg: weightKg,
        notes: notes,
      );

  @override
  Future<void> deleteWeightMeasurement(String id) async =>
      deleteWeightMeasurementSync(id);

  @override
  Future<Set<String>> getRejectedSignatures() async =>
      getRejectedSignaturesSync();

  @override
  Future<CalorieTargetRecommendation?> getLatestDecidedRecommendation() async =>
      getLatestDecidedRecommendationSync();

  @override
  Future<List<CalorieTargetRecommendation>> getRecommendationHistory() async =>
      getRecommendationHistorySync();

  @override
  Future<double?> getConfirmedCalorieTargetKcal() async =>
      getConfirmedCalorieTargetKcalSync();

  @override
  Future<CalorieTargetRecommendation> approveRecommendation(
    CalorieTargetRecommendation recommendation,
  ) async =>
      approveRecommendationSync(recommendation);

  @override
  Future<CalorieTargetRecommendation> rejectRecommendation(
    CalorieTargetRecommendation recommendation,
  ) async =>
      rejectRecommendationSync(recommendation);

  @override
  Future<bool> toggleDevelopmentDatasetMode() async =>
      toggleDevelopmentDatasetModeSync();
}

/// Pure cross-module aggregation helper reading directly from [NutritionRepository]
/// and [WorkoutRepository] without duplicating records.
abstract final class AnalyticsAggregator {
  static List<String> buildDateRangeKeys({
    required DateTime endDate,
    required int daysCount,
  }) {
    final keys = <String>[];
    for (var i = daysCount - 1; i >= 0; i--) {
      final date = endDate.subtract(Duration(days: i));
      final year = date.year.toString().padLeft(4, '0');
      final month = date.month.toString().padLeft(2, '0');
      final day = date.day.toString().padLeft(2, '0');
      keys.add('$year-$month-$day');
    }
    return keys;
  }

  /// Asynchronously aggregates confirmed-only nutrition records across the requested date keys
  /// without requiring a specific local repository implementation.
  static Future<NutritionAnalyticsSummary> aggregateNutritionAsync({
    required NutritionRepository nutritionRepository,
    required List<String> dateKeys,
    required double? confirmedCalorieTargetKcal,
  }) async {
    if (dateKeys.isEmpty) {
      return const NutritionAnalyticsSummary(
        totalDaysInRange: 0,
        loggedDaysCount: 0,
        loggingConsistencyRatio: 0.0,
        averageWaterIntakeMl: 0.0,
        dailyPoints: [],
      );
    }

    var loggedDays = 0;
    var sumCalories = 0.0;
    var sumProtein = 0.0;
    var sumCarbs = 0.0;
    var sumFat = 0.0;
    var sumWaterMl = 0;
    final points = <DailyNutritionAnalyticsPoint>[];

    for (final key in dateKeys) {
      final daySummary = await nutritionRepository.getDailySummary(key);
      final totals = daySummary.dailyTotals;
      final hasLogs = daySummary.categoriesWithEntriesCount > 0 &&
          totals.caloriesKcal > 0;

      if (hasLogs) {
        loggedDays += 1;
        sumCalories += totals.caloriesKcal;
        sumProtein += totals.proteinGrams;
        sumCarbs += totals.carbsGrams;
        sumFat += totals.fatGrams;
      }
      sumWaterMl += daySummary.waterIntakeMl;

      points.add(
        DailyNutritionAnalyticsPoint(
          dateKey: key,
          hasConfirmedLogs: hasLogs,
          confirmedCaloriesKcal: hasLogs ? totals.caloriesKcal : null,
          waterIntakeMl: daySummary.waterIntakeMl,
        ),
      );
    }

    final consistency = WeightTrendCalculator.roundMetric(
          (loggedDays / dateKeys.length) * 100.0,
        ) /
        100.0;

    return NutritionAnalyticsSummary(
      totalDaysInRange: dateKeys.length,
      loggedDaysCount: loggedDays,
      loggingConsistencyRatio: consistency,
      averageDailyCaloriesKcal: loggedDays > 0
          ? WeightTrendCalculator.roundMetric(sumCalories / loggedDays)
          : null,
      averageDailyProteinGrams: loggedDays > 0
          ? WeightTrendCalculator.roundMetric(sumProtein / loggedDays)
          : null,
      averageDailyCarbsGrams: loggedDays > 0
          ? WeightTrendCalculator.roundMetric(sumCarbs / loggedDays)
          : null,
      averageDailyFatGrams: loggedDays > 0
          ? WeightTrendCalculator.roundMetric(sumFat / loggedDays)
          : null,
      averageWaterIntakeMl: WeightTrendCalculator.roundMetric(
        sumWaterMl / dateKeys.length,
      ),
      confirmedCalorieTargetKcal: confirmedCalorieTargetKcal,
      dailyPoints: points,
    );
  }

  /// Aggregates confirmed-only nutrition records across the requested date keys.
  ///
  /// Missing days (`categoriesWithEntriesCount == 0`) are never averaged as zero calories.
  static NutritionAnalyticsSummary aggregateNutrition({
    required NutritionRepository nutritionRepository,
    required List<String> dateKeys,
    required double? confirmedCalorieTargetKcal,
  }) {
    if (dateKeys.isEmpty) {
      return const NutritionAnalyticsSummary(
        totalDaysInRange: 0,
        loggedDaysCount: 0,
        loggingConsistencyRatio: 0.0,
        averageWaterIntakeMl: 0.0,
        dailyPoints: [],
      );
    }

    var loggedDays = 0;
    var sumCalories = 0.0;
    var sumProtein = 0.0;
    var sumCarbs = 0.0;
    var sumFat = 0.0;
    var sumWaterMl = 0;
    final points = <DailyNutritionAnalyticsPoint>[];

    for (final key in dateKeys) {
      final daySummary = nutritionRepository is LocalDevelopmentNutritionRepository
          ? nutritionRepository.getDailySummarySync(key)
          : DailyNutritionSummary(
              dateKey: key,
              mealsByCategory: const {},
              waterIntakeMl: 0,
            );
      final totals = daySummary.dailyTotals;
      final hasLogs = daySummary.categoriesWithEntriesCount > 0 &&
          totals.caloriesKcal > 0;

      if (hasLogs) {
        loggedDays += 1;
        sumCalories += totals.caloriesKcal;
        sumProtein += totals.proteinGrams;
        sumCarbs += totals.carbsGrams;
        sumFat += totals.fatGrams;
      }
      sumWaterMl += daySummary.waterIntakeMl;

      points.add(
        DailyNutritionAnalyticsPoint(
          dateKey: key,
          hasConfirmedLogs: hasLogs,
          confirmedCaloriesKcal: hasLogs ? totals.caloriesKcal : null,
          waterIntakeMl: daySummary.waterIntakeMl,
        ),
      );
    }

    final consistency = WeightTrendCalculator.roundMetric(
          (loggedDays / dateKeys.length) * 100.0,
        ) /
        100.0;

    return NutritionAnalyticsSummary(
      totalDaysInRange: dateKeys.length,
      loggedDaysCount: loggedDays,
      loggingConsistencyRatio: consistency,
      averageDailyCaloriesKcal: loggedDays > 0
          ? WeightTrendCalculator.roundMetric(sumCalories / loggedDays)
          : null,
      averageDailyProteinGrams: loggedDays > 0
          ? WeightTrendCalculator.roundMetric(sumProtein / loggedDays)
          : null,
      averageDailyCarbsGrams: loggedDays > 0
          ? WeightTrendCalculator.roundMetric(sumCarbs / loggedDays)
          : null,
      averageDailyFatGrams: loggedDays > 0
          ? WeightTrendCalculator.roundMetric(sumFat / loggedDays)
          : null,
      averageWaterIntakeMl: WeightTrendCalculator.roundMetric(
        sumWaterMl / dateKeys.length,
      ),
      confirmedCalorieTargetKcal: confirmedCalorieTargetKcal,
      dailyPoints: points,
    );
  }

  /// Asynchronously aggregates completed-only workout sessions and valid completed sets
  /// within the date window without requiring a concrete local repository implementation.
  static Future<WorkoutAnalyticsSummary> aggregateWorkoutsAsync({
    required WorkoutRepository workoutRepository,
    required List<String> dateKeys,
  }) async {
    if (dateKeys.isEmpty) {
      return const WorkoutAnalyticsSummary(
        totalDaysInRange: 0,
        completedSessionsCount: 0,
        weeklyFrequency: 0.0,
        totalDurationMinutes: 0,
        totalCompletedSets: 0,
        totalCompletedReps: 0,
        totalVolumeKg: 0.0,
        personalRecordsCount: 0,
      );
    }

    final startKey = dateKeys.first;
    final endKey = dateKeys.last;
    final allCompleted = await workoutRepository.getCompletedSessions();
    final inRange = allCompleted
        .where(
          (s) =>
              s.isCompleted &&
              s.dateKey.compareTo(startKey) >= 0 &&
              s.dateKey.compareTo(endKey) <= 0,
        )
        .toList(growable: false);

    final summary = WorkoutCalculator.calculateWorkoutSummary(inRange);
    final prs = WorkoutCalculator.calculatePersonalRecords(allCompleted);
    final weeks = dateKeys.length / 7.0;
    final weeklyFreq = weeks <= 0
        ? summary.totalSessions.toDouble()
        : WeightTrendCalculator.roundMetric(summary.totalSessions / weeks);

    return WorkoutAnalyticsSummary(
      totalDaysInRange: dateKeys.length,
      completedSessionsCount: summary.totalSessions,
      weeklyFrequency: weeklyFreq,
      totalDurationMinutes: summary.totalDurationMinutes,
      totalCompletedSets: summary.totalCompletedSets,
      totalCompletedReps: summary.totalCompletedReps,
      totalVolumeKg: summary.totalVolumeKg,
      personalRecordsCount: prs.length,
    );
  }

  /// Aggregates completed-only workout sessions and valid completed sets within the date window.
  static WorkoutAnalyticsSummary aggregateWorkouts({
    required WorkoutRepository workoutRepository,
    required List<String> dateKeys,
  }) {
    if (dateKeys.isEmpty) {
      return const WorkoutAnalyticsSummary(
        totalDaysInRange: 0,
        completedSessionsCount: 0,
        weeklyFrequency: 0.0,
        totalDurationMinutes: 0,
        totalCompletedSets: 0,
        totalCompletedReps: 0,
        totalVolumeKg: 0.0,
        personalRecordsCount: 0,
      );
    }

    final startKey = dateKeys.first;
    final endKey = dateKeys.last;
    final allCompleted = workoutRepository is LocalDevelopmentWorkoutRepository
        ? workoutRepository.getCompletedSessionsSync()
        : const <WorkoutSession>[];
    final inRange = allCompleted
        .where(
          (s) =>
              s.isCompleted &&
              s.dateKey.compareTo(startKey) >= 0 &&
              s.dateKey.compareTo(endKey) <= 0,
        )
        .toList(growable: false);

    final summary = WorkoutCalculator.calculateWorkoutSummary(inRange);
    final prs = WorkoutCalculator.calculatePersonalRecords(allCompleted);
    final weeks = dateKeys.length / 7.0;
    final weeklyFreq = weeks <= 0
        ? summary.totalSessions.toDouble()
        : WeightTrendCalculator.roundMetric(summary.totalSessions / weeks);

    return WorkoutAnalyticsSummary(
      totalDaysInRange: dateKeys.length,
      completedSessionsCount: summary.totalSessions,
      weeklyFrequency: weeklyFreq,
      totalDurationMinutes: summary.totalDurationMinutes,
      totalCompletedSets: summary.totalCompletedSets,
      totalCompletedReps: summary.totalCompletedReps,
      totalVolumeKg: summary.totalVolumeKg,
      personalRecordsCount: prs.length,
    );
  }
}
