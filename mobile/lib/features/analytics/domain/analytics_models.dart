import 'package:flutter/foundation.dart';

import '../../onboarding/domain/onboarding_models.dart';

/// Date range windows supported by the Analytics Dashboard.
enum AnalyticsDateRange {
  daily(1),
  weekly(7),
  monthly(30);

  const AnalyticsDateRange(this.daysCount);

  final int daysCount;
}

/// Immutable body weight measurement record in metric kilograms (`kg`).
@immutable
class WeightMeasurement {
  const WeightMeasurement({
    required this.id,
    required this.dateKey,
    required this.measuredAt,
    required this.weightKg,
    this.notes,
    this.isDevelopmentMockData = true,
  });

  final String id;
  final String dateKey;
  final DateTime measuredAt;
  final double weightKg;
  final String? notes;
  final bool isDevelopmentMockData;

  WeightMeasurement copyWith({
    String? id,
    String? dateKey,
    DateTime? measuredAt,
    double? weightKg,
    String? notes,
  }) {
    return WeightMeasurement(
      id: id ?? this.id,
      dateKey: dateKey ?? this.dateKey,
      measuredAt: measuredAt ?? this.measuredAt,
      weightKg: weightKg ?? this.weightKg,
      notes: notes ?? this.notes,
      isDevelopmentMockData: isDevelopmentMockData,
    );
  }
}

/// Chronological collection of [WeightMeasurement] entries and optional user goal context.
@immutable
class WeightHistory {
  const WeightHistory({
    required this.measurements,
    this.optionalTargetWeightKg,
    this.optionalPrimaryGoal,
  });

  final List<WeightMeasurement> measurements;
  final double? optionalTargetWeightKg;
  final FitnessGoalType? optionalPrimaryGoal;

  bool get isEmpty => measurements.isEmpty;
}

/// Alignment of smoothed weight trend against the user's selected goal.
enum WeightGoalComparison {
  insufficientData,
  alignedWithGoal,
  stableVariance,
  divergingFromGoal,
}

/// Single point in a weight visualization distinguishing raw vs smoothed values.
@immutable
class WeightTrendPoint {
  const WeightTrendPoint({
    required this.dateKey,
    required this.rawWeightKg,
    this.smoothedWeightKg,
  });

  final String dateKey;
  final double rawWeightKg;

  /// Null when fewer than 3 measurements exist to avoid fabricating a trend.
  final double? smoothedWeightKg;
}

/// Deterministic weight trend summary separating raw check-ins from smoothed trends.
@immutable
class WeightTrendSummary {
  const WeightTrendSummary({
    required this.measurementCount,
    this.latestWeightKg,
    this.previousWeightKg,
    this.changeFromPreviousKg,
    this.periodChangeKg,
    this.weeklyAverageWeightKg,
    required this.hasSufficientDataForTrend,
    required this.goalComparison,
    required this.points,
  });

  final int measurementCount;
  final double? latestWeightKg;
  final double? previousWeightKg;
  final double? changeFromPreviousKg;
  final double? periodChangeKg;

  /// Null when fewer than 3 measurements exist in the window.
  final double? weeklyAverageWeightKg;

  /// True only when at least 3 measurements exist (never infers a trend from 1–2 points).
  final bool hasSufficientDataForTrend;

  final WeightGoalComparison goalComparison;
  final List<WeightTrendPoint> points;
}

/// Daily calorie and hydration point for analytics charts.
@immutable
class DailyNutritionAnalyticsPoint {
  const DailyNutritionAnalyticsPoint({
    required this.dateKey,
    required this.hasConfirmedLogs,
    this.confirmedCaloriesKcal,
    required this.waterIntakeMl,
  });

  final String dateKey;
  final bool hasConfirmedLogs;

  /// Null when no confirmed meal logs exist on that date (distinguished from 0).
  final double? confirmedCaloriesKcal;
  final int waterIntakeMl;
}

/// Aggregated nutrition statistics over a selected date range using only confirmed entries.
@immutable
class NutritionAnalyticsSummary {
  const NutritionAnalyticsSummary({
    required this.totalDaysInRange,
    required this.loggedDaysCount,
    required this.loggingConsistencyRatio,
    this.averageDailyCaloriesKcal,
    this.averageDailyProteinGrams,
    this.averageDailyCarbsGrams,
    this.averageDailyFatGrams,
    required this.averageWaterIntakeMl,
    this.confirmedCalorieTargetKcal,
    required this.dailyPoints,
  });

  final int totalDaysInRange;
  final int loggedDaysCount;
  final double loggingConsistencyRatio;

  /// Null when `loggedDaysCount == 0` (missing days are never averaged as zero intake).
  final double? averageDailyCaloriesKcal;
  final double? averageDailyProteinGrams;
  final double? averageDailyCarbsGrams;
  final double? averageDailyFatGrams;
  final double averageWaterIntakeMl;
  final double? confirmedCalorieTargetKcal;
  final List<DailyNutritionAnalyticsPoint> dailyPoints;

  bool get hasConfirmedLogs => loggedDaysCount > 0;
}

