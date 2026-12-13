import 'dart:convert';
import 'dart:io';

import 'package:calori_mobile/core/config/app_config.dart';
import 'package:calori_mobile/core/config/app_environment_config.dart';
import 'package:calori_mobile/core/network/api_exceptions.dart';
import 'package:calori_mobile/core/network/calori_api_client.dart';
import 'package:calori_mobile/core/network/network_providers.dart';
import 'package:calori_mobile/features/auth/application/auth_controller.dart';
import 'package:calori_mobile/features/auth/domain/auth_models.dart';
import 'package:calori_mobile/features/auth/domain/auth_repository.dart';
import 'package:calori_mobile/features/nutrition/application/nutrition_controller.dart';
import 'package:calori_mobile/features/nutrition/domain/nutrition_models.dart';
import 'package:calori_mobile/features/nutrition/domain/nutrition_repository.dart';
import 'package:calori_mobile/features/nutrition/domain/remote_nutrition_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  const testBaseUrl = 'http://127.0.0.1:8000';
  const testConfig = AppEnvironmentConfig(
    apiBaseUrl: testBaseUrl,
    receiveTimeout: Duration(seconds: 5),
  );

  const testSummaryJson = {
    'log_date': '2026-04-06',
    'logging_status': 'partial',
    'total_calories_kcal': 720.0,
    'total_protein_grams': 55.0,
    'total_carbs_grams': 60.0,
    'total_fat_grams': 22.0,
    'meal_count': 2,
    'categories_with_entries_count': 1,
    'breakdown_by_meal_type': {
      'lunch': {
        'meal_type': 'lunch',
        'item_count': 2,
        'calories_kcal': 720.0,
        'protein_grams': 55.0,
        'carbs_grams': 60.0,
        'fat_grams': 22.0,
        'items': [
          {
            'id': 'b1c3e120-1111-4444-8888-000000000001',
            'nutrition_day_id': 'a1c3e120-1111-4444-8888-000000000001',
            'user_id': 'u1c3e120-1111-4444-8888-000000000001',
            'meal_type': 'lunch',
            'source': 'catalog',
            'food_catalog_item_id': 'f1c3e120-1111-4444-8888-000000000001',
            'food_name_en_snapshot': 'Grilled Chicken Breast',
            'food_name_tr_snapshot': 'Izgara Tavuk Göğsü',
            'portion_grams': 200.0,
            'calories_kcal_snapshot': 330.0,
            'protein_grams_snapshot': 62.0,
            'carbs_grams_snapshot': 0.0,
            'fat_grams_snapshot': 7.2,
            'logged_at': '2026-04-06T12:30:00Z',
          },
          {
            'id': 'b1c3e120-1111-4444-8888-000000000002',
            'nutrition_day_id': 'a1c3e120-1111-4444-8888-000000000001',
            'user_id': 'u1c3e120-1111-4444-8888-000000000001',
            'meal_type': 'lunch',
            'source': 'catalog',
            'food_catalog_item_id': 'f1c3e120-1111-4444-8888-000000000002',
            'food_name_en_snapshot': 'Cooked Brown Rice',
            'food_name_tr_snapshot': 'Pişmiş Esmer Pirinç',
            'portion_grams': 150.0,
            'calories_kcal_snapshot': 184.5,
            'protein_grams_snapshot': 4.05,
            'carbs_grams_snapshot': 38.4,
            'fat_grams_snapshot': 1.5,
            'logged_at': '2026-04-06T12:35:00Z',
          },
        ],
      },
    },
    'target_calories_kcal': 2200,
    'target_protein_grams': 150,
    'water_intake_ml': 1250,
  };

  group('RemoteNutritionRepository API Endpoint & Serialization Tests', () {
    test('searchFoods calls GET /api/v1/nutrition/foods?query=... and parses response', () async {
      String? requestedPath;
      final mockClient = MockClient((request) async {
        requestedPath = request.url.toString();
        final body = [
          {
            'id': 'f1c3e120-1111-4444-8888-000000000001',
            'name_en': 'Grilled Chicken Breast',
            'name_tr': 'Izgara Tavuk Göğsü',
            'category': 'poultry',
            'default_portion_grams': 180.0,
            'calories_per_100g': 165.0,
            'protein_per_100g': 31.0,
            'carbs_per_100g': 0.0,
            'fat_per_100g': 3.6,
            'is_verified': true,
          },
        ];
        return http.Response(jsonEncode(body), 200, headers: {'content-type': 'application/json'});
      });

      final apiClient = CaloriApiClient(
        config: testConfig,
        httpClient: mockClient,
        tokenProvider: () async => 'test-bearer-token',
      );
      final repo = RemoteNutritionRepository(apiClient);

      final foods = await repo.searchFoods('chicken');

      expect(requestedPath, '$testBaseUrl/api/v1/nutrition/foods?query=chicken');
      expect(foods.length, 1);
      expect(foods.first.id, 'f1c3e120-1111-4444-8888-000000000001');
      expect(foods.first.nameEn, 'Grilled Chicken Breast');
      expect(foods.first.nameTr, 'Izgara Tavuk Göğsü');
      expect(foods.first.nutritionPer100g.caloriesKcal, 165.0);
      expect(foods.first.nutritionPer100g.proteinGrams, 31.0);
    });

    test('getAllFoods calls GET /api/v1/nutrition/foods without query parameter', () async {
      String? requestedPath;
      final mockClient = MockClient((request) async {
        requestedPath = request.url.toString();
        final body = [
          {
            'id': 'f1c3e120-1111-4444-8888-000000000001',
            'name_en': 'Eggs',
            'name_tr': 'Yumurta',
            'category': 'dairy',
            'default_portion_grams': 100.0,
            'calories_per_100g': 155.0,
            'protein_per_100g': 13.0,
            'carbs_per_100g': 1.1,
            'fat_per_100g': 11.0,
          },
        ];
        return http.Response(jsonEncode(body), 200, headers: {'content-type': 'application/json'});
      });

      final apiClient = CaloriApiClient(
        config: testConfig,
        httpClient: mockClient,
        tokenProvider: () async => 'test-bearer-token',
      );
      final repo = RemoteNutritionRepository(apiClient);

      final foods = await repo.getAllFoods();

      expect(requestedPath, '$testBaseUrl/api/v1/nutrition/foods');
      expect(foods.length, 1);
      expect(foods.first.nameEn, 'Eggs');
    });

    test('getDailySummary calls GET /api/v1/nutrition/summary/{date} and parses full summary', () async {
      String? requestedPath;
      final mockClient = MockClient((request) async {
        requestedPath = request.url.toString();
        return http.Response(
          jsonEncode(testSummaryJson),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final apiClient = CaloriApiClient(
        config: testConfig,
        httpClient: mockClient,
        tokenProvider: () async => 'test-bearer-token',
      );
      final repo = RemoteNutritionRepository(apiClient);

      final summary = await repo.getDailySummary('2026-04-06');

      expect(requestedPath, '$testBaseUrl/api/v1/nutrition/summary/2026-04-06');
      expect(summary.dateKey, '2026-04-06');
      expect(summary.loggingStatus, 'partial');
      expect(summary.waterIntakeMl, 1250);
      expect(summary.optionalCalorieTargetKcal, 2200.0);
      expect(summary.optionalProteinTargetGrams, 150.0);
      expect(summary.totalMealItemsCount, 2);
      expect(summary.mealForCategory(MealCategory.lunch).items.length, 2);
    });

    test('addMealItem POSTs to /api/v1/nutrition/meals with exact payload and returns updated summary', () async {
      http.Request? loggedRequest;
      final mockClient = MockClient((request) async {
        if (request.method == 'POST' && request.url.path == '/api/v1/nutrition/meals') {
          loggedRequest = request;
          final mealResponse = {
            'id': 'b1c3e120-1111-4444-8888-000000000099',
            'nutrition_day_id': 'a1c3e120-1111-4444-8888-000000000001',
            'user_id': 'u1c3e120-1111-4444-8888-000000000001',
            'meal_type': 'breakfast',
            'source': 'catalog',
            'portion_grams': 60.0,
            'food_name_en_snapshot': 'Rolled Oats',
            'food_name_tr_snapshot': 'Yulaf Ezmesi',
            'calories_kcal_snapshot': 233.4,
            'protein_grams_snapshot': 10.14,
            'carbs_grams_snapshot': 39.78,
            'fat_grams_snapshot': 4.14,
            'logged_at': '2026-04-06T08:00:00Z',
          };
          return http.Response(jsonEncode(mealResponse), 201, headers: {'content-type': 'application/json'});
        }
        if (request.method == 'GET' && request.url.path == '/api/v1/nutrition/summary/2026-04-06') {
          return http.Response(jsonEncode(testSummaryJson), 200, headers: {'content-type': 'application/json'});
        }
        return http.Response('Not Found', 404);
      });

      final apiClient = CaloriApiClient(
        config: testConfig,
        httpClient: mockClient,
        tokenProvider: () async => 'test-bearer-token',
      );
      final repo = RemoteNutritionRepository(apiClient);

      const food = Food(
        id: 'f1c3e120-1111-4444-8888-000000000009',
        nameEn: 'Rolled Oats',
        nameTr: 'Yulaf Ezmesi',
        nutritionPer100g: MacronutrientValues(
          caloriesKcal: 389.0,
          proteinGrams: 16.9,
          carbsGrams: 66.3,
          fatGrams: 6.9,
        ),
        defaultServing: FoodServing(labelEn: '60g', labelTr: '60g', grams: 60.0),
      );

      final summary = await repo.addMealItem(
        dateKey: '2026-04-06',
        food: food,
        portionGrams: 60.0,
        category: MealCategory.breakfast,
      );

      expect(loggedRequest, isNotNull);
      final body = jsonDecode(loggedRequest!.body) as Map<String, dynamic>;
      expect(body['log_date'], '2026-04-06');
      expect(body['meal_type'], 'breakfast');
      expect(body['source'], 'catalog');
      expect(body['portion_grams'], 60.0);
      expect(body['food_catalog_item_id'], 'f1c3e120-1111-4444-8888-000000000009');
      expect(body['food_name_en'], 'Rolled Oats');
      expect(summary.dateKey, '2026-04-06');
    });

    test('updateMealItem PATCHes /api/v1/nutrition/meals/{id} and returns updated summary', () async {
      http.Request? patchRequest;
      final mockClient = MockClient((request) async {
        if (request.method == 'PATCH' && request.url.path.startsWith('/api/v1/nutrition/meals/')) {
          patchRequest = request;
          return http.Response(
            jsonEncode({'id': 'b1c3e120-1111-4444-8888-000000000001', 'portion_grams': 250.0, 'meal_type': 'dinner'}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (request.method == 'GET' && request.url.path == '/api/v1/nutrition/summary/2026-04-06') {
          return http.Response(jsonEncode(testSummaryJson), 200, headers: {'content-type': 'application/json'});
        }
        return http.Response('Not Found', 404);
      });

      final apiClient = CaloriApiClient(
        config: testConfig,
        httpClient: mockClient,
        tokenProvider: () async => 'test-bearer-token',
      );
      final repo = RemoteNutritionRepository(apiClient);

      final summary = await repo.updateMealItem(
        dateKey: '2026-04-06',
        itemId: 'b1c3e120-1111-4444-8888-000000000001',
        newPortionGrams: 250.0,
        newCategory: MealCategory.dinner,
      );

      expect(patchRequest, isNotNull);
      final body = jsonDecode(patchRequest!.body) as Map<String, dynamic>;
      expect(body['portion_grams'], 250.0);
      expect(body['meal_type'], 'dinner');
      expect(summary.dateKey, '2026-04-06');
    });

    test('deleteMealItem sends DELETE /api/v1/nutrition/meals/{id} and returns updated summary', () async {
      String? deletedPath;
      final mockClient = MockClient((request) async {
        if (request.method == 'DELETE' && request.url.path.startsWith('/api/v1/nutrition/meals/')) {
          deletedPath = request.url.path;
          return http.Response('', 204);
        }
        if (request.method == 'GET' && request.url.path == '/api/v1/nutrition/summary/2026-04-06') {
          return http.Response(jsonEncode(testSummaryJson), 200, headers: {'content-type': 'application/json'});
        }
        return http.Response('Not Found', 404);
      });

      final apiClient = CaloriApiClient(
        config: testConfig,
        httpClient: mockClient,
        tokenProvider: () async => 'test-bearer-token',
      );
      final repo = RemoteNutritionRepository(apiClient);

      final summary = await repo.deleteMealItem(
        dateKey: '2026-04-06',
        itemId: 'b1c3e120-1111-4444-8888-000000000001',
      );

      expect(deletedPath, '/api/v1/nutrition/meals/b1c3e120-1111-4444-8888-000000000001');
      expect(summary.dateKey, '2026-04-06');
    });

    test('updateWaterIntake PUTs to /api/v1/nutrition/hydration/{dateKey}', () async {
      http.Request? hydrationRequest;
      final mockClient = MockClient((request) async {
        if (request.method == 'PUT' && request.url.path == '/api/v1/nutrition/hydration/2026-04-06') {
          hydrationRequest = request;
          return http.Response(
            jsonEncode({'log_date': '2026-04-06', 'water_ml': 1750}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (request.method == 'GET' && request.url.path == '/api/v1/nutrition/summary/2026-04-06') {
          return http.Response(jsonEncode(testSummaryJson), 200, headers: {'content-type': 'application/json'});
        }
        return http.Response('Not Found', 404);
      });

      final apiClient = CaloriApiClient(
        config: testConfig,
        httpClient: mockClient,
        tokenProvider: () async => 'test-bearer-token',
      );
      final repo = RemoteNutritionRepository(apiClient);

      final summary = await repo.updateWaterIntake(
        dateKey: '2026-04-06',
        waterIntakeMl: 1750,
      );

      expect(hydrationRequest, isNotNull);
      final body = jsonDecode(hydrationRequest!.body) as Map<String, dynamic>;
      expect(body['water_ml'], 1750);
      expect(summary.dateKey, '2026-04-06');
    });

    test('updateLoggingStatus PATCHes to /api/v1/nutrition/days/{dateKey}/status', () async {
      http.Request? statusRequest;
      final mockClient = MockClient((request) async {
        if (request.method == 'PATCH' && request.url.path == '/api/v1/nutrition/days/2026-04-06/status') {
          statusRequest = request;
          return http.Response(
            jsonEncode({
              'id': 'a1c3e120-1111-4444-8888-000000000001',
              'log_date': '2026-04-06',
              'logging_status': 'completed',
              'water_ml': 1250,
              'meals': [],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (request.method == 'GET' && request.url.path == '/api/v1/nutrition/summary/2026-04-06') {
          return http.Response(jsonEncode(testSummaryJson), 200, headers: {'content-type': 'application/json'});
        }
        return http.Response('Not Found', 404);
      });

      final apiClient = CaloriApiClient(
        config: testConfig,
        httpClient: mockClient,
        tokenProvider: () async => 'test-bearer-token',
      );
      final repo = RemoteNutritionRepository(apiClient);

      final summary = await repo.updateLoggingStatus(
        dateKey: '2026-04-06',
        loggingStatus: 'completed',
      );

      expect(statusRequest, isNotNull);
      final body = jsonDecode(statusRequest!.body) as Map<String, dynamic>;
      expect(body['logging_status'], 'completed');
      expect(summary.dateKey, '2026-04-06');
    });

    test('setOptionalTargets PATCHes /api/v1/profile/goals with calorie & protein targets', () async {
      http.Request? goalsRequest;
      final mockClient = MockClient((request) async {
        if (request.method == 'PATCH' && request.url.path == '/api/v1/profile/goals') {
          goalsRequest = request;
          return http.Response(
            jsonEncode({'primary_goal': 'maintain_weight', 'daily_calorie_target_kcal': 2100, 'daily_protein_target_grams': 140}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (request.method == 'GET' && request.url.path == '/api/v1/nutrition/summary/2026-04-06') {
          return http.Response(jsonEncode(testSummaryJson), 200, headers: {'content-type': 'application/json'});
        }
        return http.Response('Not Found', 404);
      });

      final apiClient = CaloriApiClient(
        config: testConfig,
        httpClient: mockClient,
        tokenProvider: () async => 'test-bearer-token',
      );
      final repo = RemoteNutritionRepository(apiClient);

      final summary = await repo.setOptionalTargets(
        dateKey: '2026-04-06',
        calorieTargetKcal: 2100.0,
        proteinTargetGrams: 140.0,
      );

      expect(goalsRequest, isNotNull);
      final body = jsonDecode(goalsRequest!.body) as Map<String, dynamic>;
      expect(body['daily_calorie_target_kcal'], 2100);
      expect(body['daily_protein_target_grams'], 140);
      expect(summary.dateKey, '2026-04-06');
    });

    test('confirmAiEstimate handles server UUID by calling /api/v1/nutrition/ai-analyses/{id}/confirm', () async {
      http.Request? confirmRequest;
      final mockClient = MockClient((request) async {
        if (request.method == 'POST' && request.url.path.startsWith('/api/v1/nutrition/ai-analyses/')) {
          confirmRequest = request;
          return http.Response(
            jsonEncode({
              'analysis': {
                'id': 'c1c3e120-1111-4444-8888-000000000001',
                'user_id': 'u1c3e120-1111-4444-8888-000000000001',
                'source_type': 'photo_placeholder',
                'provider_name': 'mock',
                'status': 'confirmed',
                'recognized_name_en': 'Salmon',
                'recognized_name_tr': 'Somon',
                'estimated_portion_grams': 160.0,
                'estimated_calories_kcal': 330.0,
                'estimated_protein_grams': 32.0,
                'estimated_carbs_grams': 0.0,
                'estimated_fat_grams': 21.0,
              },
              'meal_entry': {
                'id': 'b1c3e120-1111-4444-8888-000000000001',
                'nutrition_day_id': 'a1c3e120-1111-4444-8888-000000000001',
                'user_id': 'u1c3e120-1111-4444-8888-000000000001',
                'meal_type': 'lunch',
                'source': 'ai_assisted',
                'portion_grams': 160.0,
                'food_name_en_snapshot': 'Salmon',
                'food_name_tr_snapshot': 'Somon',
                'calories_kcal_snapshot': 330.0,
                'protein_grams_snapshot': 32.0,
                'carbs_grams_snapshot': 0.0,
                'fat_grams_snapshot': 21.0,
                'logged_at': '2026-04-06T12:00:00Z',
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (request.method == 'GET' && request.url.path == '/api/v1/nutrition/summary/2026-04-06') {
          return http.Response(jsonEncode(testSummaryJson), 200, headers: {'content-type': 'application/json'});
        }
        return http.Response('Not Found', 404);
      });

      final apiClient = CaloriApiClient(
        config: testConfig,
        httpClient: mockClient,
        tokenProvider: () async => 'test-bearer-token',
      );
      final repo = RemoteNutritionRepository(apiClient);

      const estimate = AiFoodAnalysisEstimate(
        id: 'c1c3e120-1111-4444-8888-000000000001',
        sourceType: 'photo_placeholder',
        imageDescriptionEn: 'Salmon',
        imageDescriptionTr: 'Somon',
        targetCategory: MealCategory.lunch,
        isConfirmed: true,
        detectedItems: [
          AiDetectedFoodDraft(
            id: 'draft_1',
            food: Food(
              id: 'f1c3e120-1111-4444-8888-000000000001',
              nameEn: 'Salmon',
              nameTr: 'Somon',
              nutritionPer100g: MacronutrientValues(
                caloriesKcal: 206.0,
                proteinGrams: 20.0,
                carbsGrams: 0.0,
                fatGrams: 13.0,
              ),
              defaultServing: FoodServing(labelEn: '160g', labelTr: '160g', grams: 160.0),
            ),
            estimatedPortionGrams: 160.0,
          ),
        ],
      );

      final summary = await repo.confirmAiEstimate(
        dateKey: '2026-04-06',
        estimate: estimate,
      );

      expect(confirmRequest, isNotNull);
      expect(confirmRequest!.url.path, '/api/v1/nutrition/ai-analyses/c1c3e120-1111-4444-8888-000000000001/confirm');
      expect(summary.dateKey, '2026-04-06');
    });
  });

  group('RemoteNutritionRepository Error Handling & Zero Silent Fallback', () {
    test('401 Unauthorized maps to CaloriUnauthorizedException without falling back to mock', () async {
      final mockClient = MockClient((request) async {
        return http.Response(
          jsonEncode({'detail': 'Token expired or invalid.'}),
          401,
          headers: {'content-type': 'application/json'},
        );
      });

      final apiClient = CaloriApiClient(
        config: testConfig,
        httpClient: mockClient,
        tokenProvider: () async => 'expired-token',
      );
      final repo = RemoteNutritionRepository(apiClient);

      expect(
        () => repo.getDailySummary('2026-04-06'),
        throwsA(isA<CaloriUnauthorizedException>()),
      );
    });

    test('403 Forbidden maps to CaloriForbiddenException', () async {
      final mockClient = MockClient((request) async {
        return http.Response(
          jsonEncode({'detail': 'Forbidden cross-user data access.'}),
          403,
          headers: {'content-type': 'application/json'},
        );
      });

      final apiClient = CaloriApiClient(
        config: testConfig,
        httpClient: mockClient,
        tokenProvider: () async => 'token',
      );
      final repo = RemoteNutritionRepository(apiClient);

      expect(
        () => repo.getDailySummary('2026-04-06'),
        throwsA(isA<CaloriForbiddenException>()),
      );
    });

    test('404 Not Found maps to CaloriNotFoundException', () async {
      final mockClient = MockClient((request) async {
        return http.Response(
          jsonEncode({'detail': 'Day not found.'}),
          404,
          headers: {'content-type': 'application/json'},
        );
      });

      final apiClient = CaloriApiClient(
        config: testConfig,
        httpClient: mockClient,
        tokenProvider: () async => 'token',
      );
      final repo = RemoteNutritionRepository(apiClient);

      expect(
        () => repo.getDailySummary('2026-04-06'),
        throwsA(isA<CaloriNotFoundException>()),
      );
    });

    test('422 Unprocessable Entity maps to CaloriUnprocessableEntityException on state violation', () async {
      final mockClient = MockClient((request) async {
        return http.Response(
          jsonEncode({'detail': 'Cannot mark day as completed when no meal entries exist.'}),
          422,
          headers: {'content-type': 'application/json'},
        );
      });

      final apiClient = CaloriApiClient(
        config: testConfig,
        httpClient: mockClient,
        tokenProvider: () async => 'token',
      );
      final repo = RemoteNutritionRepository(apiClient);

      expect(
        () => repo.updateLoggingStatus(dateKey: '2026-04-06', loggingStatus: 'completed'),
        throwsA(isA<CaloriUnprocessableEntityException>()),
      );
    });

    test('Network SocketException maps to CaloriNetworkException', () async {
      final mockClient = MockClient((request) async {
        throw const SocketException('Connection refused');
      });

      final apiClient = CaloriApiClient(
        config: testConfig,
        httpClient: mockClient,
        tokenProvider: () async => 'token',
      );
      final repo = RemoteNutritionRepository(apiClient);

      expect(
        () => repo.getDailySummary('2026-04-06'),
        throwsA(isA<CaloriNetworkException>()),
      );
    });
  });

  group('Riverpod Repository Selection & Dependency Injection Tests', () {
    test('Resolves to LocalDevelopmentNutritionRepository in debug when dev mode enabled', () {
      final container = ProviderContainer(
        overrides: [
          caloriDevelopmentModeProvider.overrideWith((ref) => true),
          authControllerProvider.overrideWith(
            (ref) => AuthController(
              DevelopmentMockAuthRepository(
                initialUser: const AuthSessionUser(
                  id: 'dev-user-1',
                  email: 'dev@calori.local',
                  isDevelopmentMockUser: true,
                ),
              ),
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      final repo = container.read(nutritionRepositoryProvider);
      expect(repo, isA<LocalDevelopmentNutritionRepository>());
    });

    test('Resolves to RemoteNutritionRepository when authenticated and development mode disabled', () {
      final container = ProviderContainer(
        overrides: [
          caloriDevelopmentModeProvider.overrideWith((ref) => false),
          authControllerProvider.overrideWith(
            (ref) => AuthController(
              DevelopmentMockAuthRepository(
                initialUser: const AuthSessionUser(
                  id: 'auth-user-prod-1',
                  email: 'prod@calori.app',
                  isDevelopmentMockUser: false,
                ),
              ),
            ),
          ),
          caloriApiClientProvider.overrideWithValue(
            CaloriApiClient(
              config: testConfig,
              httpClient: MockClient((_) async => http.Response('{}', 200)),
              tokenProvider: () async => 'prod-jwt-token',
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      final repo = container.read(nutritionRepositoryProvider);
      expect(repo, isA<RemoteNutritionRepository>());
      expect(repo, isNot(isA<LocalDevelopmentNutritionRepository>()));
    });

    test('Throws CaloriUnauthenticatedRepositoryAccessException when unauthenticated and dev mode disabled', () {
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
        () => container.read(nutritionRepositoryProvider),
        throwsA(isA<CaloriUnauthenticatedRepositoryAccessException>()),
      );
    });
  });
}
