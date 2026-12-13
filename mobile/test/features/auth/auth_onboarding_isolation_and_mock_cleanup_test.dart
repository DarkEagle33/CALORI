import 'dart:async';
import 'dart:convert';

import 'package:calori_mobile/app/app_shell_screen.dart';
import 'package:calori_mobile/app/calori_app.dart';
import 'package:calori_mobile/core/config/app_config.dart';
import 'package:calori_mobile/core/config/app_environment_config.dart';
import 'package:calori_mobile/core/network/api_exceptions.dart';
import 'package:calori_mobile/core/network/network_providers.dart';
import 'package:calori_mobile/features/analytics/analytics_screen.dart';
import 'package:calori_mobile/features/analytics/application/analytics_controller.dart';
import 'package:calori_mobile/features/auth/application/auth_controller.dart';
import 'package:calori_mobile/features/auth/domain/auth_models.dart';
import 'package:calori_mobile/features/auth/domain/auth_repository.dart';
import 'package:calori_mobile/features/auth/presentation/welcome_screen.dart';
import 'package:calori_mobile/features/nutrition/application/nutrition_controller.dart';
import 'package:calori_mobile/features/nutrition/domain/nutrition_models.dart';
import 'package:calori_mobile/features/nutrition/nutrition_screen.dart';
import 'package:calori_mobile/features/onboarding/application/onboarding_controller.dart';
import 'package:calori_mobile/features/onboarding/presentation/onboarding_flow_screen.dart';
import 'package:calori_mobile/features/workout/application/workout_controller.dart';
import 'package:calori_mobile/features/workout/workout_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestAuthRepository implements AuthRepository {
  _TestAuthRepository({
    AuthSessionUser? initialUser,
  }) : _currentUser = initialUser;

  AuthSessionUser? _currentUser;
  final StreamController<AuthSessionUser?> _streamController =
      StreamController<AuthSessionUser?>.broadcast();

  final Map<String, AuthSessionUser> registeredUsersByEmail = {
    'account.a@calori.app': const AuthSessionUser(
      id: '541c5838-e371-4900-81cb-0ee2b2b13536',
      email: 'account.a@calori.app',
      isDevelopmentMockUser: false,
    ),
    'account.b@calori.app': const AuthSessionUser(
      id: '00b6570c-731a-4d09-ba21-eb06b2770375',
      email: 'account.b@calori.app',
      isDevelopmentMockUser: false,
    ),
  };

  @override
  AuthSessionUser? get currentUser => _currentUser;

  @override
  Stream<AuthSessionUser?> get authStateChanges => _streamController.stream;

  @override
  Future<String?> getAccessToken() async {
    if (_currentUser == null) return null;
    return 'jwt-for-${_currentUser!.id}';
  }

  @override
  Future<AuthSessionUser?> restoreSession() async {
    return _currentUser;
  }

  @override
  Future<AuthResult> signIn({
    required String email,
    required String password,
  }) async {
    final normalized = email.trim().toLowerCase();
    final user = registeredUsersByEmail[normalized] ??
        AuthSessionUser(
          id: 'user-$normalized',
          email: normalized,
          isDevelopmentMockUser: false,
        );
    _currentUser = user;
    _streamController.add(user);
    return AuthResult.authenticated(user);
  }

  @override
  Future<AuthResult> signUp({
    required String email,
    required String password,
  }) async {
    final normalized = email.trim().toLowerCase();
    final user = registeredUsersByEmail[normalized] ??
        AuthSessionUser(
          id: 'user-$normalized',
          email: normalized,
          isDevelopmentMockUser: false,
        );
    _currentUser = user;
    _streamController.add(user);
    return AuthResult.authenticated(user);
  }

  @override
  Future<void> signOut() async {
    _currentUser = null;
    _streamController.add(null);
  }

  @override
  Future<AuthResult> resetPassword({required String email}) async {
    return AuthResult.passwordResetSent();
  }

  void dispose() {
    _streamController.close();
  }
}

