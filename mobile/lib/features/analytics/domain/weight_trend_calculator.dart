import '../../onboarding/domain/onboarding_models.dart';
import 'analytics_models.dart';

/// Pure deterministic weight validation and trend analysis calculator.
///
/// Rules:
/// - Validates body weight in metric kilograms (`30.0 <= weightKg <= 300.0`).
/// - Validates `YYYY-MM-DD` date strings and rejects future dates beyond the reference date.
/// - Requires at least 3 measurements (`minMeasurementsForTrend = 3`) before computing
///   a weekly average or smoothed trend line (never infers a trend from 1 or 2 check-ins).
/// - Treats small fluctuations within `±0.25 kg` as normal hydration/digestive variance
///   rather than meaningful body composition changes.
abstract final class WeightTrendCalculator {
  static const double minWeightKg = 30.0;
  static const double maxWeightKg = 300.0;
  static const int minMeasurementsForTrend = 3;
  static const double normalHydrationVarianceKg = 0.25;

  static final RegExp _isoDatePattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  static double roundMetric(double value) {
    return (value * 10.0).roundToDouble() / 10.0;
  }

  static bool isValidWeightKg(double? weightKg) {
    if (weightKg == null || weightKg.isNaN || weightKg.isInfinite) {
      return false;
    }
    return weightKg >= minWeightKg && weightKg <= maxWeightKg;
  }

  static bool isValidDateKey(
    String? dateKey, {
    String maxReferenceDateKey = '2026-04-06',
  }) {
    if (dateKey == null || !_isoDatePattern.hasMatch(dateKey.trim())) {
      return false;
    }
    final parsed = DateTime.tryParse(dateKey.trim());
    if (parsed == null) {
      return false;
    }
    final formatted =
        '${parsed.year.toString().padLeft(4, '0')}-'
        '${parsed.month.toString().padLeft(2, '0')}-'
        '${parsed.day.toString().padLeft(2, '0')}';
    if (formatted != dateKey.trim()) {
      return false;
    }
    return dateKey.trim().compareTo(maxReferenceDateKey) <= 0;
  }

  /// Calculates a deterministic [WeightTrendSummary] for a [WeightHistory]
  /// filtered to an optional inclusive date key window (`startDateKey`..`endDateKey`).
  static WeightTrendSummary calculateTrendSummary(
    WeightHistory history, {
    String? startDateKey,
    String? endDateKey,
  }) {
    final sorted = List<WeightMeasurement>.from(history.measurements)
      ..sort((a, b) => a.dateKey.compareTo(b.dateKey));

    final filtered = sorted.where((m) {
      final afterStart =
          startDateKey == null || m.dateKey.compareTo(startDateKey) >= 0;
      final beforeEnd =
          endDateKey == null || m.dateKey.compareTo(endDateKey) <= 0;
      return afterStart && beforeEnd;
    }).toList(growable: false);

    if (filtered.isEmpty) {
      return const WeightTrendSummary(
        measurementCount: 0,
        hasSufficientDataForTrend: false,
        goalComparison: WeightGoalComparison.insufficientData,
        points: [],
      );
    }

    final latest = filtered.last;
    final previous =
        filtered.length >= 2 ? filtered[filtered.length - 2] : null;
    final changeFromPrevious = previous != null
        ? roundMetric(latest.weightKg - previous.weightKg)
        : null;
    final periodChange = filtered.length >= 2
        ? roundMetric(latest.weightKg - filtered.first.weightKg)
        : null;

    final hasSufficient = filtered.length >= minMeasurementsForTrend;

    double? weeklyAvg;
    if (hasSufficient) {
      final recentWindow = filtered.length <= 7
          ? filtered
          : filtered.sublist(filtered.length - 7);
      var sum = 0.0;
      for (final item in recentWindow) {
        sum += item.weightKg;
      }
      weeklyAvg = roundMetric(sum / recentWindow.length);
    }

    // Build points: raw weight always present; smoothed moving average (up to 3-point
    // centered/trailing rolling mean) only populated when `hasSufficient == true`.
    final points = <WeightTrendPoint>[];
    for (var i = 0; i < filtered.length; i++) {
      double? smoothed;
      if (hasSufficient) {
        final startIdx = (i - 2) < 0 ? 0 : (i - 2);
        final window = filtered.sublist(startIdx, i + 1);
        var windowSum = 0.0;
        for (final w in window) {
          windowSum += w.weightKg;
        }
        smoothed = roundMetric(windowSum / window.length);
      }
      points.add(
        WeightTrendPoint(
          dateKey: filtered[i].dateKey,
          rawWeightKg: filtered[i].weightKg,
          smoothedWeightKg: smoothed,
        ),
      );
    }

    final goalComparison = _evaluateGoalAlignment(
      hasSufficientData: hasSufficient,
      points: points,
      primaryGoal: history.optionalPrimaryGoal,
      targetWeightKg: history.optionalTargetWeightKg,
    );

    return WeightTrendSummary(
      measurementCount: filtered.length,
      latestWeightKg: latest.weightKg,
      previousWeightKg: previous?.weightKg,
      changeFromPreviousKg: changeFromPrevious,
      periodChangeKg: periodChange,
      weeklyAverageWeightKg: weeklyAvg,
      hasSufficientDataForTrend: hasSufficient,
      goalComparison: goalComparison,
      points: points,
    );
  }

  static WeightGoalComparison _evaluateGoalAlignment({
    required bool hasSufficientData,
    required List<WeightTrendPoint> points,
    required FitnessGoalType? primaryGoal,
    required double? targetWeightKg,
  }) {
    if (!hasSufficientData || points.length < minMeasurementsForTrend) {
      return WeightGoalComparison.insufficientData;
    }

    final firstSmoothed = points.first.smoothedWeightKg ?? points.first.rawWeightKg;
    final lastSmoothed = points.last.smoothedWeightKg ?? points.last.rawWeightKg;
    final smoothedDelta = roundMetric(lastSmoothed - firstSmoothed);

    // Avoid presenting normal short-term water fluctuations (±0.25 kg) as body composition change
    if (smoothedDelta.abs() <= normalHydrationVarianceKg) {
      if (primaryGoal == FitnessGoalType.maintainWeight ||
          primaryGoal == FitnessGoalType.improveGeneralFitness) {
        return WeightGoalComparison.alignedWithGoal;
      }
      return WeightGoalComparison.stableVariance;
    }

    if (primaryGoal == null) {
      if (targetWeightKg != null) {
        final movingTowardTarget = (targetWeightKg < firstSmoothed &&
                smoothedDelta < 0) ||
            (targetWeightKg > firstSmoothed && smoothedDelta > 0);
        return movingTowardTarget
            ? WeightGoalComparison.alignedWithGoal
            : WeightGoalComparison.divergingFromGoal;
      }
      return WeightGoalComparison.stableVariance;
    }

    switch (primaryGoal) {
      case FitnessGoalType.loseWeight:
        return smoothedDelta < -normalHydrationVarianceKg
            ? WeightGoalComparison.alignedWithGoal
            : WeightGoalComparison.divergingFromGoal;
      case FitnessGoalType.gainWeight:
      case FitnessGoalType.buildMuscle:
        return smoothedDelta > normalHydrationVarianceKg
            ? WeightGoalComparison.alignedWithGoal
            : WeightGoalComparison.divergingFromGoal;
      case FitnessGoalType.maintainWeight:
      case FitnessGoalType.improveGeneralFitness:
        return smoothedDelta.abs() <= 0.5
            ? WeightGoalComparison.alignedWithGoal
            : WeightGoalComparison.divergingFromGoal;
    }
  }
}
