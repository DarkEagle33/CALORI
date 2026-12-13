import '../../../core/network/dto/analytics_dto.dart';
import '../../onboarding/domain/onboarding_models.dart';
import 'analytics_models.dart';
import 'weight_trend_calculator.dart';

/// Deterministic, evidence-based energy estimation and recommendation service.
///
/// NOTE ON CALCULATION AUTHORITY:
/// In production, the backend is the authoritative calculation engine.
/// Flutter consumes backend estimates via [fromBackendEstimate] rather than
/// reproducing adaptive math client-side.
///
/// [evaluateAdaptiveEnergy] is preserved as an offline development/mock fallback.
abstract final class EnergyEstimationService {
  static const int initialCalibrationDaysRequired = 30;
  static const int minObservedDaysForEstimate = 7;
  static const int minLoggedNutritionDaysForEstimate = 5;
  static const int minWeightCheckInsForEstimate = 3;
  static const String calculationMethodVersion = 'adaptive_energy_balance_v1.0';

  /// Transforms an authoritative backend [EnergyEstimateDto] into client UI domain models.
  ///
  /// Guarantees that the Flutter client does not fabricate calorie expenditure or recommendations
  /// when the backend returns null TDEE or partial estimates.
  static ({
    CalibrationStatus calibrationStatus,
    EnergyEstimate? energyEstimate,
    CalorieTargetRecommendation? recommendation,
  }) fromBackendEstimate({
    required EnergyEstimateDto backendEstimate,
    required double? currentCalorieTargetKcal,
    required FitnessGoalType? primaryGoal,
    CalorieTargetRecommendation? existingRecommendation,
  }) {
    final calibration = CalibrationStatus(
      initialCalibrationDaysRequired:
          backendEstimate.calibrationStatus.initialCalibrationDaysRequired,
      observedDays: backendEstimate.calibrationStatus.observedDays,
      loggedNutritionDays: backendEstimate.calibrationStatus.loggedNutritionDays,
      weightMeasurementCount:
          backendEstimate.calibrationStatus.weightMeasurementCount,
      isCalibrationComplete:
          backendEstimate.calibrationStatus.isCalibrationComplete,
      dataCompletenessRatio:
          backendEstimate.calibrationStatus.dataCompletenessRatio,
      missingActivityDataDetected:
          backendEstimate.calibrationStatus.missingActivityDataDetected,
    );

    // If backend did not evaluate expenditure (e.g. insufficient activity model or partial REE),
    // do not fabricate a calorie estimate on the client.
    final expenditureKcal = backendEstimate.effectiveTdeeKcal ?? backendEstimate.activityTdeeKcal;
    if (expenditureKcal == null) {
      return (
        calibrationStatus: calibration,
        energyEstimate: null,
        recommendation: null,
      );
    }

    final estimate = backendEstimate.toDomain();

    return (
      calibrationStatus: calibration,
      energyEstimate: estimate,
      recommendation: existingRecommendation,
    );
  }

