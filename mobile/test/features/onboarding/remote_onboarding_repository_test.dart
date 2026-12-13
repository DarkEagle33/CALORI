import 'dart:async';
import 'dart:convert';

import 'package:calori_mobile/app/app_shell_screen.dart';
import 'package:calori_mobile/core/config/app_config.dart';
import 'package:calori_mobile/core/config/app_environment_config.dart';
import 'package:calori_mobile/core/localization/app_localizations.dart';
import 'package:calori_mobile/core/network/api_exceptions.dart';
import 'package:calori_mobile/core/network/calori_api_client.dart';
import 'package:calori_mobile/core/network/dto/analytics_dto.dart';
import 'package:calori_mobile/core/network/dto/json_numeric_parser.dart';
import 'package:calori_mobile/core/network/dto/nutrition_dto.dart';
import 'package:calori_mobile/core/network/dto/workout_dto.dart';
import 'package:calori_mobile/core/routing/app_router.dart';
import 'package:calori_mobile/features/auth/application/auth_controller.dart';
import 'package:calori_mobile/features/auth/domain/auth_models.dart';
import 'package:calori_mobile/features/auth/domain/auth_repository.dart';
import 'package:calori_mobile/features/auth/presentation/welcome_screen.dart';
import 'package:calori_mobile/features/onboarding/application/onboarding_controller.dart';
import 'package:calori_mobile/features/onboarding/domain/onboarding_models.dart';
import 'package:calori_mobile/features/onboarding/domain/onboarding_repository.dart';
import 'package:calori_mobile/features/onboarding/domain/remote_user_onboarding_repository.dart';
import 'package:calori_mobile/features/onboarding/presentation/onboarding_flow_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('RemoteUserOnboardingRepository Unit Tests', () {
    late AppEnvironmentConfig testConfig;

    setUp(() {
      testConfig = const AppEnvironmentConfig(
        apiBaseUrl: 'http://127.0.0.1:8000',
        receiveTimeout: Duration(seconds: 5),
      );
    });

    test('mapRecordToSubmitRequest generates exact FastAPI schema payload', () {
      const record = OnboardingRecord(
        userProfile: UserProfile(
          displayName: 'Test User',
          birthYear: 1995,
          heightCm: 178.5,
          energyEstimationMethod: EnergyEstimationMethod.weightBased,
          biologicalSex: BiologicalSex.male,
        ),
        bodyMeasurements: BodyMeasurements(
          currentWeightKg: 75.2,
          waistCm: 82.0,
          hipCm: 98.0,
          neckCm: 38.5,
          bodyFatPercentage: 16.5,
        ),
        fitnessGoalPreferences: FitnessGoalPreferences(
          primaryGoal: FitnessGoalType.loseWeight,
          preferredPace: GoalPace.steady,
          targetWeightKg: 70.0,
          targetDateIso: '2026-12-31',
        ),
        activityLevel: ActivityLevel.moderatelyActive,
        confirmedPersonalizationNotice: true,
        isCompleted: true,
      );

      final payload =
          RemoteUserOnboardingRepository.mapRecordToSubmitRequest(record);

      expect(payload['display_name'], 'Test User');
      expect(payload['birth_year'], 1995);
      expect(payload['height_cm'], 178.5);
      expect(payload['biological_sex'], 'male');
      expect(payload['energy_estimation_method'], 'weight_based');
      expect(payload['current_weight_kg'], 75.2);
      expect(payload['waist_cm'], 82.0);
      expect(payload['hip_cm'], 98.0);
      expect(payload['neck_cm'], 38.5);
      expect(payload['body_fat_percentage'], 16.5);
      expect(payload['primary_goal'], 'lose_weight');
      expect(payload['preferred_pace'], 'steady');
      expect(payload['target_weight_kg'], 70.0);
      expect(payload['target_date'], '2026-12-31');
      expect(payload['activity_level'], 'moderately_active');
      expect(payload['confirmed_personalization_notice'], isTrue);
      expect(payload['preferred_language'], 'tr');
      expect(payload['preferred_theme_palette'], 'amber_warm');
      expect(payload['preferred_theme_mode'], 'light');
    });

    test('mapRecordToSubmitRequest preserves null optional measurements', () {
      const record = OnboardingRecord(
        userProfile: UserProfile(
          displayName: 'Minimal User',
          birthYear: 2000,
          heightCm: 165.0,
          energyEstimationMethod: EnergyEstimationMethod.leanMassBased,
        ),
        bodyMeasurements: BodyMeasurements(
          currentWeightKg: 60.0,
        ),
        fitnessGoalPreferences: FitnessGoalPreferences(
          primaryGoal: FitnessGoalType.maintainWeight,
          preferredPace: GoalPace.gradual,
        ),
        activityLevel: ActivityLevel.sedentary,
        confirmedPersonalizationNotice: true,
        isCompleted: true,
      );

      final payload =
          RemoteUserOnboardingRepository.mapRecordToSubmitRequest(record);

      expect(payload['display_name'], 'Minimal User');
      expect(payload['biological_sex'], isNull);
      expect(payload['energy_estimation_method'], 'lean_mass_based');
      expect(payload['current_weight_kg'], 60.0);
      expect(payload.containsKey('waist_cm'), isFalse);
      expect(payload.containsKey('hip_cm'), isFalse);
      expect(payload.containsKey('neck_cm'), isFalse);
      expect(payload.containsKey('body_fat_percentage'), isFalse);
      expect(payload.containsKey('target_weight_kg'), isFalse);
      expect(payload.containsKey('target_date'), isFalse);
    });

    test('mapProfileResponseToRecord correctly parses FastAPI ProfileResponse',
        () {
      final json = {
        'id': '541c5838-e371-4900-81cb-0ee2b2b13536',
        'email': 'user@calori.app',
        'display_name': 'Ayşe Yılmaz',
        'birth_year': 1992,
        'biological_sex': 'female',
        'preferred_language': 'tr',
        'preferred_theme_palette': 'amber_warm',
        'preferred_theme_mode': 'light',
        'onboarding_completed_at': '2026-11-06T19:00:00Z',
        'created_at': '2026-11-06T18:00:00Z',
        'updated_at': '2026-11-06T19:00:00Z',
        'latest_measurement': {
          'id': '641c5838-e371-4900-81cb-0ee2b2b13537',
          'user_id': '541c5838-e371-4900-81cb-0ee2b2b13536',
          'measured_at': '2026-11-06T19:00:00Z',
          'created_at': '2026-11-06T19:00:00Z',
          'height_cm': 168.0,
          'weight_kg': 62.5,
          'waist_cm': 68.0,
          'hip_cm': 95.0,
          'neck_cm': 32.0,
          'body_fat_percentage': 22.0,
        },
        'fitness_goal': {
          'id': '741c5838-e371-4900-81cb-0ee2b2b13538',
          'user_id': '541c5838-e371-4900-81cb-0ee2b2b13536',
          'primary_goal': 'lose_weight',
          'activity_level': 'lightly_active',
          'goal_pace': 'steady',
          'target_weight_kg': 58.0,
          'target_date': '2026-12-01',
          'daily_calorie_target_kcal': null,
          'daily_protein_target_grams': null,
          'daily_carbs_target_grams': null,
          'daily_fat_target_grams': null,
          'daily_water_target_ml': null,
          'targets_status': 'not_set',
          'targets_confirmed_at': null,
          'use_adaptive_energy_model': true,
          'include_logged_workouts_in_expenditure': false,
          'created_at': '2026-11-06T19:00:00Z',
          'updated_at': '2026-11-06T19:00:00Z',
        },
      };

      final record =
          RemoteUserOnboardingRepository.mapProfileResponseToRecord(json);

      expect(record.userProfile.displayName, 'Ayşe Yılmaz');
      expect(record.userProfile.birthYear, 1992);
      expect(record.userProfile.heightCm, 168.0);
      expect(record.userProfile.biologicalSex, BiologicalSex.female);
      expect(record.userProfile.energyEstimationMethod,
          EnergyEstimationMethod.weightBased);

      expect(record.bodyMeasurements.currentWeightKg, 62.5);
      expect(record.bodyMeasurements.waistCm, 68.0);
      expect(record.bodyMeasurements.hipCm, 95.0);
      expect(record.bodyMeasurements.neckCm, 32.0);
      expect(record.bodyMeasurements.bodyFatPercentage, 22.0);

      expect(record.fitnessGoalPreferences.primaryGoal,
          FitnessGoalType.loseWeight);
      expect(record.fitnessGoalPreferences.preferredPace, GoalPace.steady);
      expect(record.fitnessGoalPreferences.targetWeightKg, 58.0);
      expect(record.fitnessGoalPreferences.targetDateIso, '2026-12-01');

      expect(record.activityLevel, ActivityLevel.lightlyActive);
      expect(record.isCompleted, isTrue);
    });

    test('isOnboardingCompleted returns true when is_completed=true', () async {
      final mockHttp = MockClient((request) async {
        expect(request.url.path, '/api/v1/onboarding');
        expect(request.method, 'GET');
        return http.Response(
          jsonEncode({
            'is_completed': true,
            'completed_at': '2026-11-06T20:00:00Z',
            'has_profile': true,
            'has_measurements': true,
            'has_fitness_goals': true,
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final client = CaloriApiClient(
        config: testConfig,
        httpClient: mockHttp,
        tokenProvider: () async => 'mock-jwt-token',
      );
      final repo = RemoteUserOnboardingRepository(client);

      final completed = await repo.isOnboardingCompleted();
      expect(completed, isTrue);
    });

    test('isOnboardingCompleted throws CaloriAuthenticationException when unauthenticated', () async {
      final mockHttp = MockClient((request) async => http.Response('{}', 200));
      final client = CaloriApiClient(
        config: testConfig,
        httpClient: mockHttp,
        tokenProvider: () async => null, // Unauthenticated!
      );
      final repo = RemoteUserOnboardingRepository(client);

      expect(
        () => repo.isOnboardingCompleted(),
        throwsA(isA<CaloriAuthenticationException>()),
      );
    });

    test('loadOnboardingRecord returns null when is_completed=false', () async {
      final mockHttp = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'is_completed': false,
            'completed_at': null,
            'has_profile': false,
            'has_measurements': false,
            'has_fitness_goals': false,
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final client = CaloriApiClient(
        config: testConfig,
        httpClient: mockHttp,
        tokenProvider: () async => 'valid-token',
      );
      final repo = RemoteUserOnboardingRepository(client);

      final record = await repo.loadOnboardingRecord();
      expect(record, isNull);
      expect(repo.currentRecord, isNull);
    });

    test('saveOnboardingRecord sends PUT /api/v1/onboarding and caches result',
        () async {
      late Map<String, dynamic> capturedBody;
      final mockHttp = MockClient((request) async {
        if (request.method == 'PUT' && request.url.path == '/api/v1/onboarding') {
          capturedBody = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'id': '11111111-2222-3333-4444-555555555555',
              'email': 'saved@calori.app',
              'display_name': capturedBody['display_name'],
              'birth_year': capturedBody['birth_year'],
              'biological_sex': capturedBody['biological_sex'],
              'preferred_language': 'tr',
              'preferred_theme_palette': 'amber_warm',
              'preferred_theme_mode': 'light',
              'onboarding_completed_at': '2026-11-06T20:30:00Z',
              'created_at': '2026-11-06T20:30:00Z',
              'updated_at': '2026-11-06T20:30:00Z',
              'latest_measurement': {
                'id': '22222222-3333-4444-5555-666666666666',
                'user_id': '11111111-2222-3333-4444-555555555555',
                'measured_at': '2026-11-06T20:30:00Z',
                'created_at': '2026-11-06T20:30:00Z',
                'height_cm': capturedBody['height_cm'],
                'weight_kg': capturedBody['current_weight_kg'],
              },
              'fitness_goal': {
                'id': '33333333-4444-5555-6666-777777777777',
                'user_id': '11111111-2222-3333-4444-555555555555',
                'primary_goal': capturedBody['primary_goal'],
                'activity_level': capturedBody['activity_level'],
                'goal_pace': capturedBody['preferred_pace'],
                'targets_status': 'not_set',
                'use_adaptive_energy_model': true,
                'include_logged_workouts_in_expenditure': false,
                'created_at': '2026-11-06T20:30:00Z',
                'updated_at': '2026-11-06T20:30:00Z',
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('Not Found', 404);
      });

      final client = CaloriApiClient(
        config: testConfig,
        httpClient: mockHttp,
        tokenProvider: () async => 'jwt-token-ok',
      );
      final repo = RemoteUserOnboardingRepository(client);

      const record = OnboardingRecord(
        userProfile: UserProfile(
          displayName: 'Remote User',
          birthYear: 1990,
          heightCm: 175.0,
          energyEstimationMethod: EnergyEstimationMethod.weightBased,
          biologicalSex: BiologicalSex.male,
        ),
        bodyMeasurements: BodyMeasurements(
          currentWeightKg: 80.0,
        ),
        fitnessGoalPreferences: FitnessGoalPreferences(
          primaryGoal: FitnessGoalType.gainWeight,
          preferredPace: GoalPace.steady,
          targetWeightKg: 85.0,
        ),
        activityLevel: ActivityLevel.veryActive,
        confirmedPersonalizationNotice: true,
        isCompleted: true,
      );

      await repo.saveOnboardingRecord(record);

      expect(capturedBody['display_name'], 'Remote User');
      expect(capturedBody['current_weight_kg'], 80.0);
      expect(repo.currentRecord, isNotNull);
      expect(repo.currentRecord!.userProfile.displayName, 'Remote User');
      expect(repo.currentRecord!.isCompleted, isTrue);
    });
  });

  group('userOnboardingRepositoryProvider Matrix Tests', () {
    test('Returns LocalDevelopmentUserOnboardingRepository when dev mode is true', () {
      final container = ProviderContainer(
        overrides: [
          caloriDevelopmentModeProvider.overrideWithValue(true),
        ],
      );
      addTearDown(container.dispose);

      final repo = container.read(userOnboardingRepositoryProvider);
      expect(repo, isA<LocalDevelopmentUserOnboardingRepository>());
      expect(repo.currentRecord, isNotNull);
      expect(repo.currentRecord!.isCompleted, isTrue);
    });

    test('Returns RemoteUserOnboardingRepository when dev mode is false', () {
      final container = ProviderContainer(
        overrides: [
          caloriDevelopmentModeProvider.overrideWithValue(false),
        ],
      );
      addTearDown(container.dispose);

      final repo = container.read(userOnboardingRepositoryProvider);
      expect(repo, isA<RemoteUserOnboardingRepository>());
    });
  });

  group('OnboardingController Async & Error Resilience Tests', () {
    test('completeOnboarding prevents double-tap and transitions isSubmitting state', () async {
      int apiCallCount = 0;
      final mockHttp = MockClient((request) async {
        apiCallCount++;
        await Future.delayed(const Duration(milliseconds: 50));
        return http.Response(
          jsonEncode({
            'id': '11111111-2222-3333-4444-555555555555',
            'email': 'async@calori.app',
            'display_name': 'Async User',
            'birth_year': 1999,
            'biological_sex': 'female',
            'preferred_language': 'tr',
            'preferred_theme_palette': 'amber_warm',
            'preferred_theme_mode': 'light',
            'onboarding_completed_at': '2026-11-06T21:00:00Z',
            'created_at': '2026-11-06T21:00:00Z',
            'updated_at': '2026-11-06T21:00:00Z',
            'latest_measurement': {
              'id': '22222222-3333-4444-5555-666666666666',
              'user_id': '11111111-2222-3333-4444-555555555555',
              'measured_at': '2026-11-06T21:00:00Z',
              'created_at': '2026-11-06T21:00:00Z',
              'height_cm': 165.0,
              'weight_kg': 58.0,
            },
            'fitness_goal': {
              'id': '33333333-4444-5555-6666-777777777777',
              'user_id': '11111111-2222-3333-4444-555555555555',
              'primary_goal': 'maintain_weight',
              'activity_level': 'moderately_active',
              'goal_pace': 'steady',
              'targets_status': 'not_set',
              'use_adaptive_energy_model': true,
              'include_logged_workouts_in_expenditure': false,
              'created_at': '2026-11-06T21:00:00Z',
              'updated_at': '2026-11-06T21:00:00Z',
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final client = CaloriApiClient(
        config: const AppEnvironmentConfig(
          apiBaseUrl: 'http://127.0.0.1:8000',
        ),
        httpClient: mockHttp,
        tokenProvider: () async => 'valid-jwt',
      );
      final repo = RemoteUserOnboardingRepository(client);
      final controller = OnboardingController(repo, isDevelopmentMode: false);

      // Fill valid step data
      controller.updatePersonalInfo(
        displayName: 'Async User',
        birthYearInput: '1999',
        heightCmInput: '165',
        energyEstimationMethod: EnergyEstimationMethod.weightBased,
        biologicalSex: BiologicalSex.female,
      );
      controller.updateBodyMeasurements(currentWeightKgInput: '58');
      controller.selectPrimaryGoal(FitnessGoalType.maintainWeight);
      controller.selectActivityLevel(ActivityLevel.moderatelyActive);
      controller.updateGoalPreferences(preferredPace: GoalPace.steady);
      controller.setPersonalizationNoticeConfirmed(true);

      // Fire concurrent submissions
      final future1 = controller.completeOnboarding();
      expect(controller.state.isSubmitting, isTrue);

      final future2 = controller.completeOnboarding(); // Double tap!
      expect(future2, completion(isNull)); // Second tap blocked immediately

      final record = await future1;
      expect(record, isNotNull);
      expect(apiCallCount, 1);
      expect(controller.state.isSubmitting, isFalse);
      expect(controller.state.isOnboardingComplete, isTrue);
    });

    test('completeOnboarding on 422 failure preserves user input and exposes validation error',
        () async {
      final mockHttp = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'detail': [
              {
                'loc': ['body', 'display_name'],
                'msg': 'String should have at least 2 characters',
                'type': 'string_too_short',
              }
            ]
          }),
          422,
          headers: {'content-type': 'application/json'},
        );
      });

      final client = CaloriApiClient(
        config: const AppEnvironmentConfig(
          apiBaseUrl: 'http://127.0.0.1:8000',
        ),
        httpClient: mockHttp,
        tokenProvider: () async => 'jwt-token',
      );
      final repo = RemoteUserOnboardingRepository(client);
      final controller = OnboardingController(repo, isDevelopmentMode: false);

      controller.updatePersonalInfo(
        displayName: 'Valid Name',
        birthYearInput: '1990',
        heightCmInput: '170',
        energyEstimationMethod: EnergyEstimationMethod.leanMassBased,
      );
      controller.updateBodyMeasurements(currentWeightKgInput: '70');
      controller.selectPrimaryGoal(FitnessGoalType.maintainWeight);
      controller.selectActivityLevel(ActivityLevel.sedentary);
      controller.setPersonalizationNoticeConfirmed(true);

      final result = await controller.completeOnboarding();
      expect(result, isNull);
      expect(controller.state.isSubmitting, isFalse);
      expect(controller.state.isOnboardingComplete, isFalse);
      expect(controller.state.submissionError, contains('String should have at least 2 characters'));

      // User entered inputs remain preserved
      expect(controller.state.displayName, 'Valid Name');
      expect(controller.state.birthYearInput, '1990');
      expect(controller.state.currentWeightKgInput, '70');
    });

    test('checkOnboardingStatus handles network failures gracefully without assuming incomplete',
        () async {
      final mockHttp = MockClient((request) async {
        throw const CaloriNetworkException('Connection refused');
      });

      final client = CaloriApiClient(
        config: const AppEnvironmentConfig(
          apiBaseUrl: 'http://127.0.0.1:8000',
        ),
        httpClient: mockHttp,
        tokenProvider: () async => 'jwt-token',
      );
      final repo = RemoteUserOnboardingRepository(client);
      final controller = OnboardingController(repo, isDevelopmentMode: false);

      await controller.checkOnboardingStatus();

      expect(controller.state.isCheckingStatus, isFalse);
      expect(controller.state.statusCheckCompleted, isFalse);
      expect(controller.state.statusCheckError, isNotNull);
      expect(controller.state.statusCheckError, contains('İnternet bağlantısı kurulamadı'));
    });
  });

  group('Onboarding UI & Gate Widget Tests', () {
    testWidgets('Onboarding complete button displays loading state and prevents double taps',
        (WidgetTester tester) async {
      final mockHttp = MockClient((request) async {
        await Future.delayed(const Duration(milliseconds: 100));
        return http.Response(
          jsonEncode({
            'id': '11111111-2222-3333-4444-555555555555',
            'email': 'ui_test@calori.app',
            'display_name': 'Test User',
            'birth_year': 1995,
            'biological_sex': 'male',
            'preferred_language': 'tr',
            'preferred_theme_palette': 'amber_warm',
            'preferred_theme_mode': 'light',
            'onboarding_completed_at': '2026-11-06T21:00:00Z',
            'created_at': '2026-11-06T21:00:00Z',
            'updated_at': '2026-11-06T21:00:00Z',
            'latest_measurement': {
              'id': '22222222-3333-4444-5555-666666666666',
              'user_id': '11111111-2222-3333-4444-555555555555',
              'measured_at': '2026-11-06T21:00:00Z',
              'created_at': '2026-11-06T21:00:00Z',
              'height_cm': 175.0,
              'weight_kg': 72.0,
            },
            'fitness_goal': {
              'id': '33333333-4444-5555-6666-777777777777',
              'user_id': '11111111-2222-3333-4444-555555555555',
              'primary_goal': 'maintain_weight',
              'activity_level': 'sedentary',
              'goal_pace': 'steady',
              'targets_status': 'not_set',
              'use_adaptive_energy_model': true,
              'include_logged_workouts_in_expenditure': false,
              'created_at': '2026-11-06T21:00:00Z',
              'updated_at': '2026-11-06T21:00:00Z',
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final client = CaloriApiClient(
        config: const AppEnvironmentConfig(
          apiBaseUrl: 'http://127.0.0.1:8000',
        ),
        httpClient: mockHttp,
        tokenProvider: () async => 'jwt-token',
      );
      final repo = RemoteUserOnboardingRepository(client);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            caloriDevelopmentModeProvider.overrideWithValue(false),
            userOnboardingRepositoryProvider.overrideWithValue(repo),
          ],
          child: MaterialApp(
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: const [Locale('tr'), Locale('en')],
            home: const OnboardingFlowScreen(),
            routes: {
              AppRouter.shellRoute: (context) => const Scaffold(
                    key: Key('app_shell_mock'),
                    body: Text('Shell'),
                  ),
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      final element = tester.element(find.byType(OnboardingFlowScreen));
      final container = ProviderScope.containerOf(element);
      final controller = container.read(onboardingControllerProvider.notifier);

      // Pre-fill valid onboarding data and navigate to Step 6 (Summary)
      controller.updatePersonalInfo(
        displayName: 'Test User',
        birthYearInput: '1995',
        heightCmInput: '175',
        energyEstimationMethod: EnergyEstimationMethod.weightBased,
        biologicalSex: BiologicalSex.male,
      );
      controller.updateBodyMeasurements(currentWeightKgInput: '72');
      controller.selectPrimaryGoal(FitnessGoalType.maintainWeight);
      controller.selectActivityLevel(ActivityLevel.sedentary);
      controller.updateGoalPreferences(preferredPace: GoalPace.steady);
      controller.setPersonalizationNoticeConfirmed(true);
      controller.goToStep(OnboardingStep.summary);

      await tester.pumpAndSettle();

      final completeButton = find.byKey(const Key('onboarding_complete_button'));
      expect(completeButton, findsOneWidget);

      // Tap Complete
      await tester.tap(completeButton);
      await tester.pump(); // Advance 1 frame to inspect loading state

      // Complete button is disabled while in flight
      final filledButton = tester.widget<FilledButton>(completeButton);
      expect(filledButton.onPressed, isNull);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      await tester.pumpAndSettle();
    });
  });

  group('Phase 2.6 Task 06.2.1 Structured Activity & Weight-Loss Strategy Tests (FL-01..FL-10)', () {
    Widget buildTestOnboardingApp(UserOnboardingRepository repo, {Locale locale = const Locale('tr')}) {
      return ProviderScope(
        overrides: [
          caloriDevelopmentModeProvider.overrideWithValue(false),
          userOnboardingRepositoryProvider.overrideWithValue(repo),
        ],
        child: MaterialApp(
          locale: locale,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [Locale('tr'), Locale('en')],
          home: const OnboardingFlowScreen(),
          routes: {
            AppRouter.shellRoute: (context) => const Scaffold(
                  key: Key('app_shell_mock'),
                  body: Text('Shell'),
                ),
          },
        ),
      );
    }

    testWidgets('FL-01: Step 4 zero-activity state hides duration controls and serializes null durations',
        (WidgetTester tester) async {
      final repo = LocalDevelopmentUserOnboardingRepository();
      await tester.pumpWidget(buildTestOnboardingApp(repo));
      await tester.pumpAndSettle();

      final element = tester.element(find.byType(OnboardingFlowScreen));
      final container = ProviderScope.containerOf(element);
      final controller = container.read(onboardingControllerProvider.notifier);

      controller.goToStep(OnboardingStep.activityLevel);
      await tester.pumpAndSettle();

      // Verify all counts default to 0 and duration sections are hidden
      expect(controller.state.resistanceDaysPerWeek, 0);
      expect(controller.state.cardioSessionsPerWeek, 0);
      expect(controller.state.walkingDaysPerWeek, 0);
      expect(find.byKey(const Key('onboarding_resistance_minutes_section')), findsNothing);
      expect(find.byKey(const Key('onboarding_cardio_minutes_section')), findsNothing);
      expect(find.byKey(const Key('onboarding_walking_minutes_section')), findsNothing);

      // Select subjective activity level -> Step 4 is valid even with zero structured activity
      controller.selectActivityLevel(ActivityLevel.sedentary);
      await tester.pumpAndSettle();
      expect(controller.isStepValid(OnboardingStep.activityLevel), isTrue);

      final structured = controller.state.structuredActivityProfile;
      expect(structured.resistanceDaysPerWeek, 0);
      expect(structured.resistanceMinutesPerSession, isNull);
      expect(structured.cardioSessionsPerWeek, 0);
      expect(structured.cardioMinutesPerSession, isNull);
      expect(structured.walkingDaysPerWeek, 0);
      expect(structured.walkingMinutesPerWalkingDay, isNull);
      expect(structured.otherSports, isEmpty);
    });

    testWidgets('FL-02: Step 4 adaptive duration reveal & preservation (A8)',
        (WidgetTester tester) async {
      final repo = LocalDevelopmentUserOnboardingRepository();
      await tester.pumpWidget(buildTestOnboardingApp(repo));
      await tester.pumpAndSettle();

      final element = tester.element(find.byType(OnboardingFlowScreen));
      final container = ProviderScope.containerOf(element);
      final controller = container.read(onboardingControllerProvider.notifier);

      controller.goToStep(OnboardingStep.activityLevel);
      controller.selectActivityLevel(ActivityLevel.moderatelyActive);
      await tester.pumpAndSettle();

      // Initially 0 days -> duration hidden
      expect(find.byKey(const Key('onboarding_resistance_minutes_section')), findsNothing);

      // Set resistance days 0 -> 3 and duration -> 60 min
      controller.setResistanceDaysPerWeek(3);
      controller.setResistanceMinutesPerSession(60);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('onboarding_resistance_minutes_section')), findsOneWidget);
      expect(controller.state.structuredActivityProfile.resistanceMinutesPerSession, 60);

      // Set resistance days 3 -> 0: hides duration in UI and sends null in payload, but preserves 60 in draft state
      controller.setResistanceDaysPerWeek(0);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('onboarding_resistance_minutes_section')), findsNothing);
      expect(controller.state.structuredActivityProfile.resistanceMinutesPerSession, isNull);
      expect(controller.state.resistanceMinutesPerSession, 60);

      // Set resistance days 0 -> 3: restores 60 min in UI and payload
      controller.setResistanceDaysPerWeek(3);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('onboarding_resistance_minutes_section')), findsOneWidget);
      expect(controller.state.resistanceMinutesPerSession, 60);
      expect(controller.state.structuredActivityProfile.resistanceMinutesPerSession, 60);
    });

    test('FL-03: Step 4 boundary enforcement for frequency and duration controls', () {
      final repo = LocalDevelopmentUserOnboardingRepository();
      final controller = OnboardingController(repo, isDevelopmentMode: false);

      // Resistance: days 0..7, minutes 15..240
      controller.setResistanceDaysPerWeek(-5);
      expect(controller.state.resistanceDaysPerWeek, 0);
      controller.setResistanceDaysPerWeek(12);
      expect(controller.state.resistanceDaysPerWeek, 7);

      controller.setResistanceMinutesPerSession(5);
      expect(controller.state.resistanceMinutesPerSession, 15);
      controller.setResistanceMinutesPerSession(500);
      expect(controller.state.resistanceMinutesPerSession, 240);

      // Cardio: sessions 0..14, minutes 5..240
      controller.setCardioSessionsPerWeek(-1);
      expect(controller.state.cardioSessionsPerWeek, 0);
      controller.setCardioSessionsPerWeek(20);
      expect(controller.state.cardioSessionsPerWeek, 14);

      controller.setCardioMinutesPerSession(1);
      expect(controller.state.cardioMinutesPerSession, 5);
      controller.setCardioMinutesPerSession(300);
      expect(controller.state.cardioMinutesPerSession, 240);

      // Walking: days 0..7, minutes 5..240
      controller.setWalkingDaysPerWeek(-2);
      expect(controller.state.walkingDaysPerWeek, 0);
      controller.setWalkingDaysPerWeek(9);
      expect(controller.state.walkingDaysPerWeek, 7);

      controller.setWalkingMinutesPerWalkingDay(2);
      expect(controller.state.walkingMinutesPerWalkingDay, 5);
      controller.setWalkingMinutesPerWalkingDay(250);
      expect(controller.state.walkingMinutesPerWalkingDay, 240);
    });

    test('FL-04: Step 4 other_sports add/remove/max-10 (A7) and duplicate prevention (A9)', () {
      final repo = LocalDevelopmentUserOnboardingRepository();
      final controller = OnboardingController(repo, isDevelopmentMode: false);
      controller.selectActivityLevel(ActivityLevel.lightlyActive);

      // Add up to 10 sports
      for (var i = 0; i < 12; i++) {
        controller.addOtherSport();
      }
      expect(controller.state.otherSports.length, 10);

      // Check duplicate prevention (A9): two identical non-other sport codes are invalid
      while (controller.state.otherSports.isNotEmpty) {
        controller.removeOtherSport(0);
      }
      expect(controller.state.otherSports, isEmpty);

      controller.addOtherSport(sportCode: SportCode.tennis);
      expect(controller.isStepValid(OnboardingStep.activityLevel), isTrue);

      // Force a duplicate tennis entry and verify validation rejects it
      controller.addOtherSport(sportCode: SportCode.basketball);
      controller.updateOtherSport(
        1,
        const ActivitySportEntry(
          sportCode: SportCode.tennis,
          sessionsPerWeek: 2,
          minutesPerSession: 60,
        ),
      );
      expect(controller.isStepValid(OnboardingStep.activityLevel), isFalse);

      // Two 'other' sports with different custom labels are valid, same custom label (case-insensitive) is invalid
      controller.updateOtherSport(
        0,
        const ActivitySportEntry(
          sportCode: SportCode.other,
          customLabel: 'Rowing',
          sessionsPerWeek: 2,
          minutesPerSession: 45,
        ),
      );
      controller.updateOtherSport(
        1,
        const ActivitySportEntry(
          sportCode: SportCode.other,
          customLabel: '  rowing ',
          sessionsPerWeek: 3,
          minutesPerSession: 45,
        ),
      );
      expect(controller.isStepValid(OnboardingStep.activityLevel), isFalse);

      controller.updateOtherSport(
        1,
        const ActivitySportEntry(
          sportCode: SportCode.other,
          customLabel: 'Fencing',
          sessionsPerWeek: 3,
          minutesPerSession: 45,
        ),
      );
      expect(controller.isStepValid(OnboardingStep.activityLevel), isTrue);
    });

    test('FL-05 & FL-06: Step 4 subjective activity_level no longer required and sports_experience_level defaults to beginner and updates', () {
      final repo = LocalDevelopmentUserOnboardingRepository();
      final controller = OnboardingController(repo, isDevelopmentMode: false);

      // Defaults
      expect(controller.state.activityLevel, isNull);
      expect(controller.state.lifestyleActivityLevel, LifestyleActivityLevel.mostlySitting);
      expect(controller.state.sportsExperienceLevel, SportsExperienceLevel.beginner);
      // Step 4 is valid with defaults
      expect(controller.isStepValid(OnboardingStep.activityLevel), isTrue);

      // Updating lifestyle and sports experience updates state and remains valid
      controller.selectLifestyleActivityLevel(LifestyleActivityLevel.physicallyDemanding);
      controller.selectSportsExperienceLevel(SportsExperienceLevel.intermediate);
      expect(controller.isStepValid(OnboardingStep.activityLevel), isTrue);
      expect(controller.state.lifestyleActivityLevel, LifestyleActivityLevel.physicallyDemanding);
      expect(controller.state.sportsExperienceLevel, SportsExperienceLevel.intermediate);

      controller.selectSportsExperienceLevel(SportsExperienceLevel.advanced);
      expect(controller.isStepValid(OnboardingStep.activityLevel), isTrue);
      expect(controller.state.sportsExperienceLevel, SportsExperienceLevel.advanced);
    });

    testWidgets('FL-07 & FL-08: Step 5 weight_loss_strategy shown only for loseWeight with exact Turkish copy and resets on goal change',
        (WidgetTester tester) async {
      final repo = LocalDevelopmentUserOnboardingRepository();
      await tester.pumpWidget(buildTestOnboardingApp(repo, locale: const Locale('tr')));
      await tester.pumpAndSettle();

      final element = tester.element(find.byType(OnboardingFlowScreen));
      final container = ProviderScope.containerOf(element);
      final controller = container.read(onboardingControllerProvider.notifier);

      // Select loseWeight and go to Step 5
      controller.selectPrimaryGoal(FitnessGoalType.loseWeight);
      controller.goToStep(OnboardingStep.goalPreferences);
      await tester.pumpAndSettle();

      // Default is standard
      expect(controller.state.weightLossStrategy, WeightLossStrategy.standard);
      expect(find.byKey(const ValueKey('onboarding_strategy_standard')), findsOneWidget);
      expect(find.byKey(const ValueKey('onboarding_strategy_muscle_preservation')), findsOneWidget);

      // Verify exact Turkish copy
      expect(find.text('Kas kütlemi koruyarak zayıflamak'), findsOneWidget);
      expect(
        find.text('Yağ kaybına odaklanırken kas kütleni korumayı önceliklendir.'),
        findsOneWidget,
      );

      // Select muscle_preservation
      await tester.tap(find.byKey(const ValueKey('onboarding_strategy_muscle_preservation')));
      await tester.pumpAndSettle();
      expect(controller.state.weightLossStrategy, WeightLossStrategy.musclePreservation);

      // FL-08: Switch primaryGoal to buildMuscle -> strategy resets to standard and UI hides selector
      controller.selectPrimaryGoal(FitnessGoalType.buildMuscle);
      await tester.pumpAndSettle();

      expect(controller.state.weightLossStrategy, WeightLossStrategy.standard);
      expect(find.byKey(const ValueKey('onboarding_strategy_muscle_preservation')), findsNothing);
    });

    test('FL-09: Step navigation preservation across Step 4 -> Step 5 -> Step 4 -> Step 6', () {
      final repo = LocalDevelopmentUserOnboardingRepository();
      final controller = OnboardingController(repo, isDevelopmentMode: false);

      controller.updatePersonalInfo(
        displayName: 'Nav User',
        birthYearInput: '1993',
        heightCmInput: '180',
        energyEstimationMethod: EnergyEstimationMethod.weightBased,
        biologicalSex: BiologicalSex.male,
      );
      controller.updateBodyMeasurements(currentWeightKgInput: '82.0');
      controller.selectPrimaryGoal(FitnessGoalType.loseWeight);

      // Configure Step 4
      controller.goToStep(OnboardingStep.activityLevel);
      controller.selectActivityLevel(ActivityLevel.moderatelyActive);
      controller.selectLifestyleActivityLevel(LifestyleActivityLevel.mostlyStanding);
      controller.selectSportsExperienceLevel(SportsExperienceLevel.intermediate);
      controller.setResistanceDaysPerWeek(4);
      controller.setResistanceMinutesPerSession(55);
      controller.setWalkingDaysPerWeek(5);
      controller.setWalkingMinutesPerWalkingDay(30);
      controller.addOtherSport(sportCode: SportCode.swimming);

      // Advance Step 4 -> Step 5
      expect(controller.advanceToNextStepIfValid(), isTrue);
      expect(controller.state.currentStep, OnboardingStep.goalPreferences);

      controller.selectWeightLossStrategy(WeightLossStrategy.musclePreservation);
      controller.updateGoalPreferences(
        targetWeightKgInput: '76.0',
        preferredPace: GoalPace.steady,
      );

      // Navigate back Step 5 -> Step 4
      controller.previousStep();
      expect(controller.state.currentStep, OnboardingStep.activityLevel);
      expect(controller.state.resistanceDaysPerWeek, 4);
      expect(controller.state.resistanceMinutesPerSession, 55);
      expect(controller.state.walkingDaysPerWeek, 5);
      expect(controller.state.walkingMinutesPerWalkingDay, 30);
      expect(controller.state.otherSports.length, 1);
      expect(controller.state.otherSports.first.sportCode, SportCode.swimming);

      // Advance Step 4 -> Step 5 -> Step 6
      expect(controller.advanceToNextStepIfValid(), isTrue);
      expect(controller.state.weightLossStrategy, WeightLossStrategy.musclePreservation);
      expect(controller.advanceToNextStepIfValid(), isTrue);
      expect(controller.state.currentStep, OnboardingStep.summary);
    });

    test('FL-10: RemoteUserOnboardingRepository serializes and deserializes weight_loss_strategy, activity_profile, other_sports, and initial_measurement_id', () {
      const record = OnboardingRecord(
        userProfile: UserProfile(
          displayName: 'Full Payload User',
          birthYear: 1994,
          heightCm: 176.0,
          energyEstimationMethod: EnergyEstimationMethod.weightBased,
          biologicalSex: BiologicalSex.male,
        ),
        bodyMeasurements: BodyMeasurements(
          currentWeightKg: 84.0,
        ),
        fitnessGoalPreferences: FitnessGoalPreferences(
          primaryGoal: FitnessGoalType.loseWeight,
          preferredPace: GoalPace.steady,
          weightLossStrategy: WeightLossStrategy.musclePreservation,
          targetWeightKg: 76.0,
        ),
        activityLevel: ActivityLevel.moderatelyActive,
        activityProfile: StructuredActivityProfile(
          lifestyleActivityLevel: LifestyleActivityLevel.mostlyStanding,
          sportsExperienceLevel: SportsExperienceLevel.intermediate,
          resistanceDaysPerWeek: 4,
          resistanceMinutesPerSession: 60,
          cardioSessionsPerWeek: 0,
          cardioMinutesPerSession: null,
          walkingDaysPerWeek: 5,
          walkingMinutesPerWalkingDay: 40,
          otherSports: [
            ActivitySportEntry(
              sportCode: SportCode.swimming,
              sessionsPerWeek: 2,
              minutesPerSession: 45,
            ),
            ActivitySportEntry(
              sportCode: SportCode.other,
              customLabel: 'Padel',
              sessionsPerWeek: 1,
              minutesPerSession: 90,
            ),
          ],
        ),
        confirmedPersonalizationNotice: true,
        isCompleted: true,
      );

      final payload =
          RemoteUserOnboardingRepository.mapRecordToSubmitRequest(record);

      expect(payload['weight_loss_strategy'], 'muscle_preservation');
      expect(payload['activity_level'], 'moderately_active');

      final activityJson = payload['activity_profile'] as Map<String, dynamic>;
      expect(activityJson['lifestyle_activity_level'], 'mostly_standing');
      expect(activityJson['sports_experience_level'], 'intermediate');
      expect(activityJson['resistance_days_per_week'], 4);
      expect(activityJson['resistance_minutes_per_session'], 60);
      expect(activityJson['cardio_sessions_per_week'], 0);
      expect(activityJson['cardio_minutes_per_session'], isNull);
      expect(activityJson['walking_days_per_week'], 5);
      expect(activityJson['walking_minutes_per_walking_day'], 40);

      final sportsJson = activityJson['other_sports'] as List<dynamic>;
      expect(sportsJson.length, 2);
      expect(sportsJson[0]['sport_code'], 'swimming');
      expect(sportsJson[1]['sport_code'], 'other');
      expect(sportsJson[1]['custom_label'], 'Padel');

      // Now deserialize a full backend ProfileResponse
      final responseJson = {
        'id': '541c5838-e371-4900-81cb-0ee2b2b13536',
        'email': 'full@calori.app',
        'display_name': 'Full Payload User',
        'birth_year': 1994,
        'biological_sex': 'male',
        'preferred_language': 'tr',
        'preferred_theme_palette': 'amber_warm',
        'preferred_theme_mode': 'light',
        'onboarding_completed_at': '2026-11-07T10:00:00Z',
        'initial_measurement_id': 'c5d576e5-7209-5499-9a8d-8e52d85a9881',
        'created_at': '2026-11-07T10:00:00Z',
        'updated_at': '2026-11-07T10:00:00Z',
        'latest_measurement': {
          'id': 'c5d576e5-7209-5499-9a8d-8e52d85a9881',
          'user_id': '541c5838-e371-4900-81cb-0ee2b2b13536',
          'measured_at': '2026-11-07T10:00:00Z',
          'created_at': '2026-11-07T10:00:00Z',
          'origin': 'onboarding_baseline',
          'height_cm': 176.0,
          'weight_kg': 84.0,
        },
        'fitness_goal': {
          'id': '741c5838-e371-4900-81cb-0ee2b2b13538',
          'user_id': '541c5838-e371-4900-81cb-0ee2b2b13536',
          'primary_goal': 'lose_weight',
          'activity_level': 'moderately_active',
          'goal_pace': 'steady',
          'weight_loss_strategy': 'muscle_preservation',
          'target_weight_kg': 76.0,
          'targets_status': 'not_set',
          'use_adaptive_energy_model': true,
          'include_logged_workouts_in_expenditure': false,
          'created_at': '2026-11-07T10:00:00Z',
          'updated_at': '2026-11-07T10:00:00Z',
        },
        'activity_profile': {
          'id': '841c5838-e371-4900-81cb-0ee2b2b13539',
          'user_id': '541c5838-e371-4900-81cb-0ee2b2b13536',
          'lifestyle_activity_level': 'mostly_standing',
          'sports_experience_level': 'intermediate',
          'resistance_days_per_week': 4,
          'resistance_minutes_per_session': 60,
          'cardio_sessions_per_week': 0,
          'cardio_minutes_per_session': null,
          'walking_days_per_week': 5,
          'walking_minutes_per_walking_day': 40,
          'other_sports': [
            {
              'id': '941c5838-e371-4900-81cb-0ee2b2b13540',
              'sport_code': 'swimming',
              'custom_label': null,
              'sessions_per_week': 2,
              'minutes_per_session': 45,
              'created_at': '2026-11-07T10:00:00Z',
              'updated_at': '2026-11-07T10:00:00Z',
            },
            {
              'id': 'a41c5838-e371-4900-81cb-0ee2b2b13541',
              'sport_code': 'other',
              'custom_label': 'Padel',
              'sessions_per_week': 1,
              'minutes_per_session': 90,
              'created_at': '2026-11-07T10:00:00Z',
              'updated_at': '2026-11-07T10:00:00Z',
            },
          ],
          'created_at': '2026-11-07T10:00:00Z',
          'updated_at': '2026-11-07T10:00:00Z',
        },
      };

      final parsed =
          RemoteUserOnboardingRepository.mapProfileResponseToRecord(responseJson);

      expect(parsed.initialMeasurementId, 'c5d576e5-7209-5499-9a8d-8e52d85a9881');
      expect(parsed.fitnessGoalPreferences.weightLossStrategy,
          WeightLossStrategy.musclePreservation);
      expect(parsed.activityProfile.lifestyleActivityLevel,
          LifestyleActivityLevel.mostlyStanding);
      expect(parsed.activityProfile.sportsExperienceLevel,
          SportsExperienceLevel.intermediate);
      expect(parsed.activityProfile.resistanceDaysPerWeek, 4);
      expect(parsed.activityProfile.resistanceMinutesPerSession, 60);
      expect(parsed.activityProfile.cardioSessionsPerWeek, 0);
      expect(parsed.activityProfile.cardioMinutesPerSession, isNull);
      expect(parsed.activityProfile.walkingDaysPerWeek, 5);
      expect(parsed.activityProfile.walkingMinutesPerWalkingDay, 40);
      expect(parsed.activityProfile.otherSports.length, 2);
      expect(parsed.activityProfile.otherSports[0].id,
          '941c5838-e371-4900-81cb-0ee2b2b13540');
      expect(parsed.activityProfile.otherSports[0].sportCode, SportCode.swimming);
      expect(parsed.activityProfile.otherSports[1].sportCode, SportCode.other);
      expect(parsed.activityProfile.otherSports[1].customLabel, 'Padel');
    });

    test('FL-11: Deserializes Pydantic v2 Decimal string fields and nullables in ProfileResponse without TypeError', () {
      // Exact structure returned by FastAPI PUT /api/v1/onboarding when Pydantic serializes Decimal fields as strings
      final liveStyleResponseJson = <String, dynamic>{
        'id': '00b6570c-731a-4d09-ba21-eb06b2770375',
        'email': 'test@calori.app',
        'display_name': 'cemcem',
        'birth_year': 2004,
        'biological_sex': 'male',
        'preferred_language': 'tr',
        'preferred_theme_palette': 'amber_warm',
        'preferred_theme_mode': 'light',
        'initial_measurement_id': 'c78c4015-c03d-51e5-abb2-a39a9ed1aa18',
        'onboarding_completed_at': '2026-11-07T12:04:59.487569Z',
        'created_at': '2026-11-07T11:37:07.826067Z',
        'updated_at': '2026-11-07T12:04:59.487569Z',
        'latest_measurement': <String, dynamic>{
          'id': 'c78c4015-c03d-51e5-abb2-a39a9ed1aa18',
          'user_id': '00b6570c-731a-4d09-ba21-eb06b2770375',
          'measured_at': '2026-11-07T12:05:11.602604Z',
          'created_at': '2026-11-07T12:04:59.487569Z',
          'origin': 'onboarding',
          'height_cm': '175.00',
          'weight_kg': '97.00',
          'waist_cm': null,
          'hip_cm': null,
          'neck_cm': null,
          'body_fat_percentage': null,
          'chest_cm': null,
          'arm_cm': null,
          'thigh_cm': null,
          'notes': null,
        },
        'fitness_goal': <String, dynamic>{
          'id': '3e6a47dd-6dfe-4e32-aa62-836653809f47',
          'user_id': '00b6570c-731a-4d09-ba21-eb06b2770375',
          'primary_goal': 'lose_weight',
          'activity_level': 'moderately_active',
          'goal_pace': 'steady',
          'weight_loss_strategy': 'muscle_preservation',
          'target_weight_kg': '80.00',
          'target_date': null,
          'daily_calorie_target_kcal': null,
          'daily_protein_target_grams': null,
          'daily_carbs_target_grams': null,
          'daily_fat_target_grams': null,
          'daily_water_target_ml': null,
          'targets_status': 'not_set',
          'targets_confirmed_at': null,
          'use_adaptive_energy_model': true,
          'include_logged_workouts_in_expenditure': false,
          'created_at': '2026-11-07T12:04:59.487569Z',
          'updated_at': '2026-11-07T12:05:11.602604Z',
        },
        'activity_profile': <String, dynamic>{
          'id': 'e9e717e7-91e0-4ce5-8ca6-1a7218493e8a',
          'user_id': '00b6570c-731a-4d09-ba21-eb06b2770375',
          'lifestyle_activity_level': 'mostly_sitting',
          'sports_experience_level': 'beginner',
          'resistance_days_per_week': 3,
          'resistance_minutes_per_session': 90,
          'cardio_sessions_per_week': 0,
          'cardio_minutes_per_session': null,
          'walking_days_per_week': 2,
          'walking_minutes_per_walking_day': 30,
          'other_sports': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'cb2c7c65-9ad5-483a-95a5-f03a220cc27d',
              'sport_code': 'football',
              'custom_label': null,
              'sessions_per_week': 1,
              'minutes_per_session': 60,
              'created_at': '2026-11-07T12:04:59.487569Z',
              'updated_at': '2026-11-07T12:04:59.487569Z',
            },
          ],
          'created_at': '2026-11-07T12:04:59.487569Z',
          'updated_at': '2026-11-07T12:05:11.602604Z',
        },
      };

      final parsed = RemoteUserOnboardingRepository.mapProfileResponseToRecord(
        liveStyleResponseJson,
      );

      expect(parsed.isCompleted, isTrue);
      expect(parsed.userProfile.displayName, 'cemcem');
      expect(parsed.userProfile.birthYear, 2004);
      expect(parsed.userProfile.heightCm, 175.0);
      expect(parsed.bodyMeasurements.currentWeightKg, 97.0);
      expect(parsed.bodyMeasurements.waistCm, isNull);
      expect(parsed.bodyMeasurements.hipCm, isNull);
      expect(parsed.bodyMeasurements.neckCm, isNull);
      expect(parsed.bodyMeasurements.bodyFatPercentage, isNull);
      expect(parsed.fitnessGoalPreferences.targetWeightKg, 80.0);
      expect(
        parsed.fitnessGoalPreferences.weightLossStrategy,
        WeightLossStrategy.musclePreservation,
      );
      expect(
        parsed.initialMeasurementId,
        'c78c4015-c03d-51e5-abb2-a39a9ed1aa18',
      );
      expect(parsed.activityProfile.resistanceDaysPerWeek, 3);
      expect(parsed.activityProfile.resistanceMinutesPerSession, 90);
      expect(parsed.activityProfile.cardioSessionsPerWeek, 0);
      expect(parsed.activityProfile.cardioMinutesPerSession, isNull);
      expect(parsed.activityProfile.walkingDaysPerWeek, 2);
      expect(parsed.activityProfile.walkingMinutesPerWalkingDay, 30);
      expect(parsed.activityProfile.otherSports.single.sportCode, SportCode.football);

      // Also verify optional measurement fields when provided as Decimal strings
      final withOptionalDecimalStrings = Map<String, dynamic>.from(liveStyleResponseJson)
        ..['latest_measurement'] = <String, dynamic>{
          ...(liveStyleResponseJson['latest_measurement'] as Map<String, dynamic>),
          'waist_cm': '88.50',
          'hip_cm': '102.25',
          'neck_cm': '40.00',
          'body_fat_percentage': '21.40',
        };
      final parsedWithOptionals =
          RemoteUserOnboardingRepository.mapProfileResponseToRecord(
            withOptionalDecimalStrings,
          );
      expect(parsedWithOptionals.bodyMeasurements.waistCm, 88.5);
      expect(parsedWithOptionals.bodyMeasurements.hipCm, 102.25);
      expect(parsedWithOptionals.bodyMeasurements.neckCm, 40.0);
      expect(parsedWithOptionals.bodyMeasurements.bodyFatPercentage, 21.4);
    });

    test('FL-12: completeOnboarding succeeds with Decimal string response and retry after error adopts server-completed record without duplicate PUT', () async {
      int putCount = 0;
      int getStatusCount = 0;
      int getProfileCount = 0;
      bool failFirstPutWithTimeout = true;

      final serverProfilePayload = <String, dynamic>{
        'id': '00b6570c-731a-4d09-ba21-eb06b2770375',
        'email': 'test@calori.app',
        'display_name': 'cemcem',
        'birth_year': 2004,
        'biological_sex': 'male',
        'preferred_language': 'tr',
        'preferred_theme_palette': 'amber_warm',
        'preferred_theme_mode': 'light',
        'initial_measurement_id': 'c78c4015-c03d-51e5-abb2-a39a9ed1aa18',
        'onboarding_completed_at': '2026-11-07T12:04:59.487569Z',
        'created_at': '2026-11-07T11:37:07.826067Z',
        'updated_at': '2026-11-07T12:04:59.487569Z',
        'latest_measurement': <String, dynamic>{
          'id': 'c78c4015-c03d-51e5-abb2-a39a9ed1aa18',
          'user_id': '00b6570c-731a-4d09-ba21-eb06b2770375',
          'measured_at': '2026-11-07T12:05:11.602604Z',
          'created_at': '2026-11-07T12:04:59.487569Z',
          'origin': 'onboarding',
          'height_cm': '175.00',
          'weight_kg': '97.00',
          'waist_cm': null,
          'hip_cm': null,
          'neck_cm': null,
          'body_fat_percentage': null,
        },
        'fitness_goal': <String, dynamic>{
          'id': '3e6a47dd-6dfe-4e32-aa62-836653809f47',
          'user_id': '00b6570c-731a-4d09-ba21-eb06b2770375',
          'primary_goal': 'lose_weight',
          'activity_level': 'moderately_active',
          'goal_pace': 'steady',
          'weight_loss_strategy': 'muscle_preservation',
          'target_weight_kg': '80.00',
          'target_date': null,
          'targets_status': 'not_set',
          'use_adaptive_energy_model': true,
          'include_logged_workouts_in_expenditure': false,
          'created_at': '2026-11-07T12:04:59.487569Z',
          'updated_at': '2026-11-07T12:05:11.602604Z',
        },
        'activity_profile': <String, dynamic>{
          'id': 'e9e717e7-91e0-4ce5-8ca6-1a7218493e8a',
          'user_id': '00b6570c-731a-4d09-ba21-eb06b2770375',
          'lifestyle_activity_level': 'mostly_sitting',
          'sports_experience_level': 'beginner',
          'resistance_days_per_week': 3,
          'resistance_minutes_per_session': 90,
          'cardio_sessions_per_week': 0,
          'cardio_minutes_per_session': null,
          'walking_days_per_week': 2,
          'walking_minutes_per_walking_day': 30,
          'other_sports': const <Map<String, dynamic>>[],
          'created_at': '2026-11-07T12:04:59.487569Z',
          'updated_at': '2026-11-07T12:05:11.602604Z',
        },
      };

      final mockHttp = MockClient((request) async {
        if (request.method == 'PUT' && request.url.path == '/api/v1/onboarding') {
          putCount++;
          if (failFirstPutWithTimeout) {
            failFirstPutWithTimeout = false;
            throw const CaloriTimeoutException('Simulated post-commit response timeout');
          }
          return http.Response(
            jsonEncode(serverProfilePayload),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (request.method == 'GET' && request.url.path == '/api/v1/onboarding') {
          getStatusCount++;
          return http.Response(
            jsonEncode({
              'is_completed': true,
              'completed_at': '2026-11-07T12:04:59.487569Z',
              'has_profile': true,
              'has_measurements': true,
              'has_fitness_goals': true,
              'has_activity_profile': true,
              'initial_measurement_id': 'c78c4015-c03d-51e5-abb2-a39a9ed1aa18',
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (request.method == 'GET' && request.url.path == '/api/v1/profile') {
          getProfileCount++;
          return http.Response(
            jsonEncode(serverProfilePayload),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('Not Found', 404);
      });

      final client = CaloriApiClient(
        config: const AppEnvironmentConfig(
          apiBaseUrl: 'http://127.0.0.1:8000',
        ),
        httpClient: mockHttp,
        tokenProvider: () async => 'jwt-token',
      );
      final repo = RemoteUserOnboardingRepository(client);
      final controller = OnboardingController(repo, isDevelopmentMode: false);

      controller.updatePersonalInfo(
        displayName: 'cemcem',
        birthYearInput: '2004',
        heightCmInput: '175',
        energyEstimationMethod: EnergyEstimationMethod.weightBased,
        biologicalSex: BiologicalSex.male,
      );
      controller.updateBodyMeasurements(currentWeightKgInput: '97');
      controller.selectPrimaryGoal(FitnessGoalType.loseWeight);
      controller.selectActivityLevel(ActivityLevel.moderatelyActive);
      controller.updateGoalPreferences(
        targetWeightKgInput: '80',
        preferredPace: GoalPace.steady,
        weightLossStrategy: WeightLossStrategy.musclePreservation,
      );
      controller.setPersonalizationNoticeConfirmed(true);

      // 1st attempt: server commits, client experiences response timeout
      final attempt1 = await controller.completeOnboarding();
      expect(attempt1, isNull);
      expect(putCount, 1);
      expect(controller.state.submissionError, isNotNull);

      // 2nd attempt (retry): checks remote onboarding status first, sees is_completed=true,
      // loads profile with Decimal strings, and completes WITHOUT sending a second PUT!
      final attempt2 = await controller.completeOnboarding();
      expect(attempt2, isNotNull);
      expect(putCount, 1); // No duplicate PUT sent!
      expect(getStatusCount, 1);
      expect(getProfileCount, 1);
      expect(controller.state.isOnboardingComplete, isTrue);
      expect(attempt2!.userProfile.heightCm, 175.0);
      expect(attempt2.bodyMeasurements.currentWeightKg, 97.0);
      expect(attempt2.fitnessGoalPreferences.targetWeightKg, 80.0);
    });

    test('FL-13: Analytics, Nutrition, and Workout DTOs safely parse Decimal strings and numbers', () {
      expect(parseNullableDouble('175.00'), 175.0);
      expect(parseNullableDouble(175.0), 175.0);
      expect(parseNullableDouble(null), isNull);
      expect(parseNullableDouble(''), isNull);
      expect(parseNullableInt('90'), 90);
      expect(parseNullableInt('90.00'), 90);
      expect(parseNullableInt(90), 90);
      expect(parseNullableInt(null), isNull);

      final weightDto = WeightMeasurementDto.fromJson(const {
        'id': 'w1',
        'log_date': '2026-11-07',
        'measured_at': '2026-11-07T12:05:11Z',
        'weight_kg': '97.00',
        'body_fat_percentage': '21.50',
        'source': 'onboarding',
      });
      expect(weightDto.weightKg, 97.0);
      expect(weightDto.bodyFatPercentage, 21.5);

      final estimateDto = EnergyEstimateDto.fromJson(const {
        'id': 'e1',
        'user_id': 'u1',
        'estimate_date': '2026-11-07',
        'bmr_kcal': 1950,
        'activity_tdee_kcal': 2500,
        'workout_expenditure_kcal': 0,
        'effective_tdee_kcal': 2500,
        'confidence_level': 'low',
        'calculation_method_version': 'v1.0',
        'evidence': {
          'period_start_date': '2026-10-08',
          'period_end_date': '2026-11-07',
          'observed_days': 1,
          'logged_nutrition_days': 0,
          'weight_measurements_count': 1,
          'average_confirmed_intake_kcal': '0.00',
          'smoothed_weight_change_kg': '0.00',
          'data_completeness_ratio': '0.0333',
          'missing_activity_data_detected': false,
        },
        'calibration_status': {
          'initial_calibration_days_required': 30,
          'observed_days': 1,
          'logged_nutrition_days': 0,
          'weight_measurement_count': 1,
          'is_calibration_complete': false,
          'data_completeness_ratio': '0.0333',
          'missing_activity_data_detected': false,
          'status': 'calibrating',
        },
      });
      expect(estimateDto.evidence!.dataCompletenessRatio, closeTo(0.0333, 0.0001));
      expect(estimateDto.calibrationStatus.dataCompletenessRatio, closeTo(0.0333, 0.0001));

      final nutritionDto = DailyNutritionSummaryDto.fromJson(const {
        'log_date': '2026-11-07',
        'total_calories_kcal': '1850.50',
        'total_protein_grams': '140.25',
        'total_carbs_grams': '180.00',
        'total_fat_grams': '60.00',
        'total_fiber_grams': null,
        'meal_count': 3,
        'categories_with_entries_count': 3,
        'breakdown_by_meal_type': <String, dynamic>{},
        'water_intake_ml': 2000,
      });
      expect(nutritionDto.totalCaloriesKcal, 1850.5);
      expect(nutritionDto.totalProteinGrams, 140.25);
      expect(nutritionDto.totalFiberGrams, isNull);

      final workoutSetDto = WorkoutSetDto.fromJson(const {
        'id': 's1',
        'set_number': 1,
        'weight_kg': '82.50',
        'reps': 8,
        'rpe': '8.5',
        'volume_kg': '660.00',
        'estimated_1rm_kg': '101.50',
      });
      expect(workoutSetDto.weightKg, 82.5);
      expect(workoutSetDto.rpe, 8.5);
      expect(workoutSetDto.volumeKg, 660.0);
      expect(workoutSetDto.estimated1rmKg, 101.5);
    });

    testWidgets('FL-14: Sign-out and re-login with completed account (00b6570c-731a-4d09-ba21-eb06b2770375) skips OnboardingFlowScreen and preserves 175.0 cm and 97.0 kg on ProfileScreen',
        (WidgetTester tester) async {
      const testUser = AuthSessionUser(
        id: '00b6570c-731a-4d09-ba21-eb06b2770375',
        email: 'cemokemi@gmail.com',
        isDevelopmentMockUser: false,
      );

      final fakeAuthRepo = _ControllableTestAuthRepository(initialUser: testUser);

      final mockHttp = MockClient((request) async {
        if (request.method == 'GET' && request.url.path == '/api/v1/onboarding') {
          return http.Response(
            jsonEncode({
              'is_completed': true,
              'completed_at': '2026-11-07T12:04:59.487569Z',
              'has_profile': true,
              'has_measurements': true,
              'has_fitness_goals': true,
              'has_activity_profile': true,
              'initial_measurement_id': 'c78c4015-c03d-51e5-abb2-a39a9ed1aa18',
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (request.method == 'GET' && request.url.path == '/api/v1/profile') {
          return http.Response(
            jsonEncode({
              'id': '00b6570c-731a-4d09-ba21-eb06b2770375',
              'email': 'cemokemi@gmail.com',
              'display_name': 'cemcem',
              'birth_year': 2004,
              'biological_sex': 'male',
              'preferred_language': 'tr',
              'preferred_theme_palette': 'amber_warm',
              'preferred_theme_mode': 'light',
              'initial_measurement_id': 'c78c4015-c03d-51e5-abb2-a39a9ed1aa18',
              'onboarding_completed_at': '2026-11-07T12:04:59.487569Z',
              'created_at': '2026-11-07T11:37:07.826067Z',
              'updated_at': '2026-11-07T12:04:59.487569Z',
              'latest_measurement': {
                'id': 'c78c4015-c03d-51e5-abb2-a39a9ed1aa18',
                'user_id': '00b6570c-731a-4d09-ba21-eb06b2770375',
                'measured_at': '2026-11-07T12:05:11.602604Z',
                'created_at': '2026-11-07T12:04:59.487569Z',
                'origin': 'onboarding',
                'height_cm': '175.00',
                'weight_kg': '97.00',
              },
              'fitness_goal': {
                'id': '3e6a47dd-6dfe-4e32-aa62-836653809f47',
                'user_id': '00b6570c-731a-4d09-ba21-eb06b2770375',
                'primary_goal': 'lose_weight',
                'activity_level': 'moderately_active',
                'goal_pace': 'steady',
                'weight_loss_strategy': 'muscle_preservation',
                'target_weight_kg': '80.00',
                'targets_status': 'not_set',
                'use_adaptive_energy_model': true,
                'include_logged_workouts_in_expenditure': false,
                'created_at': '2026-11-07T12:04:59.487569Z',
                'updated_at': '2026-11-07T12:05:11.602604Z',
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('[]', 200, headers: {'content-type': 'application/json'});
      });

      final apiClient = CaloriApiClient(
        config: const AppEnvironmentConfig(apiBaseUrl: 'http://127.0.0.1:8000'),
        httpClient: mockHttp,
        tokenProvider: () async => fakeAuthRepo.currentUser != null ? 'valid-jwt' : null,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            caloriDevelopmentModeProvider.overrideWithValue(false),
            authRepositoryProvider.overrideWithValue(fakeAuthRepo),
            userOnboardingRepositoryProvider.overrideWith(
              (ref) {
                ref.watch(authControllerProvider.select((s) => s.currentUser?.id));
                return RemoteUserOnboardingRepository(apiClient);
              },
            ),
          ],
          child: MaterialApp(
            locale: const Locale('tr'),
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: const [Locale('tr'), Locale('en')],
            routes: AppRouter.routes,
            initialRoute: AppRouter.initialRoute,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Initial session restore: AppShellScreen opens directly, NOT OnboardingFlowScreen
      expect(find.byType(AppShellScreen), findsOneWidget);
      expect(find.byType(OnboardingFlowScreen), findsNothing);

      // Navigate to Profile tab and verify 175.0 cm and 97.0 kg and no sample title
      await tester.tap(find.text('Profil'));
      await tester.pumpAndSettle();
      expect(find.text('cemcem'), findsOneWidget);
      expect(find.textContaining('Alex Mercer'), findsNothing);
      expect(find.text('175.0 cm'), findsWidgets);
      expect(find.text('97.0 kg'), findsWidgets);

      // 2. Sign out from Profile screen
      final element = tester.element(find.byType(AuthEntryGateScreen));
      final container = ProviderScope.containerOf(element);
      await container.read(onboardingControllerProvider.notifier).clearOnboardingState();
      await container.read(authControllerProvider.notifier).signOut();
      await tester.pumpAndSettle();

      expect(find.byType(WelcomeScreen), findsOneWidget);
      expect(find.byType(AppShellScreen), findsNothing);

      // 3. Re-login with the same account
      await container.read(authControllerProvider.notifier).signIn(
            email: 'cemokemi@gmail.com',
            password: 'ValidPassword123',
          );
      await tester.pumpAndSettle();

      // Onboarding does NOT reopen; AppShellScreen opens and Profile preserves 175.0 cm and 97.0 kg
      expect(find.byType(OnboardingFlowScreen), findsNothing);
      expect(find.byType(AppShellScreen), findsOneWidget);

      await tester.tap(find.text('Profil'));
      await tester.pumpAndSettle();
      expect(find.text('cemcem'), findsOneWidget);
      expect(find.text('175.0 cm'), findsWidgets);
      expect(find.text('97.0 kg'), findsWidgets);
      expect(find.text('80.0 kg'), findsWidgets);
    });
  });
}

class _ControllableTestAuthRepository implements AuthRepository {
  _ControllableTestAuthRepository({AuthSessionUser? initialUser})
      : _currentUser = initialUser;

  AuthSessionUser? _currentUser;
  final StreamController<AuthSessionUser?> _controller =
      StreamController<AuthSessionUser?>.broadcast();

  @override
  AuthSessionUser? get currentUser => _currentUser;

  @override
  Stream<AuthSessionUser?> get authStateChanges => _controller.stream;

  @override
  Future<AuthSessionUser?> restoreSession() async => _currentUser;

  @override
  Future<String?> getAccessToken() async =>
      _currentUser != null ? 'test-jwt' : null;

  @override
  Future<AuthResult> signIn({
    required String email,
    required String password,
  }) async {
    _currentUser = AuthSessionUser(
      id: '00b6570c-731a-4d09-ba21-eb06b2770375',
      email: email,
      isDevelopmentMockUser: false,
    );
    _controller.add(_currentUser);
    return AuthResult.authenticated(_currentUser!);
  }

  @override
  Future<AuthResult> signUp({
    required String email,
    required String password,
  }) async {
    return signIn(email: email, password: password);
  }

  @override
  Future<AuthResult> resetPassword({required String email}) async {
    return AuthResult.passwordResetSent();
  }

  @override
  Future<void> signOut() async {
    _currentUser = null;
    _controller.add(null);
  }
}
