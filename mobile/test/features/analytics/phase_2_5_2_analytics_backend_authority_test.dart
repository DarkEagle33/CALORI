import 'dart:convert';

import 'package:calori_mobile/core/config/app_config.dart';
import 'package:calori_mobile/core/config/app_environment_config.dart';
import 'package:calori_mobile/core/network/calori_api_client.dart';
import 'package:calori_mobile/core/network/network_providers.dart';
import 'package:calori_mobile/features/analytics/analytics_screen.dart';
import 'package:calori_mobile/features/analytics/application/analytics_controller.dart';
import 'package:calori_mobile/features/analytics/domain/analytics_models.dart';
import 'package:calori_mobile/features/analytics/domain/analytics_repository.dart';
import 'package:calori_mobile/features/analytics/domain/remote_analytics_repository.dart';
import 'package:calori_mobile/features/auth/application/auth_controller.dart';
import 'package:calori_mobile/features/auth/domain/auth_models.dart';
import 'package:calori_mobile/features/auth/domain/auth_repository.dart';
import 'package:calori_mobile/features/companion/application/companion_controller.dart';
import 'package:calori_mobile/features/nutrition/domain/nutrition_repository.dart';
import 'package:calori_mobile/features/onboarding/domain/onboarding_repository.dart';
import 'package:calori_mobile/features/workout/domain/workout_repository.dart';
import 'package:calori_mobile/core/localization/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  const testConfig = AppEnvironmentConfig(
    apiBaseUrl: 'http://127.0.0.1:8000',
    receiveTimeout: Duration(seconds: 5),
  );

  group('Phase 2.5.2 Analytics Backend Authority Unit & Repository Tests', () {
    test(
        'RemoteAnalyticsRepository calls GET /api/v1/analytics/energy and parses response with model uncertainty',
        () async {
      final mockClient = MockClient((request) async {
        expect(request.url.path, '/api/v1/analytics/energy');
        expect(request.url.queryParameters['start_date'], '2026-04-01');
        expect(request.url.queryParameters['end_date'], '2026-04-07');
        expect(request.headers['Authorization'], 'Bearer valid_jwt_token');

        final payload = {
          'calculation_status': 'insufficient_activity_model',
          'calculation_version': 'energy_engine_v2.5.2',
          'bmr_kcal': 1650.0,
          'bmr_formula': 'mifflin_st_jeor',
          'bmr_notes':
              'Mifflin-St Jeor estimated resting energy expenditure (REE), not a directly measured BMR. One-sided integer age uncertainty [0, +5] kcal/day.',
          'workout_expenditure_kcal': null,
          'activity_tdee_kcal': null,
          'empirical_tdee_kcal': null,
          'adaptive_tdee_kcal': null,
          'effective_tdee_kcal': 1650.0,
          'confidence_level': 'medium',
          'data_completeness_ratio': 0.85,
          'model_uncertainty_notes':
              'Activity energy calculations unavailable: activity model is not approved for production use. Confidence reflects data completeness, not absolute physiological certainty.',
          'recommendations': [],
        };

        return http.Response(
          jsonEncode(payload),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final apiClient = CaloriApiClient(
        config: testConfig,
        httpClient: mockClient,
        tokenProvider: () async => 'valid_jwt_token',
      );

      final repo = RemoteAnalyticsRepository(apiClient);
      final estimate = await repo.getEnergyEstimate(
        startDate: DateTime(2026, 4, 1),
        endDate: DateTime(2026, 4, 7),
      );

      expect(estimate, isNotNull);
      expect(estimate!.calculationStatus, 'insufficient_activity_model');
      expect(estimate.calculationMethodVersion, 'energy_engine_v2.5.2');
      expect(estimate.bmrKcal, 1650.0);
      expect(estimate.activityTdeeKcal, isNull);
      expect(estimate.workoutExpenditureKcal, isNull);
      expect(estimate.effectiveTdeeKcal, 1650.0);
      expect(estimate.confidenceLevel, 'medium');
      expect(
        estimate.modelUncertaintyNotes,
        contains('Confidence reflects data completeness'),
      );

      // Verify domain mapping
      final domain = estimate.toDomain();
      expect(domain.calculationStatus, 'insufficient_activity_model');
      expect(domain.bmrKcal, 1650);
      expect(domain.bmrNotes, contains('Mifflin-St Jeor estimated resting energy expenditure'));
      expect(domain.modelUncertaintyNotes, contains('activity model is not approved'));
    });

    test(
        'analyticsRepositoryProvider resolves to RemoteAnalyticsRepository in remoteApi mode and blocks silent fallback',
        () {
      final container = ProviderContainer(
        overrides: [
          caloriDevelopmentModeProvider.overrideWith((ref) => false),
          authControllerProvider.overrideWith(
            (ref) => AuthController(
              DevelopmentMockAuthRepository(
                initialUser: const AuthSessionUser(
                  id: 'u-1234',
                  email: 'test@example.com',
                  isDevelopmentMockUser: false,
                ),
              ),
            ),
          ),
          caloriApiClientProvider.overrideWithValue(
            CaloriApiClient(
              config: testConfig,
              httpClient: MockClient((_) async => http.Response('{}', 200)),
              tokenProvider: () async => 'mock_token',
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      final repo = container.read(analyticsRepositoryProvider);
      expect(repo, isA<RemoteAnalyticsRepository>());
      expect(repo, isNot(isA<LocalDevelopmentAnalyticsRepository>()));
    });

    test(
        'analyticsRepositoryProvider throws CaloriUnauthenticatedRepositoryAccessException when unauthenticated and dev mode disabled',
        () {
      final container = ProviderContainer(
        overrides: [
          caloriDevelopmentModeProvider.overrideWith((ref) => false),
          authControllerProvider.overrideWith(
            (ref) => AuthController(
              DevelopmentMockAuthRepository(initialUser: null),
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      expect(
        () => container.read(analyticsRepositoryProvider),
        throwsA(isA<CaloriUnauthenticatedRepositoryAccessException>()),
      );
    });
  });

  group('Phase 2.5.2 Analytics Screen Widget State Tests', () {
    AnalyticsDashboardState createBaseState({
      required String? calculationStatus,
      required bool isBackendUnavailable,
    }) {
      return AnalyticsDashboardState(
        selectedRange: AnalyticsDateRange.weekly,
        referenceDate: DateTime.utc(2026, 4, 6),
        weightHistory: const WeightHistory(measurements: []),
        weightTrend: const WeightTrendSummary(
          measurementCount: 0,
          hasSufficientDataForTrend: false,
          goalComparison: WeightGoalComparison.insufficientData,
          points: [],
        ),
        nutritionSummary: const NutritionAnalyticsSummary(
          totalDaysInRange: 7,
          loggedDaysCount: 0,
          loggingConsistencyRatio: 0.0,
          averageWaterIntakeMl: 0.0,
          dailyPoints: [],
        ),
        workoutSummary: const WorkoutAnalyticsSummary(
          totalDaysInRange: 7,
          completedSessionsCount: 0,
          weeklyFrequency: 0.0,
          totalDurationMinutes: 0,
          totalCompletedSets: 0,
          totalCompletedReps: 0,
          totalVolumeKg: 0.0,
          personalRecordsCount: 0,
        ),
        availableExercises: const [],
        selectedStrengthExerciseId: 'ex_incline_db_press',
        strengthProgressionEntries: const [],
        calibrationStatus: const CalibrationStatus(
          initialCalibrationDaysRequired: 30,
          observedDays: 5,
          loggedNutritionDays: 4,
          weightMeasurementCount: 3,
          isCalibrationComplete: false,
          dataCompletenessRatio: 0.85,
          missingActivityDataDetected: false,
        ),
        energyEstimate: EnergyEstimate(
          estimatedExpenditureKcal: 0,
          calculationMethodVersion: 'energy_engine_v2.5.2',
          confidence: RecommendationConfidence.low,
          evidence: const EnergyEvidence(
            periodStartDateKey: '2026-04-01',
            periodEndDateKey: '2026-04-07',
            observedDays: 5,
            loggedNutritionDays: 4,
            weightMeasurementsCount: 3,
            smoothedWeightChangeKg: 0.0,
            dataCompletenessRatio: 0.85,
            missingActivityDataDetected: false,
          ),
          calculationStatus: calculationStatus,
          bmrKcal: null,
          bmrNotes: calculationStatus == 'age_not_eligible'
              ? 'Predictive REE equations are not validated for pediatric populations under 19 years old.'
              : null,
          modelUncertaintyNotes: null,
        ),
        isSufficientDatasetMode: false,
        energyCalculationStatus: calculationStatus,
        isBackendUnavailable: isBackendUnavailable,
      );
    }

    Widget createTestWidget({required AnalyticsDashboardState state}) {
      return ProviderScope(
        overrides: [
          caloriDevelopmentModeProvider.overrideWith((ref) => true),
          authControllerProvider.overrideWith(
            (ref) => AuthController(
              DevelopmentMockAuthRepository(
                initialUser: const AuthSessionUser(
                  id: 'u-1234',
                  email: 'test@example.com',
                  isDevelopmentMockUser: true,
                ),
              ),
            ),
          ),
          analyticsControllerProvider.overrideWith(
            (ref) => _StaticMockAnalyticsController(state),
          ),
        ],
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: Locale('en'),
          home: Scaffold(
            body: AnalyticsScreen(),
          ),
        ),
      );
    }

    testWidgets(
        'Renders age ineligible warning card when backend returns age_not_eligible',
        (tester) async {
      final state = createBaseState(
        calculationStatus: 'age_not_eligible',
        isBackendUnavailable: false,
      );

      await tester.pumpWidget(createTestWidget(state: state));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('analytics_energy_age_ineligible_card')),
        findsOneWidget,
      );
      expect(
        find.text(
          'Energy expenditure estimation is not available for users under 19 years old. Adult predictive models are not validated for pediatric populations.',
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('analytics_energy_unavailable_card')),
        findsNothing,
      );
    });

    testWidgets(
        'Renders backend unavailable card when backend service returns error or is unreachable',
        (tester) async {
      final state = createBaseState(
        calculationStatus: 'unavailable',
        isBackendUnavailable: true,
      );

      await tester.pumpWidget(createTestWidget(state: state));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('analytics_energy_unavailable_card')),
        findsOneWidget,
      );
      expect(
        find.text(
          'Energy calculation service is temporarily unavailable. Calorie targets remain unchanged.',
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('analytics_energy_age_ineligible_card')),
        findsNothing,
      );
    });
  });
}

class _StaticMockAnalyticsController extends AnalyticsController {
  _StaticMockAnalyticsController(AnalyticsDashboardState initialState)
      : super(
          analyticsRepository: LocalDevelopmentAnalyticsRepository(
            nutritionRepository:
                LocalDevelopmentNutritionRepository(seedInitialData: false),
            seedInitialData: false,
          ),
          nutritionRepository:
              LocalDevelopmentNutritionRepository(seedInitialData: false),
          workoutRepository: LocalDevelopmentWorkoutRepository(),
          onboardingRepository: LocalDevelopmentUserOnboardingRepository(),
          companionController: KiboCompanionController(),
        ) {
    state = initialState;
  }

  @override
  Future<void> refreshAnalytics() async {}
}