  /// Evaluates calibration status and, when sufficient evidence is present,
  /// produces an [EnergyEstimate] and optional [CalorieTargetRecommendation].
  ///
  /// Offline development and mock fallback only.
  static ({
    CalibrationStatus calibrationStatus,
    EnergyEstimate? energyEstimate,
    CalorieTargetRecommendation? recommendation,
  }) evaluateAdaptiveEnergy({
    required String periodStartDateKey,
    required String periodEndDateKey,
    required int observedDays,
    required int loggedNutritionDays,
    required double? averageConfirmedIntakeKcal,
    required WeightTrendSummary weightTrend,
    required int completedWorkoutDaysCount,
    required double? currentCalorieTargetKcal,
    required FitnessGoalType? primaryGoal,
    required Set<String> rejectedEvidenceSignatures,
    CalorieTargetRecommendation? existingApprovedOrRejectedDecision,
  }) {
    final safeObservedDays = observedDays <= 0 ? 1 : observedDays;
    final completeness = WeightTrendCalculator.roundMetric(
      (loggedNutritionDays / safeObservedDays).clamp(0.0, 1.0) * 100.0,
    ) /
        100.0;

    // Missing activity days are detected (and never assumed to be zero total expenditure).
    final missingActivityDetected = completedWorkoutDaysCount < safeObservedDays;

    final calibration = CalibrationStatus(
      initialCalibrationDaysRequired: initialCalibrationDaysRequired,
      observedDays: observedDays,
      loggedNutritionDays: loggedNutritionDays,
      weightMeasurementCount: weightTrend.measurementCount,
      isCalibrationComplete:
          observedDays >= initialCalibrationDaysRequired && completeness >= 0.7,
      dataCompletenessRatio: completeness,
      missingActivityDataDetected: missingActivityDetected,
    );

    final hasMinimumEvidence = observedDays >= minObservedDaysForEstimate &&
        loggedNutritionDays >= minLoggedNutritionDaysForEstimate &&
        weightTrend.measurementCount >= minWeightCheckInsForEstimate &&
        weightTrend.hasSufficientDataForTrend &&
        averageConfirmedIntakeKcal != null &&
        averageConfirmedIntakeKcal > 0;

    if (!hasMinimumEvidence) {
      return (
        calibrationStatus: calibration,
        energyEstimate: null,
        recommendation: null,
      );
    }

    // Use smoothed weight change (never raw single-day fluctuations) and damp by 0.5
    // to account for hydration, glycogen, and measurement noise over short windows.
    final firstSmoothed = weightTrend.points.first.smoothedWeightKg ??
        weightTrend.points.first.rawWeightKg;
    final lastSmoothed = weightTrend.points.last.smoothedWeightKg ??
        weightTrend.points.last.rawWeightKg;
    final smoothedDeltaKg = WeightTrendCalculator.roundMetric(
      lastSmoothed - firstSmoothed,
    );

    // Damped daily energy balance delta (kcal/day) without double-counting exercise calories.
    final rawDailyDeltaKcal = (smoothedDeltaKg * 7700.0) / safeObservedDays;
    final dampedDailyDeltaKcal = (rawDailyDeltaKcal * 0.5).clamp(-400.0, 400.0);

    final estimatedExpenditure = WeightTrendCalculator.roundMetric(
      averageConfirmedIntakeKcal - dampedDailyDeltaKcal,
    );

    final confidence = _determineConfidence(
      observedDays: observedDays,
      completeness: completeness,
      weightCount: weightTrend.measurementCount,
    );

    final evidence = EnergyEvidence(
      periodStartDateKey: periodStartDateKey,
      periodEndDateKey: periodEndDateKey,
      observedDays: observedDays,
      loggedNutritionDays: loggedNutritionDays,
      weightMeasurementsCount: weightTrend.measurementCount,
      averageConfirmedIntakeKcal: averageConfirmedIntakeKcal,
      smoothedWeightChangeKg: smoothedDeltaKg,
      dataCompletenessRatio: completeness,
      missingActivityDataDetected: missingActivityDetected,
    );

    final estimate = EnergyEstimate(
      estimatedExpenditureKcal: estimatedExpenditure,
      calculationMethodVersion: calculationMethodVersion,
      confidence: confidence,
      evidence: evidence,
    );

    final goalAdjustmentKcal = switch (primaryGoal) {
      FitnessGoalType.loseWeight => -300.0,
      FitnessGoalType.gainWeight || FitnessGoalType.buildMuscle => 200.0,
      FitnessGoalType.maintainWeight ||
      FitnessGoalType.improveGeneralFitness ||
      null =>
        0.0,
    };

    // Round proposed target to nearest 10 kcal for clean presentation
    final rawProposed = estimatedExpenditure + goalAdjustmentKcal;
    final proposedTargetKcal = ((rawProposed / 10.0).round() * 10.0).clamp(
      1200.0,
      4500.0,
    );

    final signature =
        '$periodStartDateKey:$periodEndDateKey:'
        '$loggedNutritionDays:${weightTrend.measurementCount}:'
        '${averageConfirmedIntakeKcal.toStringAsFixed(0)}:'
        '${smoothedDeltaKg.toStringAsFixed(1)}:'
        '${proposedTargetKcal.toStringAsFixed(0)}';

    // If user already approved or rejected this exact evidence signature, preserve that decision
    // and never re-propose a rejected recommendation as pending unless new evidence arrives.
    if (existingApprovedOrRejectedDecision != null &&
        existingApprovedOrRejectedDecision.evidenceSignature == signature &&
        (existingApprovedOrRejectedDecision.status ==
                RecommendationStatus.approvedByUser ||
            existingApprovedOrRejectedDecision.status ==
                RecommendationStatus.rejectedByUser)) {
      return (
        calibrationStatus: calibration,
        energyEstimate: estimate,
        recommendation: existingApprovedOrRejectedDecision,
      );
    }

    if (rejectedEvidenceSignatures.contains(signature)) {
      return (
        calibrationStatus: calibration,
        energyEstimate: estimate,
        recommendation: null,
      );
    }

    final recommendation = CalorieTargetRecommendation(
      id: 'rec_${periodEndDateKey.replaceAll('-', '_')}',
      previousTargetKcal: currentCalorieTargetKcal,
      proposedTargetKcal: proposedTargetKcal,
      energyEstimate: estimate,
      evidencePeriodLabel: '$periodStartDateKey → $periodEndDateKey',
      dataCompletenessRatio: completeness,
      confidence: confidence,
      calculationMethodVersion: calculationMethodVersion,
      explanationEn:
          'Based on $loggedNutritionDays logged nutrition days (avg ${averageConfirmedIntakeKcal.toStringAsFixed(0)} kcal) '
          'and ${weightTrend.measurementCount} weight check-ins (smoothed change ${smoothedDeltaKg >= 0 ? '+' : ''}${smoothedDeltaKg.toStringAsFixed(1)} kg), '
          'estimated expenditure is ~${estimatedExpenditure.toStringAsFixed(0)} kcal/day. '
          'Review and explicitly approve if you wish to apply ${proposedTargetKcal.toStringAsFixed(0)} kcal.',
      explanationTr:
          '$loggedNutritionDays kayıtlı beslenme günü (ort. ${averageConfirmedIntakeKcal.toStringAsFixed(0)} kcal) '
          've ${weightTrend.measurementCount} kilo ölçümü (yumuşatılmış değişim ${smoothedDeltaKg >= 0 ? '+' : ''}${smoothedDeltaKg.toStringAsFixed(1)} kg) '
          'baz alınarak tahmini harcama ~${estimatedExpenditure.toStringAsFixed(0)} kcal/gün olarak hesaplandı. '
          '${proposedTargetKcal.toStringAsFixed(0)} kcal hedefini uygulamak isterseniz açıkça onaylayın.',
      status: RecommendationStatus.pendingUserApproval,
      evidenceSignature: signature,
    );

    return (
      calibrationStatus: calibration,
      energyEstimate: estimate,
      recommendation: recommendation,
    );
  }

  static RecommendationConfidence _determineConfidence({
    required int observedDays,
    required double completeness,
    required int weightCount,
  }) {
    if (observedDays >= 30 && completeness >= 0.85 && weightCount >= 8) {
      return RecommendationConfidence.high;
    }
    if (observedDays >= 14 && completeness >= 0.7 && weightCount >= 5) {
      return RecommendationConfidence.moderate;
    }
    return RecommendationConfidence.low;
  }
}
