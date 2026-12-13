import 'package:flutter/foundation.dart';

import '../../../features/analytics/domain/analytics_models.dart';
import 'json_numeric_parser.dart';

/// DTO corresponding to backend `WeightMeasurementResponse` schema.
@immutable
class WeightMeasurementDto {
  const WeightMeasurementDto({
    required this.id,
    this.userId,
    required this.logDate,
    required this.measuredAt,
    required this.weightKg,
    this.bodyFatPercentage,
    this.source = 'manual_entry',
    this.notes,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String? userId;
  final String logDate;
  final DateTime measuredAt;
  final double weightKg;
  final double? bodyFatPercentage;
  final String source;
  final String? notes;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory WeightMeasurementDto.fromJson(Map<String, dynamic> json) {
    return WeightMeasurementDto(
      id: json['id'] as String,
      userId: json['user_id'] as String?,
      logDate: ((json['log_date'] ?? json['date_key']) as String?) ?? '',
      measuredAt: DateTime.parse(json['measured_at'] as String),
      weightKg: parseRequiredDouble(json['weight_kg'], fieldName: 'weight_kg'),
      bodyFatPercentage: parseNullableDouble(json['body_fat_percentage']),
      source: (json['source'] as String?) ?? 'manual_entry',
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
      if (userId != null) 'user_id': userId,
      'log_date': logDate,
      'measured_at': measuredAt.toIso8601String(),
      'weight_kg': weightKg,
      if (bodyFatPercentage != null)
        'body_fat_percentage': bodyFatPercentage,
      'source': source,
      if (notes != null) 'notes': notes,
      if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
      if (updatedAt != null) 'updated_at': updatedAt!.toIso8601String(),
    };
  }

  /// Converts DTO to domain [WeightMeasurement] model.
  WeightMeasurement toDomain() {
    return WeightMeasurement(
      id: id,
      dateKey: logDate,
      measuredAt: measuredAt,
      weightKg: weightKg,
      notes: notes,
      isDevelopmentMockData: false,
    );
  }

  /// Creates DTO from domain [WeightMeasurement] model.
  static WeightMeasurementDto fromDomain(
    WeightMeasurement measurement, {
    String? userId,
    String source = 'manual_entry',
  }) {
    return WeightMeasurementDto(
      id: measurement.id,
      userId: userId,
      logDate: measurement.dateKey,
      measuredAt: measurement.measuredAt,
      weightKg: measurement.weightKg,
      source: source,
      notes: measurement.notes,
    );
  }
}

/// DTO corresponding to backend `WeightTrendPointResponse` schema.
@immutable
class WeightTrendPointDto {
  const WeightTrendPointDto({
    required this.date,
    required this.rawWeightKg,
    this.smoothedWeightKg,
  });

  final String date;
  final double rawWeightKg;
  final double? smoothedWeightKg;

  factory WeightTrendPointDto.fromJson(Map<String, dynamic> json) {
    return WeightTrendPointDto(
      date: json['date'] as String,
      rawWeightKg:
          parseRequiredDouble(json['raw_weight_kg'], fieldName: 'raw_weight_kg'),
      smoothedWeightKg: parseNullableDouble(json['smoothed_weight_kg']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'date': date,
      'raw_weight_kg': rawWeightKg,
      if (smoothedWeightKg != null) 'smoothed_weight_kg': smoothedWeightKg,
    };
  }

  WeightTrendPoint toDomain() {
    return WeightTrendPoint(
      dateKey: date,
      rawWeightKg: rawWeightKg,
      smoothedWeightKg: smoothedWeightKg,
    );
  }
}

/// DTO corresponding to backend `WeightTrendSummaryResponse` schema.
@immutable
class WeightTrendSummaryDto {
  const WeightTrendSummaryDto({
    required this.measurementCount,
    this.latestWeightKg,
    this.previousWeightKg,
    this.changeFromPreviousKg,
    this.periodChangeKg,
    this.weeklyAverageWeightKg,
    required this.hasSufficientDataForTrend,
    required this.goalComparison,
    required this.points,
    this.periodStartDate,
    this.periodEndDate,
  });

  final int measurementCount;
  final double? latestWeightKg;
  final double? previousWeightKg;
  final double? changeFromPreviousKg;
  final double? periodChangeKg;
  final double? weeklyAverageWeightKg;
  final bool hasSufficientDataForTrend;
  final String goalComparison;
  final List<WeightTrendPointDto> points;
  final String? periodStartDate;
  final String? periodEndDate;

  factory WeightTrendSummaryDto.fromJson(Map<String, dynamic> json) {
    final rawPoints = json['points'];
    final pointList = <WeightTrendPointDto>[];
    if (rawPoints is List) {
      for (final p in rawPoints) {
        if (p is Map<String, dynamic>) {
          pointList.add(WeightTrendPointDto.fromJson(p));
        }
      }
    }

    return WeightTrendSummaryDto(
      measurementCount: parseRequiredInt(
        json['measurement_count'],
        fieldName: 'measurement_count',
        fallback: 0,
      ),
      latestWeightKg: parseNullableDouble(json['latest_weight_kg']),
      previousWeightKg: parseNullableDouble(json['previous_weight_kg']),
      changeFromPreviousKg:
          parseNullableDouble(json['change_from_previous_kg']),
      periodChangeKg: parseNullableDouble(json['period_change_kg']),
      weeklyAverageWeightKg:
          parseNullableDouble(json['weekly_average_weight_kg']),
      hasSufficientDataForTrend:
          (json['has_sufficient_data_for_trend'] as bool?) ?? false,
      goalComparison:
          (json['goal_comparison'] as String?) ?? 'insufficient_data',
      points: pointList,
      periodStartDate: json['period_start_date'] as String?,
      periodEndDate: json['period_end_date'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'measurement_count': measurementCount,
      if (latestWeightKg != null) 'latest_weight_kg': latestWeightKg,
      if (previousWeightKg != null) 'previous_weight_kg': previousWeightKg,
      if (changeFromPreviousKg != null)
        'change_from_previous_kg': changeFromPreviousKg,
      if (periodChangeKg != null) 'period_change_kg': periodChangeKg,
      if (weeklyAverageWeightKg != null)
        'weekly_average_weight_kg': weeklyAverageWeightKg,
      'has_sufficient_data_for_trend': hasSufficientDataForTrend,
      'goal_comparison': goalComparison,
      'points': points.map((e) => e.toJson()).toList(),
      if (periodStartDate != null) 'period_start_date': periodStartDate,
      if (periodEndDate != null) 'period_end_date': periodEndDate,
    };
  }

  /// Converts DTO to domain [WeightTrendSummary] model.
  WeightTrendSummary toDomain() {
    WeightGoalComparison comp = WeightGoalComparison.insufficientData;
    switch (goalComparison.toLowerCase()) {
      case 'aligned_with_goal':
      case 'alignedwithgoal':
        comp = WeightGoalComparison.alignedWithGoal;
        break;
      case 'stable_variance':
      case 'stablevariance':
        comp = WeightGoalComparison.stableVariance;
        break;
      case 'diverging_from_goal':
      case 'divergingfromgoal':
        comp = WeightGoalComparison.divergingFromGoal;
        break;
      default:
        comp = WeightGoalComparison.insufficientData;
    }

    return WeightTrendSummary(
      measurementCount: measurementCount,
      latestWeightKg: latestWeightKg,
      previousWeightKg: previousWeightKg,
      changeFromPreviousKg: changeFromPreviousKg,
      periodChangeKg: periodChangeKg,
      weeklyAverageWeightKg: weeklyAverageWeightKg,
      hasSufficientDataForTrend: hasSufficientDataForTrend,
      goalComparison: comp,
      points: points.map((e) => e.toDomain()).toList(),
    );
  }
}

/// DTO corresponding to backend `EnergyEvidenceResponse` schema.
@immutable
class EnergyEvidenceDto {
  const EnergyEvidenceDto({
    required this.periodStartDate,
    required this.periodEndDate,
    required this.observedDays,
    required this.loggedNutritionDays,
    required this.weightMeasurementsCount,
    this.averageConfirmedIntakeKcal,
    required this.smoothedWeightChangeKg,
    required this.dataCompletenessRatio,
    required this.missingActivityDataDetected,
  });

  final String periodStartDate;
  final String periodEndDate;
  final int observedDays;
  final int loggedNutritionDays;
  final int weightMeasurementsCount;
  final double? averageConfirmedIntakeKcal;
  final double smoothedWeightChangeKg;
  final double dataCompletenessRatio;
  final bool missingActivityDataDetected;

  factory EnergyEvidenceDto.fromJson(Map<String, dynamic> json) {
    return EnergyEvidenceDto(
      periodStartDate: json['period_start_date'] as String,
      periodEndDate: json['period_end_date'] as String,
      observedDays: parseRequiredInt(
        json['observed_days'],
        fieldName: 'observed_days',
        fallback: 0,
      ),
      loggedNutritionDays: parseRequiredInt(
        json['logged_nutrition_days'],
        fieldName: 'logged_nutrition_days',
        fallback: 0,
      ),
      weightMeasurementsCount: parseRequiredInt(
        json['weight_measurements_count'],
        fieldName: 'weight_measurements_count',
        fallback: 0,
      ),
      averageConfirmedIntakeKcal: parseNullableDouble(
        json['average_confirmed_intake_kcal'],
      ),
      smoothedWeightChangeKg: parseRequiredDouble(
        json['smoothed_weight_change_kg'],
        fieldName: 'smoothed_weight_change_kg',
        fallback: 0.0,
      ),
      dataCompletenessRatio: parseRequiredDouble(
        json['data_completeness_ratio'],
        fieldName: 'data_completeness_ratio',
        fallback: 0.0,
      ),
      missingActivityDataDetected:
          (json['missing_activity_data_detected'] as bool?) ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'period_start_date': periodStartDate,
      'period_end_date': periodEndDate,
      'observed_days': observedDays,
      'logged_nutrition_days': loggedNutritionDays,
      'weight_measurements_count': weightMeasurementsCount,
      if (averageConfirmedIntakeKcal != null)
        'average_confirmed_intake_kcal': averageConfirmedIntakeKcal,
      'smoothed_weight_change_kg': smoothedWeightChangeKg,
      'data_completeness_ratio': dataCompletenessRatio,
      'missing_activity_data_detected': missingActivityDataDetected,
    };
  }

  EnergyEvidence toDomain() {
    return EnergyEvidence(
      periodStartDateKey: periodStartDate,
      periodEndDateKey: periodEndDate,
      observedDays: observedDays,
      loggedNutritionDays: loggedNutritionDays,
      weightMeasurementsCount: weightMeasurementsCount,
      averageConfirmedIntakeKcal: averageConfirmedIntakeKcal,
      smoothedWeightChangeKg: smoothedWeightChangeKg,
      dataCompletenessRatio: dataCompletenessRatio,
      missingActivityDataDetected: missingActivityDataDetected,
    );
  }
}

/// DTO corresponding to backend `CalibrationStatusResponse` schema.
@immutable
class CalibrationStatusDto {
  const CalibrationStatusDto({
    this.initialCalibrationDaysRequired = 30,
    required this.observedDays,
    required this.loggedNutritionDays,
    required this.weightMeasurementCount,
    required this.isCalibrationComplete,
    required this.dataCompletenessRatio,
    required this.missingActivityDataDetected,
    this.status = 'calibrating',
  });

  final int initialCalibrationDaysRequired;
  final int observedDays;
  final int loggedNutritionDays;
  final int weightMeasurementCount;
  final bool isCalibrationComplete;
  final double dataCompletenessRatio;
  final bool missingActivityDataDetected;
  final String status;

  factory CalibrationStatusDto.fromJson(Map<String, dynamic> json) {
    return CalibrationStatusDto(
      initialCalibrationDaysRequired:
          parseNullableInt(json['initial_calibration_days_required']) ?? 30,
      observedDays: parseRequiredInt(
        json['observed_days'],
        fieldName: 'observed_days',
        fallback: 0,
      ),
      loggedNutritionDays: parseRequiredInt(
        json['logged_nutrition_days'],
        fieldName: 'logged_nutrition_days',
        fallback: 0,
      ),
      weightMeasurementCount: parseRequiredInt(
        json['weight_measurement_count'],
        fieldName: 'weight_measurement_count',
        fallback: 0,
      ),
      isCalibrationComplete:
          (json['is_calibration_complete'] as bool?) ?? false,
      dataCompletenessRatio: parseRequiredDouble(
        json['data_completeness_ratio'],
        fieldName: 'data_completeness_ratio',
        fallback: 0.0,
      ),
      missingActivityDataDetected:
          (json['missing_activity_data_detected'] as bool?) ?? false,
      status: (json['status'] as String?) ?? 'calibrating',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'initial_calibration_days_required':
          initialCalibrationDaysRequired,
      'observed_days': observedDays,
      'logged_nutrition_days': loggedNutritionDays,
      'weight_measurement_count': weightMeasurementCount,
      'is_calibration_complete': isCalibrationComplete,
      'data_completeness_ratio': dataCompletenessRatio,
      'missing_activity_data_detected': missingActivityDataDetected,
      'status': status,
    };
  }

  CalibrationStatus toDomain() {
    return CalibrationStatus(
      initialCalibrationDaysRequired: initialCalibrationDaysRequired,
      observedDays: observedDays,
      loggedNutritionDays: loggedNutritionDays,
      weightMeasurementCount: weightMeasurementCount,
      isCalibrationComplete: isCalibrationComplete,
      dataCompletenessRatio: dataCompletenessRatio,
      missingActivityDataDetected: missingActivityDataDetected,
    );
  }
}

/// DTO corresponding to backend `EnergyEstimateResponse` schema.
@immutable
class EnergyEstimateDto {
  const EnergyEstimateDto({
    this.id,
    required this.userId,
    required this.estimateDate,
    this.bmrKcal,
    this.activityTdeeKcal,
    this.workoutExpenditureKcal,
    this.adaptiveTdeeKcal,
    this.effectiveTdeeKcal,
    required this.confidenceLevel,
    required this.calculationMethodVersion,
    this.calculationStatus,
    this.isBmrApproximate = false,
    this.bmrNotes,
    this.modelUncertaintyNotes,
    this.evidence,
    required this.calibrationStatus,
    this.createdAt,
  });

  final String? id;
  final String userId;
  final String estimateDate;
  final int? bmrKcal;
  final int? activityTdeeKcal;
  final int? workoutExpenditureKcal;
  final int? adaptiveTdeeKcal;
  final int? effectiveTdeeKcal;
  final String confidenceLevel;
  final String calculationMethodVersion;
  final String? calculationStatus;
  final bool isBmrApproximate;
  final String? bmrNotes;
  final String? modelUncertaintyNotes;
  final EnergyEvidenceDto? evidence;
  final CalibrationStatusDto calibrationStatus;
  final DateTime? createdAt;

  factory EnergyEstimateDto.fromJson(Map<String, dynamic> json) {
    return EnergyEstimateDto(
      id: json['id'] as String?,
      userId: (json['user_id'] as String?) ?? '',
      estimateDate: (json['estimate_date'] as String?) ?? '',
      bmrKcal: parseNullableInt(json['bmr_kcal']),
      activityTdeeKcal: parseNullableInt(json['activity_tdee_kcal']),
      workoutExpenditureKcal:
          parseNullableInt(json['workout_expenditure_kcal']),
      adaptiveTdeeKcal: parseNullableInt(json['adaptive_tdee_kcal']),
      effectiveTdeeKcal: parseNullableInt(json['effective_tdee_kcal']),
      confidenceLevel: (json['confidence_level'] as String?) ?? 'low',
      calculationMethodVersion:
          ((json['calculation_method_version'] ?? json['calculation_version']) as String?) ?? 'v1.0',
      calculationStatus: json['calculation_status'] as String?,
      isBmrApproximate: (json['is_bmr_approximate'] as bool?) ?? false,
      bmrNotes: json['bmr_notes'] as String?,
      modelUncertaintyNotes: json['model_uncertainty_notes'] as String?,
      evidence: json['evidence'] != null
          ? EnergyEvidenceDto.fromJson(
              json['evidence'] as Map<String, dynamic>)
          : null,
      calibrationStatus: json['calibration_status'] != null
          ? CalibrationStatusDto.fromJson(
              json['calibration_status'] as Map<String, dynamic>)
          : const CalibrationStatusDto(
              observedDays: 0,
              loggedNutritionDays: 0,
              weightMeasurementCount: 0,
              isCalibrationComplete: false,
              dataCompletenessRatio: 0.0,
              missingActivityDataDetected: false,
            ),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      'user_id': userId,
      'estimate_date': estimateDate,
      if (bmrKcal != null) 'bmr_kcal': bmrKcal,
      if (activityTdeeKcal != null) 'activity_tdee_kcal': activityTdeeKcal,
      if (workoutExpenditureKcal != null)
        'workout_expenditure_kcal': workoutExpenditureKcal,
      if (adaptiveTdeeKcal != null) 'adaptive_tdee_kcal': adaptiveTdeeKcal,
      if (effectiveTdeeKcal != null)
        'effective_tdee_kcal': effectiveTdeeKcal,
      'confidence_level': confidenceLevel,
      'calculation_method_version': calculationMethodVersion,
      if (calculationStatus != null) 'calculation_status': calculationStatus,
      'is_bmr_approximate': isBmrApproximate,
      if (bmrNotes != null) 'bmr_notes': bmrNotes,
      if (modelUncertaintyNotes != null)
        'model_uncertainty_notes': modelUncertaintyNotes,
      if (evidence != null) 'evidence': evidence!.toJson(),
      'calibration_status': calibrationStatus.toJson(),
      if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
    };
  }

  /// Converts DTO to domain [EnergyEstimate] model.
  EnergyEstimate toDomain() {
    RecommendationConfidence conf = RecommendationConfidence.low;
    switch (confidenceLevel.toLowerCase()) {
      case 'high':
        conf = RecommendationConfidence.high;
        break;
      case 'moderate':
      case 'medium':
        conf = RecommendationConfidence.moderate;
        break;
      case 'insufficient':
      case 'insufficient_data':
        conf = RecommendationConfidence.insufficient;
        break;
      default:
        conf = RecommendationConfidence.low;
    }

    final expenditure = (effectiveTdeeKcal ??
            activityTdeeKcal ??
            bmrKcal ??
            0)
        .toDouble();

    final ev = evidence?.toDomain() ??
        EnergyEvidence(
          periodStartDateKey: estimateDate,
          periodEndDateKey: estimateDate,
          observedDays: calibrationStatus.observedDays,
          loggedNutritionDays: calibrationStatus.loggedNutritionDays,
          weightMeasurementsCount:
              calibrationStatus.weightMeasurementCount,
          averageConfirmedIntakeKcal: 0.0,
          smoothedWeightChangeKg: 0.0,
          dataCompletenessRatio: calibrationStatus.dataCompletenessRatio,
          missingActivityDataDetected:
              calibrationStatus.missingActivityDataDetected,
        );

    return EnergyEstimate(
      estimatedExpenditureKcal: expenditure,
      calculationMethodVersion: calculationMethodVersion,
      confidence: conf,
      evidence: ev,
      calculationStatus: calculationStatus,
      bmrKcal: bmrKcal,
      bmrNotes: bmrNotes,
      modelUncertaintyNotes: modelUncertaintyNotes,
    );
  }
}

/// DTO corresponding to backend `CalorieTargetRecommendationResponse` schema.
@immutable
class CalorieTargetRecommendationDto {
  const CalorieTargetRecommendationDto({
    required this.id,
    required this.userId,
    this.energyEstimateId,
    required this.recommendationSignature,
    required this.generatedForDate,
    required this.currentCalorieTargetKcal,
    required this.recommendedCalorieTargetKcal,
    required this.deltaKcal,
    this.recommendedProteinGrams,
    this.recommendedCarbsGrams,
    this.recommendedFatGrams,
    required this.confidenceLevel,
    required this.rationaleCode,
    required this.status,
    required this.explanationEn,
    required this.explanationTr,
    this.respondedAt,
    this.createdAt,
  });

  final String id;
  final String userId;
  final String? energyEstimateId;
  final String recommendationSignature;
  final String generatedForDate;
  final int currentCalorieTargetKcal;
  final int recommendedCalorieTargetKcal;
  final int deltaKcal;
  final int? recommendedProteinGrams;
  final int? recommendedCarbsGrams;
  final int? recommendedFatGrams;
  final String confidenceLevel;
  final String rationaleCode;
  final String status;
  final String explanationEn;
  final String explanationTr;
  final DateTime? respondedAt;
  final DateTime? createdAt;

  factory CalorieTargetRecommendationDto.fromJson(Map<String, dynamic> json) {
    return CalorieTargetRecommendationDto(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      energyEstimateId: json['energy_estimate_id'] as String?,
      recommendationSignature:
          json['recommendation_signature'] as String,
      generatedForDate: json['generated_for_date'] as String,
      currentCalorieTargetKcal: parseRequiredInt(
        json['current_calorie_target_kcal'],
        fieldName: 'current_calorie_target_kcal',
      ),
      recommendedCalorieTargetKcal: parseRequiredInt(
        json['recommended_calorie_target_kcal'],
        fieldName: 'recommended_calorie_target_kcal',
      ),
      deltaKcal: parseRequiredInt(json['delta_kcal'], fieldName: 'delta_kcal'),
      recommendedProteinGrams:
          parseNullableInt(json['recommended_protein_grams']),
      recommendedCarbsGrams: parseNullableInt(json['recommended_carbs_grams']),
      recommendedFatGrams: parseNullableInt(json['recommended_fat_grams']),
      confidenceLevel: (json['confidence_level'] as String?) ?? 'low',
      rationaleCode: (json['rationale_code'] as String?) ?? 'calibration',
      status: (json['status'] as String?) ?? 'pending_user_approval',
      explanationEn: (json['explanation_en'] as String?) ?? '',
      explanationTr: (json['explanation_tr'] as String?) ?? '',
      respondedAt: json['responded_at'] != null
          ? DateTime.tryParse(json['responded_at'] as String)
          : null,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      if (energyEstimateId != null) 'energy_estimate_id': energyEstimateId,
      'recommendation_signature': recommendationSignature,
      'generated_for_date': generatedForDate,
      'current_calorie_target_kcal': currentCalorieTargetKcal,
      'recommended_calorie_target_kcal': recommendedCalorieTargetKcal,
      'delta_kcal': deltaKcal,
      if (recommendedProteinGrams != null)
        'recommended_protein_grams': recommendedProteinGrams,
      if (recommendedCarbsGrams != null)
        'recommended_carbs_grams': recommendedCarbsGrams,
      if (recommendedFatGrams != null)
        'recommended_fat_grams': recommendedFatGrams,
      'confidence_level': confidenceLevel,
      'rationale_code': rationaleCode,
      'status': status,
      'explanation_en': explanationEn,
      'explanation_tr': explanationTr,
      if (respondedAt != null) 'responded_at': respondedAt!.toIso8601String(),
      if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
    };
  }

  /// Converts DTO to domain [CalorieTargetRecommendation] model.
  CalorieTargetRecommendation toDomain({EnergyEstimate? estimate}) {
    RecommendationConfidence conf = RecommendationConfidence.low;
    switch (confidenceLevel.toLowerCase()) {
      case 'high':
        conf = RecommendationConfidence.high;
        break;
      case 'moderate':
        conf = RecommendationConfidence.moderate;
        break;
      case 'insufficient':
        conf = RecommendationConfidence.insufficient;
        break;
      default:
        conf = RecommendationConfidence.low;
    }

    RecommendationStatus recStatus = RecommendationStatus.pendingUserApproval;
    switch (status.toLowerCase()) {
      case 'approved_by_user':
      case 'approvedbyuser':
      case 'accepted':
        recStatus = RecommendationStatus.approvedByUser;
        break;
      case 'rejected_by_user':
      case 'rejectedbyuser':
      case 'dismissed':
        recStatus = RecommendationStatus.rejectedByUser;
        break;
      case 'insufficient_data':
      case 'insufficientdata':
        recStatus = RecommendationStatus.insufficientData;
        break;
      default:
        recStatus = RecommendationStatus.pendingUserApproval;
    }

    final fallbackEstimate = estimate ??
        EnergyEstimate(
          estimatedExpenditureKcal: recommendedCalorieTargetKcal.toDouble(),
          calculationMethodVersion: 'v1.0',
          confidence: conf,
          evidence: EnergyEvidence(
            periodStartDateKey: generatedForDate,
            periodEndDateKey: generatedForDate,
            observedDays: 30,
            loggedNutritionDays: 25,
            weightMeasurementsCount: 15,
            averageConfirmedIntakeKcal: currentCalorieTargetKcal.toDouble(),
            smoothedWeightChangeKg: 0.0,
            dataCompletenessRatio: 0.85,
            missingActivityDataDetected: false,
          ),
        );

    return CalorieTargetRecommendation(
      id: id,
      previousTargetKcal: currentCalorieTargetKcal.toDouble(),
      proposedTargetKcal: recommendedCalorieTargetKcal.toDouble(),
      energyEstimate: fallbackEstimate,
      evidencePeriodLabel: '30-day adaptive calibration',
      dataCompletenessRatio: 0.85,
      confidence: conf,
      calculationMethodVersion: 'v1.0',
      explanationEn: explanationEn,
      explanationTr: explanationTr,
      status: recStatus,
      evidenceSignature: recommendationSignature,
      decidedAt: respondedAt,
    );
  }

  /// Creates a DTO from a domain [CalorieTargetRecommendation] model.
  factory CalorieTargetRecommendationDto.fromDomain(
    CalorieTargetRecommendation domain, {
    String userId = '',
    String? energyEstimateId,
  }) {
    String statusStr = 'pending_user_approval';
    switch (domain.status) {
      case RecommendationStatus.approvedByUser:
        statusStr = 'approved_by_user';
        break;
      case RecommendationStatus.rejectedByUser:
        statusStr = 'rejected_by_user';
        break;
      case RecommendationStatus.insufficientData:
        statusStr = 'insufficient_data';
        break;
      case RecommendationStatus.pendingUserApproval:
        statusStr = 'pending_user_approval';
        break;
    }

    return CalorieTargetRecommendationDto(
      id: domain.id,
      userId: userId,
      energyEstimateId: energyEstimateId,
      recommendationSignature: domain.evidenceSignature,
      generatedForDate: '2026-04-06',
      currentCalorieTargetKcal: (domain.previousTargetKcal ?? domain.proposedTargetKcal).round(),
      recommendedCalorieTargetKcal: domain.proposedTargetKcal.round(),
      deltaKcal: (domain.proposedTargetKcal - (domain.previousTargetKcal ?? domain.proposedTargetKcal)).round(),
      confidenceLevel: domain.confidence.name,
      rationaleCode: 'adaptive_energy',
      status: statusStr,
      explanationEn: domain.explanationEn,
      explanationTr: domain.explanationTr,
      respondedAt: domain.decidedAt,
    );
  }
}
