import 'package:calori_mobile/app/calori_app.dart';
import 'package:calori_mobile/core/theme/calori_theme_palette.dart';
import 'package:calori_mobile/core/theme/theme_persistence.dart';
import 'package:calori_mobile/features/analytics/application/analytics_controller.dart';
import 'package:calori_mobile/features/analytics/domain/analytics_models.dart';
import 'package:calori_mobile/features/analytics/domain/analytics_repository.dart';
import 'package:calori_mobile/features/analytics/domain/weight_trend_calculator.dart';
import 'package:calori_mobile/features/auth/application/auth_controller.dart';
import 'package:calori_mobile/features/auth/domain/auth_models.dart';
import 'package:calori_mobile/features/auth/domain/auth_repository.dart';
import 'package:calori_mobile/features/companion/application/companion_controller.dart';
import 'package:calori_mobile/features/companion/domain/companion_models.dart';
import 'package:calori_mobile/features/nutrition/domain/nutrition_repository.dart';
import 'package:calori_mobile/features/onboarding/application/onboarding_controller.dart';
import 'package:calori_mobile/features/onboarding/domain/onboarding_models.dart';
import 'package:calori_mobile/features/onboarding/domain/onboarding_repository.dart';
import 'package:calori_mobile/features/workout/domain/workout_models.dart';
import 'package:calori_mobile/features/workout/domain/workout_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