Map<String, dynamic> _completedProfilePayload({
  required String userId,
  required String email,
  required String displayName,
  required double weightKg,
}) {
  return {
    'id': userId,
    'email': email,
    'display_name': displayName,
    'birth_year': 1994,
    'biological_sex': 'male',
    'preferred_language': 'tr',
    'preferred_theme_palette': 'amber_warm',
    'preferred_theme_mode': 'light',
    'onboarding_completed_at': '2026-11-07T10:00:00Z',
    'initial_measurement_id': '11111111-1111-4111-8111-111111111111',
    'created_at': '2026-11-07T09:00:00Z',
    'updated_at': '2026-11-07T10:00:00Z',
    'latest_measurement': {
      'id': '11111111-1111-4111-8111-111111111111',
      'user_id': userId,
      'measured_at': '2026-11-07T10:00:00Z',
      'created_at': '2026-11-07T10:00:00Z',
      'height_cm': 180.0,
      'weight_kg': weightKg,
      'origin': 'onboarding',
    },
    'fitness_goal': {
      'id': '22222222-2222-4222-8222-222222222222',
      'user_id': userId,
      'primary_goal': 'lose_weight',
      'weight_loss_strategy': 'standard',
      'activity_level': 'moderately_active',
      'goal_pace': 'steady',
      'target_weight_kg': 72.0,
      'targets_status': 'not_set',
      'use_adaptive_energy_model': true,
      'include_logged_workouts_in_expenditure': false,
      'created_at': '2026-11-07T10:00:00Z',
      'updated_at': '2026-11-07T10:00:00Z',
    },
    'activity_profile': {
      'user_id': userId,
      'lifestyle_activity_level': 'mostly_sitting',
      'sports_experience_level': 'intermediate',
      'resistance_days_per_week': 3,
      'resistance_minutes_per_session': 45,
      'cardio_sessions_per_week': 2,
      'cardio_minutes_per_session': 30,
      'walking_days_per_week': 5,
      'walking_minutes_per_walking_day': 30,
      'other_sports': const <Map<String, dynamic>>[],
    },
  };
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('BUG-01..BUG-07 Critical Auth, Onboarding Routing & Data Isolation Suite', () {
    testWidgets(
      '1. Yeni kullanıcı giriş yaptığında (is_completed=false, 0 rows) OnboardingFlowScreen açılır',
      (WidgetTester tester) async {
        final authRepo = _TestAuthRepository();
        addTearDown(authRepo.dispose);

        final mockHttp = MockClient((request) async {
          if (request.url.path == '/api/v1/onboarding') {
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
          }
          return http.Response('Not Found', 404);
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              caloriDevelopmentModeProvider.overrideWithValue(false),
              authRepositoryProvider.overrideWithValue(authRepo),
              httpClientProvider.overrideWithValue(mockHttp),
              appEnvironmentConfigProvider.overrideWithValue(
                const AppEnvironmentConfig(apiBaseUrl: 'http://127.0.0.1:8000'),
              ),
            ],
            child: const CaloriApp(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(WelcomeScreen), findsOneWidget);

        await tester.tap(find.byKey(const Key('welcome_login_button')));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('login_email_field')),
          'account.b@calori.app',
        );
        await tester.enterText(
          find.byKey(const Key('login_password_field')),
          'Password123',
        );
        await tester.tap(find.byKey(const Key('login_submit_button')));
        await tester.pumpAndSettle();

        expect(find.byType(OnboardingFlowScreen), findsOneWidget);
        expect(find.byType(AppShellScreen), findsNothing);
      },
    );

    testWidgets(
      '2. Onboarding tamamlanmış kullanıcı (is_completed=true) AppShellScreen ekranına yönlendirilir',
      (WidgetTester tester) async {
        final authRepo = _TestAuthRepository();
        addTearDown(authRepo.dispose);

        final mockHttp = MockClient((request) async {
          if (request.url.path == '/api/v1/onboarding') {
            return http.Response(
              jsonEncode({
                'is_completed': true,
                'completed_at': '2026-11-07T10:00:00Z',
                'has_profile': true,
                'has_measurements': true,
                'has_fitness_goals': true,
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.url.path == '/api/v1/profile') {
            return http.Response(
              jsonEncode(
                _completedProfilePayload(
                  userId: '541c5838-e371-4900-81cb-0ee2b2b13536',
                  email: 'account.a@calori.app',
                  displayName: 'Completed User A',
                  weightKg: 78.5,
                ),
              ),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('Not Found', 404);
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              caloriDevelopmentModeProvider.overrideWithValue(false),
              authRepositoryProvider.overrideWithValue(authRepo),
              httpClientProvider.overrideWithValue(mockHttp),
              appEnvironmentConfigProvider.overrideWithValue(
                const AppEnvironmentConfig(apiBaseUrl: 'http://127.0.0.1:8000'),
              ),
            ],
            child: const CaloriApp(),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('welcome_login_button')));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('login_email_field')),
          'account.a@calori.app',
        );
        await tester.enterText(
          find.byKey(const Key('login_password_field')),
          'Password123',
        );
        await tester.tap(find.byKey(const Key('login_submit_button')));
        await tester.pumpAndSettle();

        expect(find.byType(AppShellScreen), findsOneWidget);
        expect(find.byType(OnboardingFlowScreen), findsNothing);
      },
    );

    testWidgets(
      '3. user_profiles satırı var ama onboarding_completed_at=null (has_profile=true, is_completed=false) ise OnboardingFlowScreen açılır',
      (WidgetTester tester) async {
        final authRepo = _TestAuthRepository();
        addTearDown(authRepo.dispose);

        final mockHttp = MockClient((request) async {
          if (request.url.path == '/api/v1/onboarding') {
            return http.Response(
              jsonEncode({
                'is_completed': false,
                'completed_at': null,
                'has_profile': true,
                'has_measurements': false,
                'has_fitness_goals': false,
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('Not Found', 404);
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              caloriDevelopmentModeProvider.overrideWithValue(false),
              authRepositoryProvider.overrideWithValue(authRepo),
              httpClientProvider.overrideWithValue(mockHttp),
              appEnvironmentConfigProvider.overrideWithValue(
                const AppEnvironmentConfig(apiBaseUrl: 'http://127.0.0.1:8000'),
              ),
            ],
            child: const CaloriApp(),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('welcome_login_button')));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('login_email_field')),
          'account.a@calori.app',
        );
        await tester.enterText(
          find.byKey(const Key('login_password_field')),
          'Password123',
        );
        await tester.tap(find.byKey(const Key('login_submit_button')));
        await tester.pumpAndSettle();

        expect(find.byType(OnboardingFlowScreen), findsOneWidget);
        expect(find.byType(AppShellScreen), findsNothing);
      },
    );

    testWidgets(
      '4. Hesap A çıkış yaptıktan sonra Hesap B Hesap A onboarding kaydını göremez ve yanlışlıkla shell açılmaz',
      (WidgetTester tester) async {
        final authRepo = _TestAuthRepository();
        addTearDown(authRepo.dispose);

        final mockHttp = MockClient((request) async {
          final authHeader = request.headers['authorization'] ?? '';
          final isUserA =
              authHeader.contains('541c5838-e371-4900-81cb-0ee2b2b13536');

          if (request.url.path == '/api/v1/onboarding') {
            if (isUserA) {
              return http.Response(
                jsonEncode({
                  'is_completed': true,
                  'completed_at': '2026-11-07T10:00:00Z',
                  'has_profile': true,
                  'has_measurements': true,
                  'has_fitness_goals': true,
                }),
                200,
                headers: {'content-type': 'application/json'},
              );
            } else {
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
            }
          }
          if (request.url.path == '/api/v1/profile' && isUserA) {
            return http.Response(
              jsonEncode(
                _completedProfilePayload(
                  userId: '541c5838-e371-4900-81cb-0ee2b2b13536',
                  email: 'account.a@calori.app',
                  displayName: 'Account A User',
                  weightKg: 81.0,
                ),
              ),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('Not Found', 404);
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              caloriDevelopmentModeProvider.overrideWithValue(false),
              authRepositoryProvider.overrideWithValue(authRepo),
              httpClientProvider.overrideWithValue(mockHttp),
              appEnvironmentConfigProvider.overrideWithValue(
                const AppEnvironmentConfig(apiBaseUrl: 'http://127.0.0.1:8000'),
              ),
            ],
            child: const CaloriApp(),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Account A logs in -> opens AppShellScreen with 'Account A User'
        await tester.tap(find.byKey(const Key('welcome_login_button')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('login_email_field')),
          'account.a@calori.app',
        );
        await tester.enterText(
          find.byKey(const Key('login_password_field')),
          'Password123',
        );
        await tester.tap(find.byKey(const Key('login_submit_button')));
        await tester.pumpAndSettle();

        expect(find.byType(AppShellScreen), findsOneWidget);

        // Navigate to Profile tab and sign out
        await tester.tap(find.text('Profile'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Account A User'), findsOneWidget);

        final profileScrollable = find.byType(Scrollable).first;
        await tester.scrollUntilVisible(
          find.byKey(const Key('profile_sign_out_button')),
          200,
          scrollable: profileScrollable,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('profile_sign_out_button')));
        await tester.pumpAndSettle();

        expect(find.byType(WelcomeScreen), findsOneWidget);

        // 2. Account B logs in -> must NOT see Account A's completed record and must open OnboardingFlowScreen
        await tester.tap(find.byKey(const Key('welcome_login_button')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('login_email_field')),
          'account.b@calori.app',
        );
        await tester.enterText(
          find.byKey(const Key('login_password_field')),
          'Password123',
        );
        await tester.tap(find.byKey(const Key('login_submit_button')));
        await tester.pumpAndSettle();

        final element = tester.element(find.byType(CaloriApp));
        final container = ProviderScope.containerOf(element);
        expect(
          container.read(onboardingControllerProvider).completedRecord,
          isNull,
        );
        expect(
          container.read(onboardingControllerProvider).isOnboardingComplete,
          isFalse,
        );
        expect(find.byType(OnboardingFlowScreen), findsOneWidget);
        expect(find.byType(AppShellScreen), findsNothing);
      },
    );

    test(
      '5. Hesap A ve Hesap B arasında Nutrition, Workout ve Analytics repository verileri tamamen izoledir',
      () async {
        final authRepo = _TestAuthRepository(
          initialUser: const AuthSessionUser(
            id: '541c5838-e371-4900-81cb-0ee2b2b13536',
            email: 'account.a@calori.app',
            isDevelopmentMockUser: false,
          ),
        );
        addTearDown(authRepo.dispose);

        final userWater = <String, int>{};
        final userMeals = <String, List<Map<String, dynamic>>>{};
        final userWeight = <String, List<Map<String, dynamic>>>{};

        final mockHttp = MockClient((request) async {
          final authHeader = request.headers['authorization'] ?? '';
          final isUserA = authHeader.contains('541c5838');
          final userKey = isUserA ? 'userA' : 'userB';

          if (request.url.path.startsWith('/api/v1/nutrition/hydration/')) {
            if (request.method == 'PUT') {
              final body = jsonDecode(request.body) as Map<String, dynamic>;
              userWater[userKey] = body['water_ml'] as int? ?? 0;
              return http.Response(
                jsonEncode({
                  'log_date': '2026-04-06',
                  'water_ml': userWater[userKey]!,
                }),
                200,
                headers: {'content-type': 'application/json'},
              );
            }
          }

          if (request.url.path == '/api/v1/profile/measurements' &&
              request.method == 'POST') {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            final list = userWeight.putIfAbsent(userKey, () => []);
            final item = {
              'id': 'wm_${list.length + 1}',
              'user_id': userKey,
              'log_date': '2026-04-06',
              'measured_at': '2026-04-06T08:00:00Z',
              'weight_kg': (body['weight_kg'] as num).toDouble(),
              'notes': body['notes'],
            };
            list.add(item);
            return http.Response(
              jsonEncode(item),
              201,
              headers: {'content-type': 'application/json'},
            );
          }

          if (request.url.path == '/api/v1/analytics/weight' &&
              request.method == 'GET') {
            final list = userWeight[userKey] ?? [];
            return http.Response(
              jsonEncode({'measurements': list}),
              200,
              headers: {'content-type': 'application/json'},
            );
          }

          if (request.url.path == '/api/v1/nutrition/meals' &&
              request.method == 'POST') {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            final list = userMeals.putIfAbsent(userKey, () => []);
            list.add({
              'id': 'meal_${list.length + 1}',
              'nutrition_day_id': 'day_1',
              'user_id': userKey,
              'meal_type': body['meal_type'],
              'source': 'catalog',
              'food_name_en_snapshot': body['food_name_en'] ?? 'Apple',
              'food_name_tr_snapshot': body['food_name_tr'] ?? 'Elma',
              'portion_grams': (body['portion_grams'] as num).toDouble(),
              'calories_kcal_snapshot': 78.0,
              'protein_grams_snapshot': 0.45,
              'carbs_grams_snapshot': 21.0,
              'fat_grams_snapshot': 0.3,
              'logged_at': '2026-04-06T12:00:00Z',
            });
            return http.Response(
              jsonEncode(list.last),
              201,
              headers: {'content-type': 'application/json'},
            );
          }

          if (request.url.path.startsWith('/api/v1/nutrition/summary/')) {
            final meals = userMeals[userKey] ?? [];
            final water = userWater[userKey] ?? 0;
            return http.Response(
              jsonEncode({
                'log_date': '2026-04-06',
                'logging_status': meals.isNotEmpty ? 'partial' : 'no_records',
                'total_calories_kcal': meals.isNotEmpty ? 78.0 : 0.0,
                'total_protein_grams': meals.isNotEmpty ? 0.45 : 0.0,
                'total_carbs_grams': meals.isNotEmpty ? 21.0 : 0.0,
                'total_fat_grams': meals.isNotEmpty ? 0.3 : 0.0,
                'meal_count': meals.length,
                'categories_with_entries_count': meals.isNotEmpty ? 1 : 0,
                'breakdown_by_meal_type': {
                  'snacks': {
                    'meal_type': 'snacks',
                    'item_count': meals.length,
                    'calories_kcal': meals.isNotEmpty ? 78.0 : 0.0,
                    'protein_grams': meals.isNotEmpty ? 0.45 : 0.0,
                    'carbs_grams': meals.isNotEmpty ? 21.0 : 0.0,
                    'fat_grams': meals.isNotEmpty ? 0.3 : 0.0,
                    'items': meals,
                  },
                },
                'water_intake_ml': water,
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }

          return http.Response(
            jsonEncode({
              'is_completed': true,
              'completed_at': '2026-11-07T10:00:00Z',
              'has_profile': true,
              'has_measurements': true,
              'has_fitness_goals': true,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        });

        final container = ProviderContainer(
          overrides: [
            caloriDevelopmentModeProvider.overrideWithValue(false),
            authRepositoryProvider.overrideWithValue(authRepo),
            httpClientProvider.overrideWithValue(mockHttp),
            appEnvironmentConfigProvider.overrideWithValue(
              const AppEnvironmentConfig(apiBaseUrl: 'http://127.0.0.1:8000'),
            ),
          ],
        );
        addTearDown(container.dispose);
        await container.read(authControllerProvider.notifier).restoreSession();

        // Account A logs water, food, weight, and starts a workout
        final nutritionControllerA =
            container.read(nutritionControllerProvider.notifier);
        await nutritionControllerA.addWater250Ml();
        await nutritionControllerA.addFoodToMeal(
          food: const Food(
            id: 'f1',
            nameEn: 'Apple',
            nameTr: 'Elma',
            nutritionPer100g: MacronutrientValues(
              caloriesKcal: 52,
              proteinGrams: 0.3,
              carbsGrams: 14,
              fatGrams: 0.2,
            ),
            defaultServing: FoodServing(
              labelEn: '1 medium',
              labelTr: '1 orta',
              grams: 150,
            ),
          ),
          portionGrams: 150,
          category: MealCategory.snacks,
        );
        container
            .read(workoutControllerProvider.notifier)
            .startOrResumeWorkoutSession();
        await container
            .read(analyticsControllerProvider.notifier)
            .addWeightMeasurement(dateKey: '2026-04-06', weightKg: 83.4);

        expect(
          container.read(nutritionControllerProvider).dailySummary.waterIntakeMl,
          250,
        );
        expect(
          container.read(workoutControllerProvider).activeSession,
          isNotNull,
        );
        expect(
          container
              .read(analyticsControllerProvider)
              .weightHistory
              .measurements
              .length,
          1,
        );

        // Account A signs out, Account B signs in
        await container.read(authControllerProvider.notifier).signOut();
        await container.read(authControllerProvider.notifier).signIn(
              email: 'account.b@calori.app',
              password: 'Password123',
            );

        // Account B must have completely clean/isolated repositories
        expect(
          container.read(nutritionControllerProvider).dailySummary.waterIntakeMl,
          0,
        );
        expect(
          container
              .read(nutritionControllerProvider)
              .dailySummary
              .categoriesWithEntriesCount,
          0,
        );
        expect(
          container.read(workoutControllerProvider).activeSession,
          isNull,
        );
        expect(
          container.read(workoutControllerProvider).completedSessions,
          isEmpty,
        );
        expect(
          container
              .read(analyticsControllerProvider)
              .weightHistory
              .measurements,
          isEmpty,
        );
      },
    );

    testWidgets(
      '6. Sign-out işlemi CaloriUnauthenticatedRepositoryAccessException fırlatmaz (hem /shell rotasında hem de merkezi kapıda)',
      (WidgetTester tester) async {
        final authRepo = _TestAuthRepository();
        addTearDown(authRepo.dispose);

        final mockHttp = MockClient((request) async {
          if (request.url.path == '/api/v1/onboarding') {
            return http.Response(
              jsonEncode({
                'is_completed': true,
                'completed_at': '2026-11-07T10:00:00Z',
                'has_profile': true,
                'has_measurements': true,
                'has_fitness_goals': true,
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.url.path == '/api/v1/profile') {
            return http.Response(
              jsonEncode(
                _completedProfilePayload(
                  userId: '541c5838-e371-4900-81cb-0ee2b2b13536',
                  email: 'account.a@calori.app',
                  displayName: 'Safe SignOut User',
                  weightKg: 76.0,
                ),
              ),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('Not Found', 404);
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              caloriDevelopmentModeProvider.overrideWithValue(false),
              authRepositoryProvider.overrideWithValue(authRepo),
              httpClientProvider.overrideWithValue(mockHttp),
              appEnvironmentConfigProvider.overrideWithValue(
                const AppEnvironmentConfig(apiBaseUrl: 'http://127.0.0.1:8000'),
              ),
            ],
            child: const CaloriApp(),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('welcome_login_button')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('login_email_field')),
          'account.a@calori.app',
        );
        await tester.enterText(
          find.byKey(const Key('login_password_field')),
          'Password123',
        );
        await tester.tap(find.byKey(const Key('login_submit_button')));
        await tester.pumpAndSettle();

        // Visit all tabs in AppShellScreen so IndexedStack children are active
        await tester.tap(find.text('Nutrition'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Workout'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Analytics'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Profile'));
        await tester.pumpAndSettle();

        final profileScrollable = find.byType(Scrollable).first;
        await tester.scrollUntilVisible(
          find.byKey(const Key('profile_sign_out_button')),
          200,
          scrollable: profileScrollable,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('profile_sign_out_button')));
        await tester.pumpAndSettle();

        // Must not throw any uncaught exception during frame rebuilds
        expect(tester.takeException(), isNull);
        expect(find.byType(WelcomeScreen), findsOneWidget);
      },
    );

    testWidgets(
      '7. Production mode (CALORI_DEVELOPMENT_MODE=false) altında HomeScreen sahte/mock sayılar (1480/2150, 118/155g, 1.8/2.5 L, 7,840) göstermez',
      (WidgetTester tester) async {
        final authRepo = _TestAuthRepository(
          initialUser: const AuthSessionUser(
            id: '541c5838-e371-4900-81cb-0ee2b2b13536',
            email: 'account.a@calori.app',
            isDevelopmentMockUser: false,
          ),
        );
        addTearDown(authRepo.dispose);

        final mockHttp = MockClient((request) async {
          if (request.url.path == '/api/v1/onboarding') {
            return http.Response(
              jsonEncode({
                'is_completed': true,
                'completed_at': '2026-11-07T10:00:00Z',
                'has_profile': true,
                'has_measurements': true,
                'has_fitness_goals': true,
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.url.path == '/api/v1/profile') {
            return http.Response(
              jsonEncode(
                _completedProfilePayload(
                  userId: '541c5838-e371-4900-81cb-0ee2b2b13536',
                  email: 'account.a@calori.app',
                  displayName: 'Real User',
                  weightKg: 79.3,
                ),
              ),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('Not Found', 404);
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              caloriDevelopmentModeProvider.overrideWithValue(false),
              authRepositoryProvider.overrideWithValue(authRepo),
              httpClientProvider.overrideWithValue(mockHttp),
              appEnvironmentConfigProvider.overrideWithValue(
                const AppEnvironmentConfig(apiBaseUrl: 'http://127.0.0.1:8000'),
              ),
            ],
            child: const CaloriApp(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(AppShellScreen), findsOneWidget);

        // Hardcoded mock strings must NOT be present on HomeScreen in production mode
        expect(find.textContaining('1,480'), findsNothing);
        expect(find.textContaining('2,150'), findsNothing);
        expect(find.text('118 / 155g'), findsNothing);
        expect(find.text('142 / 210g'), findsNothing);
        expect(find.text('46 / 65g'), findsNothing);
        expect(find.text('1.8 / 2.5 L'), findsNothing);
        expect(find.textContaining('7,840'), findsNothing);

        // Instead, real zero/empty values and real onboarding weight (79.3 kg) are shown
        expect(find.textContaining('0 kcal'), findsOneWidget);
        expect(find.text('0.0 L'), findsOneWidget);
        expect(find.text('0 steps'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.textContaining('79.3 kg'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.textContaining('79.3 kg'), findsOneWidget);
      },
    );

    testWidgets(
      '8. Production mode (CALORI_DEVELOPMENT_MODE=false) altında Nutrition, Workout, Analytics ve Profile mock veri seed etmez ve Dev rozetlerini gizler',
      (WidgetTester tester) async {
        final authRepo = _TestAuthRepository(
          initialUser: const AuthSessionUser(
            id: '541c5838-e371-4900-81cb-0ee2b2b13536',
            email: 'account.a@calori.app',
            isDevelopmentMockUser: false,
          ),
        );
        addTearDown(authRepo.dispose);

        final mockHttp = MockClient((request) async {
          if (request.url.path == '/api/v1/onboarding') {
            return http.Response(
              jsonEncode({
                'is_completed': true,
                'completed_at': '2026-11-07T10:00:00Z',
                'has_profile': true,
                'has_measurements': true,
                'has_fitness_goals': true,
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.url.path == '/api/v1/profile') {
            return http.Response(
              jsonEncode(
                _completedProfilePayload(
                  userId: '541c5838-e371-4900-81cb-0ee2b2b13536',
                  email: 'account.a@calori.app',
                  displayName: 'Clean Prod User',
                  weightKg: 82.0,
                ),
              ),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('Not Found', 404);
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              caloriDevelopmentModeProvider.overrideWithValue(false),
              authRepositoryProvider.overrideWithValue(authRepo),
              httpClientProvider.overrideWithValue(mockHttp),
              appEnvironmentConfigProvider.overrideWithValue(
                const AppEnvironmentConfig(apiBaseUrl: 'http://127.0.0.1:8000'),
              ),
            ],
            child: const CaloriApp(),
          ),
        );
        await tester.pumpAndSettle();

        final element = tester.element(find.byType(CaloriApp));
        final container = ProviderScope.containerOf(element);

        // Verify repositories have zero seeded mock data
        final nutritionState = container.read(nutritionControllerProvider);
        expect(nutritionState.dailySummary.waterIntakeMl, 0);
        expect(nutritionState.dailySummary.categoriesWithEntriesCount, 0);
        expect(nutritionState.dailySummary.dailyTotals.caloriesKcal, 0.0);

        final workoutState = container.read(workoutControllerProvider);
        expect(workoutState.completedSessions, isEmpty);
        expect(workoutState.personalRecords, isEmpty);

        final analyticsState = container.read(analyticsControllerProvider);
        expect(analyticsState.weightHistory.measurements, isEmpty);

        // Navigate to Nutrition tab -> verify dev badge & sample target button are hidden
        await tester.tap(find.text('Nutrition'));
        await tester.pumpAndSettle();
        expect(find.byType(NutritionScreen), findsOneWidget);
        expect(
          find.byKey(const ValueKey('nutrition_toggle_sample_target_button')),
          findsNothing,
        );

        // Navigate to Workout tab -> verify dev badge & sample history toggle are hidden
        await tester.tap(find.text('Workout'));
        await tester.pumpAndSettle();
        expect(find.byType(WorkoutScreen), findsOneWidget);
        expect(
          find.byKey(const ValueKey('workout_toggle_sample_history_button')),
          findsNothing,
        );

        // Navigate to Analytics tab -> verify dev badge & dataset toggle are hidden, empty state shown
        await tester.tap(find.text('Analytics'));
        await tester.pumpAndSettle();
        expect(find.byType(AnalyticsScreen), findsOneWidget);
        expect(
          find.byKey(const ValueKey('analytics_toggle_dataset_mode_button')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('analytics_weight_empty_state')),
          findsOneWidget,
        );

        // Navigate to Profile tab -> weight comes from onboarding (82.0 kg), NOT 74.2 kg mock seed
        await tester.tap(find.text('Profile'));
        await tester.pumpAndSettle();
        expect(find.text('82.0 kg'), findsWidgets);
        expect(find.text('74.2 kg'), findsNothing);
      },
    );

    testWidgets(
      '9. API hatası durumunda mock fallback tetiklenmez; açık hata ekranı gösterilir',
      (WidgetTester tester) async {
        final authRepo = _TestAuthRepository(
          initialUser: const AuthSessionUser(
            id: '541c5838-e371-4900-81cb-0ee2b2b13536',
            email: 'account.a@calori.app',
            isDevelopmentMockUser: false,
          ),
        );
        addTearDown(authRepo.dispose);

        final mockHttp = MockClient((request) async {
          throw const CaloriNetworkException('Simulated backend unreachable');
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              caloriDevelopmentModeProvider.overrideWithValue(false),
              authRepositoryProvider.overrideWithValue(authRepo),
              httpClientProvider.overrideWithValue(mockHttp),
              appEnvironmentConfigProvider.overrideWithValue(
                const AppEnvironmentConfig(apiBaseUrl: 'http://127.0.0.1:8000'),
              ),
            ],
            child: const CaloriApp(),
          ),
        );
        await tester.pumpAndSettle();

        // Must NOT fall back to AppShellScreen or OnboardingFlowScreen or mock record
        expect(find.byType(AppShellScreen), findsNothing);
        expect(find.byType(OnboardingFlowScreen), findsNothing);
        expect(
          find.text('Bağlantı Hatası / Connection Error'),
          findsOneWidget,
        );

        final element = tester.element(find.byType(CaloriApp));
        final container = ProviderScope.containerOf(element);
        expect(
          container.read(onboardingControllerProvider).completedRecord,
          isNull,
        );
      },
    );

    testWidgets(
      '10. Session restore tamamlanmadan yanlış ekran (Welcome, Onboarding veya Shell) açılmaz',
      (WidgetTester tester) async {
        final completer = Completer<AuthSessionUser?>();
        final authRepo = _TestAuthRepository();
        addTearDown(authRepo.dispose);

        // Custom AuthController that starts with autoRestoreSession=true and waits on completer
        final customController = _DelayedRestoreAuthController(
          authRepo,
          completer.future,
        );

        final mockHttp = MockClient((request) async {
          if (request.url.path == '/api/v1/onboarding') {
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
          }
          return http.Response('Not Found', 404);
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              caloriDevelopmentModeProvider.overrideWithValue(false),
              authRepositoryProvider.overrideWithValue(authRepo),
              authControllerProvider.overrideWith((ref) => customController),
              httpClientProvider.overrideWithValue(mockHttp),
              appEnvironmentConfigProvider.overrideWithValue(
                const AppEnvironmentConfig(apiBaseUrl: 'http://127.0.0.1:8000'),
              ),
            ],
            child: const CaloriApp(),
          ),
        );
        await tester.pump();

        // While session restoration is in-flight, only the loading indicator is shown
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        expect(find.byType(WelcomeScreen), findsNothing);
        expect(find.byType(OnboardingFlowScreen), findsNothing);
        expect(find.byType(AppShellScreen), findsNothing);

        // Complete session restoration with Account B -> checks onboarding -> opens OnboardingFlowScreen
        const restoredUser = AuthSessionUser(
          id: '00b6570c-731a-4d09-ba21-eb06b2770375',
          email: 'account.b@calori.app',
          isDevelopmentMockUser: false,
        );
        authRepo._currentUser = restoredUser;
        completer.complete(restoredUser);
        await tester.pumpAndSettle();

        expect(find.byType(OnboardingFlowScreen), findsOneWidget);
        expect(find.byType(AppShellScreen), findsNothing);
        expect(find.byType(WelcomeScreen), findsNothing);
      },
    );
  });
}

class _DelayedRestoreAuthController extends AuthController {
  _DelayedRestoreAuthController(
    super.repository,
    this._restoreFuture,
  ) : super(autoRestoreSession: true);

  final Future<AuthSessionUser?> _restoreFuture;

  @override
  Future<void> restoreSession() async {
    state = state.copyWith(
      status: AuthStatus.initializing,
      isLoading: true,
      clearFailure: true,
      clearErrorMessage: true,
    );
    final user = await _restoreFuture;
    if (!mounted) return;
    if (user != null) {
      state = AuthState(
        status: AuthStatus.authenticated,
        currentUser: user,
      );
    } else {
      state = const AuthState(status: AuthStatus.unauthenticated);
    }
  }
}
