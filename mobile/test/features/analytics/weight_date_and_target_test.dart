import 'package:calori_mobile/features/analytics/presentation/weight_entry_sheet.dart';
import 'package:calori_mobile/features/nutrition/domain/nutrition_calculator.dart';
import 'package:calori_mobile/features/onboarding/domain/onboarding_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DdMmYyyyDateInputFormatter & Date Parsing', () {
    const formatter = DdMmYyyyDateInputFormatter();

    TextEditingValue apply(String oldText, String newText) {
      return formatter.formatEditUpdate(
        TextEditingValue(text: oldText),
        TextEditingValue(text: newText),
      );
    }

    test('automatically inserts slash after day (2 digits) and month (4 digits)', () {
      expect(apply('1', '15').text, '15/');
      expect(apply('15/1', '15/12').text, '15/12/');
      expect(apply('15/12/202', '15/12/2026').text, '15/12/2026');
    });

    test('caps digits at 8 (DD/MM/YYYY) and ignores extra characters', () {
      final result = apply('15/12/2026', '15/12/2026999');
      expect(result.text, '15/12/2026');
      expect(result.text.replaceAll('/', '').length, 8);
    });

    test('allows smooth backspacing across slashes', () {
      expect(apply('15/', '15').text, '15');
      expect(apply('15/12/', '15/12').text, '15/12');
    });

    test('parseDisplayDateToIso parses valid DD/MM/YYYY and rejects invalid calendar dates', () {
      expect(parseDisplayDateToIso('15/12/2026'), '2026-12-15');
      expect(parseDisplayDateToIso('2026-12-15'), '2026-12-15');
      expect(parseDisplayDateToIso('31/02/2026'), isNull);
      expect(parseDisplayDateToIso('15/13/2026'), isNull);
      expect(parseDisplayDateToIso('15/12/20'), isNull);
    });
  });

  group('DailyNutritionTargetCalculator', () {
    test('calculates daily calorie and macro targets for muscle-preserving weight loss', () {
      const record = OnboardingRecord(
        userProfile: UserProfile(
          displayName: 'Test User',
          birthYear: 1998,
          heightCm: 180,
          energyEstimationMethod: EnergyEstimationMethod.weightBased,
          biologicalSex: BiologicalSex.male,
        ),
        bodyMeasurements: BodyMeasurements(currentWeightKg: 85.0),
        fitnessGoalPreferences: FitnessGoalPreferences(
          primaryGoal: FitnessGoalType.loseWeight,
          preferredPace: GoalPace.steady,
          weightLossStrategy: WeightLossStrategy.musclePreservation,
          targetWeightKg: 78.0,
        ),
        activityLevel: ActivityLevel.moderatelyActive,
        confirmedPersonalizationNotice: true,
        isCompleted: true,
      );

      final targets = DailyNutritionTargetCalculator.calculateFromProfile(
        record: record,
      );

      expect(targets, isNotNull);
      expect(targets!.caloriesKcal, greaterThan(1800));
      expect(targets.proteinGrams, greaterThanOrEqualTo(150));
      expect(targets.fatGrams, greaterThan(40));
      expect(targets.carbsGrams, greaterThan(100));
    });
  });
}