/// Aggregated workout statistics over a selected date range using only completed valid sets.
@immutable
class WorkoutAnalyticsSummary {
  const WorkoutAnalyticsSummary({
    required this.totalDaysInRange,
    required this.completedSessionsCount,
    required this.weeklyFrequency,
    required this.totalDurationMinutes,
    required this.totalCompletedSets,
    required this.totalCompletedReps,
    required this.totalVolumeKg,
    required this.personalRecordsCount,
  });

  final int totalDaysInRange;
  final int completedSessionsCount;
  final double weeklyFrequency;
  final int totalDurationMinutes;
  final int totalCompletedSets;
  final int totalCompletedReps;
  final double totalVolumeKg;
  final int personalRecordsCount;

  bool get hasCompletedWorkouts => completedSessionsCount > 0;
}

/// Calibration status tracking progress toward the 30-day adaptive calibration window.
@immutable
class CalibrationStatus {
  const CalibrationStatus({
    this.initialCalibrationDaysRequired = 30,
    required this.observedDays,
    required this.loggedNutritionDays,
    required this.weightMeasurementCount,
    required this.isCalibrationComplete,
    required this.dataCompletenessRatio,
    required this.missingActivityDataDetected,
  });

  final int initialCalibrationDaysRequired;
  final int observedDays;
  final int loggedNutritionDays;
  final int weightMeasurementCount;
  final bool isCalibrationComplete;
  final double dataCompletenessRatio;
  final bool missingActivityDataDetected;
}

/// Confidence level of an evidence-based energy/calorie recommendation.
enum RecommendationConfidence {
  insufficient,
  low,
  moderate,
  high,
}

/// Lifecycle status of a calorie target recommendation.
enum RecommendationStatus {
  insufficientData,
  pendingUserApproval,
  approvedByUser,
  rejectedByUser,
}

/// Supporting evidence bundle for an energy expenditure estimate.
@immutable
class EnergyEvidence {
  const EnergyEvidence({
    required this.periodStartDateKey,
    required this.periodEndDateKey,
    required this.observedDays,
    required this.loggedNutritionDays,
    required this.weightMeasurementsCount,
    this.averageConfirmedIntakeKcal,
    required this.smoothedWeightChangeKg,
    required this.dataCompletenessRatio,
    required this.missingActivityDataDetected,
  });

  final String periodStartDateKey;
  final String periodEndDateKey;
  final int observedDays;
  final int loggedNutritionDays;
  final int weightMeasurementsCount;
  final double? averageConfirmedIntakeKcal;
  final double smoothedWeightChangeKg;
  final double dataCompletenessRatio;
  final bool missingActivityDataDetected;
}

/// Deterministic rough energy expenditure estimate (never presented as direct metabolic measurement).
@immutable
class EnergyEstimate {
  const EnergyEstimate({
    required this.estimatedExpenditureKcal,
    required this.calculationMethodVersion,
    required this.confidence,
    required this.evidence,
    this.calculationStatus,
    this.bmrKcal,
    this.bmrNotes,
    this.modelUncertaintyNotes,
  });

  final double estimatedExpenditureKcal;
  final String calculationMethodVersion;
  final RecommendationConfidence confidence;
  final EnergyEvidence evidence;
  final String? calculationStatus;
  final int? bmrKcal;
  final String? bmrNotes;
  final String? modelUncertaintyNotes;
}

/// Proposed calorie target recommendation requiring explicit user approval.
///
/// Targets never change automatically, and rejected recommendations are not
/// re-proposed unless `evidenceSignature` changes with meaningful new evidence.
@immutable
class CalorieTargetRecommendation {
  const CalorieTargetRecommendation({
    required this.id,
    this.previousTargetKcal,
    required this.proposedTargetKcal,
    required this.energyEstimate,
    required this.evidencePeriodLabel,
    required this.dataCompletenessRatio,
    required this.confidence,
    required this.calculationMethodVersion,
    required this.explanationEn,
    required this.explanationTr,
    required this.status,
    required this.evidenceSignature,
    this.decidedAt,
  });

  final String id;
  final double? previousTargetKcal;
  final double proposedTargetKcal;
  final EnergyEstimate energyEstimate;
  final String evidencePeriodLabel;
  final double dataCompletenessRatio;
  final RecommendationConfidence confidence;
  final String calculationMethodVersion;
  final String explanationEn;
  final String explanationTr;
  final RecommendationStatus status;
  final String evidenceSignature;
  final DateTime? decidedAt;

  String localizedExplanation(String languageCode) {
    return languageCode == 'tr' ? explanationTr : explanationEn;
  }

  CalorieTargetRecommendation copyWith({
    RecommendationStatus? status,
    DateTime? decidedAt,
  }) {
    return CalorieTargetRecommendation(
      id: id,
      previousTargetKcal: previousTargetKcal,
      proposedTargetKcal: proposedTargetKcal,
      energyEstimate: energyEstimate,
      evidencePeriodLabel: evidencePeriodLabel,
      dataCompletenessRatio: dataCompletenessRatio,
      confidence: confidence,
      calculationMethodVersion: calculationMethodVersion,
      explanationEn: explanationEn,
      explanationTr: explanationTr,
      status: status ?? this.status,
      evidenceSignature: evidenceSignature,
      decidedAt: decidedAt ?? this.decidedAt,
    );
  }
}