List<Override> _returningUserOverrides() {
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
  ];
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('WeightTrendCalculator, Aggregation & Energy Estimation Unit Tests', () {
    test(
      'Validates weight measurements and date keys, and prevents duplicate dates on add',
      () async {
        expect(WeightTrendCalculator.isValidWeightKg(null), isFalse);
        expect(WeightTrendCalculator.isValidWeightKg(25.0), isFalse);
        expect(WeightTrendCalculator.isValidWeightKg(350.0), isFalse);
        expect(WeightTrendCalculator.isValidWeightKg(74.2), isTrue);

        expect(WeightTrendCalculator.isValidDateKey('invalid-date'), isFalse);
        expect(WeightTrendCalculator.isValidDateKey('2026-04-10'), isFalse);
        expect(WeightTrendCalculator.isValidDateKey('2026-04-05'), isTrue);

        final nutritionRepo = LocalDevelopmentNutritionRepository();
        final analyticsRepo = LocalDevelopmentAnalyticsRepository(
          nutritionRepository: nutritionRepo,
          seedInitialData: false,
        );

        final first = await analyticsRepo.addWeightMeasurement(
          dateKey: '2026-04-05',
          weightKg: 74.3,
          notes: 'Morning check-in',
        );
        expect(first, isNotNull);

        // Duplicate date must be rejected
        final duplicate = await analyticsRepo.addWeightMeasurement(
          dateKey: '2026-04-05',
          weightKg: 74.1,
        );
        expect(duplicate, isNull);

        // Updating existing measurement on same date succeeds
        final updated = await analyticsRepo.updateWeightMeasurement(
          id: first!.id,
          dateKey: '2026-04-05',
          weightKg: 74.0,
        );
        expect(updated?.weightKg, 74.0);

        // Delete measurement
        await analyticsRepo.deleteWeightMeasurement(first.id);
        expect(await analyticsRepo.getWeightMeasurements(), isEmpty);
      },
    );

    test(
      'Distinguishes insufficient weight data (<3 check-ins) from reliable smoothed trends',
      () {
        final twoCheckIns = WeightHistory(
          optionalPrimaryGoal: FitnessGoalType.loseWeight,
          optionalTargetWeightKg: 70.0,
          measurements: [
            WeightMeasurement(
              id: 'w1',
              dateKey: '2026-04-01',
              measuredAt: DateTime.utc(2026, 4, 1),
              weightKg: 75.0,
            ),
            WeightMeasurement(
              id: 'w2',
              dateKey: '2026-04-05',
              measuredAt: DateTime.utc(2026, 4, 5),
              weightKg: 74.6,
            ),
          ],
        );

        final insufficientSummary =
            WeightTrendCalculator.calculateTrendSummary(twoCheckIns);
        expect(insufficientSummary.hasSufficientDataForTrend, isFalse);
        expect(insufficientSummary.weeklyAverageWeightKg, isNull);
        expect(
          insufficientSummary.points.every((p) => p.smoothedWeightKg == null),
          isTrue,
        );
        expect(
          insufficientSummary.goalComparison,
          WeightGoalComparison.insufficientData,
        );

        // Add third check-in -> now sufficient for smoothed trend and weekly average
        final threeCheckIns = WeightHistory(
          optionalPrimaryGoal: FitnessGoalType.loseWeight,
          optionalTargetWeightKg: 70.0,
          measurements: [
            ...twoCheckIns.measurements,
            WeightMeasurement(
              id: 'w3',
              dateKey: '2026-04-06',
              measuredAt: DateTime.utc(2026, 4, 6),
              weightKg: 74.4,
            ),
          ],
        );

        final sufficientSummary =
            WeightTrendCalculator.calculateTrendSummary(threeCheckIns);
        expect(sufficientSummary.hasSufficientDataForTrend, isTrue);
        expect(sufficientSummary.weeklyAverageWeightKg, 74.7);
        expect(
          sufficientSummary.points.every((p) => p.smoothedWeightKg != null),
          isTrue,
        );
        expect(
          sufficientSummary.goalComparison,
          WeightGoalComparison.alignedWithGoal,
        );
      },
    );

    test(
      'Aggregates only confirmed nutrition entries and completed valid workout sets without counting missing days as zero',
      () async {
        final nutritionRepo = LocalDevelopmentNutritionRepository();
        final workoutRepo = LocalDevelopmentWorkoutRepository();

        // Start a workout with an incomplete set—must NOT be counted in analytics
        final active = WorkoutSession(
          id: 'active_uncompleted',
          dateKey: '2026-04-06',
          titleEn: 'In Progress',
          titleTr: 'Devam Ediyor',
          startTime: DateTime.utc(2026, 4, 6, 19, 0),
          durationMinutes: 40,
          isCompleted: false,
          exercises: [
            WorkoutExercise(
              id: 'we_uncompleted',
              exercise: (await workoutRepo.getAllExercises()).first,
              sets: const [
                WorkoutSet(
                  id: 's_incomplete',
                  setNumber: 1,
                  weightKg: 100.0,
                  reps: 10,
                  isCompleted: false,
                ),
              ],
            ),
          ],
        );
        workoutRepo.saveActiveSession(active);

        // Aggregate over 7 days where only 1 day (2026-04-06) has confirmed meals in fresh repo
        final dateKeys = AnalyticsAggregator.buildDateRangeKeys(
          endDate: DateTime.utc(2026, 4, 6),
          daysCount: 7,
        );
        final nutritionSummary = AnalyticsAggregator.aggregateNutrition(
          nutritionRepository: nutritionRepo,
          dateKeys: dateKeys,
          confirmedCalorieTargetKcal: null,
        );

        expect(nutritionSummary.totalDaysInRange, 7);
        expect(nutritionSummary.loggedDaysCount, 1);
        // Average daily calories is computed over the 1 logged day (~1412 kcal), NOT divided by 7!
        expect(nutritionSummary.averageDailyCaloriesKcal, greaterThan(1300.0));

        final workoutSummary = AnalyticsAggregator.aggregateWorkouts(
          workoutRepository: workoutRepo,
          dateKeys: dateKeys,
        );
        // Only the 2 seeded completed workouts count; the active incomplete session is excluded
        expect(workoutSummary.completedSessionsCount, 2);
      },
    );

    test(
      'Evaluates 30-day calibration status, requires explicit user approval for recommendations, and never re-suggests rejected recommendations without new evidence',
      () async {
        final nutritionRepo = LocalDevelopmentNutritionRepository();
        final workoutRepo = LocalDevelopmentWorkoutRepository();
        final onboardingRepo = LocalDevelopmentUserOnboardingRepository(
          initialRecord: const OnboardingRecord(
            userProfile: UserProfile(
              displayName: 'Alex Mercer',
              birthYear: 1996,
              heightCm: 178.0,
              energyEstimationMethod: EnergyEstimationMethod.weightBased,
              biologicalSex: BiologicalSex.male,
            ),
            bodyMeasurements: BodyMeasurements(currentWeightKg: 74.2),
            fitnessGoalPreferences: FitnessGoalPreferences(
              primaryGoal: FitnessGoalType.loseWeight,
              preferredPace: GoalPace.steady,
              targetWeightKg: 70.0,
            ),
            activityLevel: ActivityLevel.moderatelyActive,
            confirmedPersonalizationNotice: true,
            isCompleted: true,
          ),
        );
        final analyticsRepo = LocalDevelopmentAnalyticsRepository(
          nutritionRepository: nutritionRepo,
          seedInitialData: true,
        );
        final companion = KiboCompanionController();

        final controller = AnalyticsController(
          analyticsRepository: analyticsRepo,
          nutritionRepository: nutritionRepo,
          workoutRepository: workoutRepo,
          onboardingRepository: onboardingRepo,
          companionController: companion,
        );

        // Verify 30-day calibration window & missing activity detection
        expect(
          controller.state.calibrationStatus.initialCalibrationDaysRequired,
          30,
        );
        expect(
          controller.state.calibrationStatus.missingActivityDataDetected,
          isTrue,
        );

        // Recommendation is created in pendingUserApproval state; target has NOT changed automatically
        final initialRec = controller.state.activeRecommendation;
        expect(initialRec, isNotNull);
        expect(initialRec!.status, RecommendationStatus.pendingUserApproval);
        expect(await analyticsRepo.getConfirmedCalorieTargetKcal(), isNull);

        // Reject recommendation -> target remains null and status becomes rejectedByUser
        final rejected = await controller.rejectActiveRecommendation();
        expect(rejected, isTrue);
        expect(await analyticsRepo.getConfirmedCalorieTargetKcal(), isNull);
        expect(
          controller.state.activeRecommendation!.status,
          RecommendationStatus.rejectedByUser,
        );

        // Add new weight check-in on 2026-04-05 (new evidence changes signature!)
        final addedNewEvidence = await controller.addWeightMeasurement(
          dateKey: '2026-04-05',
          weightKg: 74.3,
        );
        expect(addedNewEvidence, isTrue);
        expect(
          companion.state.contextualReaction,
          KiboContextualReaction.analyticsWeightRecorded,
        );
        expect(
          controller.state.activeRecommendation!.status,
          RecommendationStatus.pendingUserApproval,
        );

        // Approve the new recommendation -> now target is explicitly applied!
        final approved = await controller.approveActiveRecommendation();
        expect(approved, isTrue);
        expect(
          await analyticsRepo.getConfirmedCalorieTargetKcal(),
          controller.state.activeRecommendation!.proposedTargetKcal,
        );
        expect(
          controller.state.activeRecommendation!.status,
          RecommendationStatus.approvedByUser,
        );

        // Toggle dataset to insufficient mode -> returns insufficient energy evidence state
        await controller.toggleDatasetMode();
        expect(controller.state.isSufficientDatasetMode, isFalse);
        expect(controller.state.energyEstimate, isNull);
        expect(controller.state.activeRecommendation, isNull);
        expect(
          companion.state.contextualReaction,
          KiboContextualReaction.analyticsInsufficientEnergyEvidence,
        );
      },
    );
  });

  group('AnalyticsScreen Widget, Localization & Theme Tests', () {
    testWidgets(
      'Renders Analytics Dashboard, date range filters, weight logging sheet, and recommendation approval flow',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: _returningUserOverrides(),
            child: const CaloriApp(),
          ),
        );
        await tester.pumpAndSettle();

        // Navigate to Analytics tab
        await tester.tap(find.text('Analytics'));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('kibo_companion_analytics')),
          findsOneWidget,
        );
        expect(
          find.text('Weight Trend (7-Day Placeholder)'),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('analytics_weight_line_chart')),
          findsOneWidget,
        );

        // Switch date range to Monthly (30D) and back to Weekly (7D)
        await tester.tap(
          find.byKey(const ValueKey('analytics_range_monthly')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('analytics_range_weekly')),
        );
        await tester.pumpAndSettle();

        // Open Weight Entry sheet and log a measurement for 2026-04-05
        await tester.ensureVisible(
          find.byKey(const ValueKey('analytics_open_weight_sheet_button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('analytics_open_weight_sheet_button')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Weight Measurement Log'), findsOneWidget);
        await tester.tap(
          find.byKey(const ValueKey('weight_entry_save_button')),
        );
        await tester.pumpAndSettle();

        // Scroll to Adaptive Energy Recommendation card and approve it
        await tester.scrollUntilVisible(
          find.byKey(
            const ValueKey('analytics_approve_recommendation_button'),
          ),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(
          find.byKey(
            const ValueKey('analytics_approve_recommendation_button'),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(
            const ValueKey('analytics_approve_recommendation_button'),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(
            const ValueKey('analytics_recommendation_decision_badge'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Supports Turkish and English localization and all 4 themes on AnalyticsScreen',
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

        // Navigate to Analytics tab
        await tester.tap(find.text('Analytics'));
        await tester.pumpAndSettle();

        // Switch to Turkish
        container.read(appLocaleProvider.notifier).state = const Locale('tr');
        await tester.pumpAndSettle();

        expect(
          find.text('Kilo Trendi (7 Günlük Yer Tutucu)'),
          findsOneWidget,
        );
        expect(find.text('Kilo Kaydet'), findsOneWidget);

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
            KiboCharacterColors.pawGold,
            const Color(0xFFF2B705),
          );
        }
      },
    );
  });
}
