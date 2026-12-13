import 'dart:convert';

import 'package:calori_mobile/core/config/app_environment_config.dart';
import 'package:calori_mobile/core/localization/app_localizations.dart';
import 'package:calori_mobile/core/network/calori_api_client.dart';
import 'package:calori_mobile/core/network/dto/nutrition_dto.dart';
import 'package:calori_mobile/core/network/network_providers.dart';
import 'package:calori_mobile/core/theme/calori_theme_palette.dart';
import 'package:calori_mobile/features/nutrition/application/nutrition_controller.dart';
import 'package:calori_mobile/features/nutrition/domain/nutrition_models.dart';
import 'package:calori_mobile/features/nutrition/domain/remote_nutrition_repository.dart';
import 'package:calori_mobile/features/nutrition/presentation/ai_photo_analysis_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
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

  group('Phase 3.4.4 DTO Serialization & Domain Mapping', () {
    test('CatalogMatchCandidateDto deserializes and converts to Food correctly', () {
      final json = {
        'food_catalog_item_id': 'f1c3e120-1111-4444-8888-000000000001',
        'name_en': 'Grilled Chicken Breast',
        'name_tr': 'Izgara Tavuk Göğsü',
        'category': 'meat',
        'default_portion_grams': 150.0,
        'calories_per_100g': 165.0,
        'protein_per_100g': 31.0,
        'carbs_per_100g': 0.0,
        'fat_per_100g': 3.6,
        'fiber_per_100g': null,
        'is_verified': true,
        'match_score': 0.98,
        'match_type': 'exact',
      };

      final dto = CatalogMatchCandidateDto.fromJson(json);
      expect(dto.foodCatalogItemId, 'f1c3e120-1111-4444-8888-000000000001');
      expect(dto.nameEn, 'Grilled Chicken Breast');
      expect(dto.matchScore, 0.98);
      expect(dto.matchType, 'exact');

      final food = dto.toFood();
      expect(food.id, 'f1c3e120-1111-4444-8888-000000000001');
      expect(food.nameEn, 'Grilled Chicken Breast');
      expect(food.nutritionPer100g.caloriesKcal, 165.0);
      expect(food.nutritionPer100g.proteinGrams, 31.0);
    });

    test('AIDetectedFoodItemDto maps to AiDetectedFoodDraft with match status and preparation state', () {
      final json = {
        'id': 'd1c3e120-1111-4444-8888-000000000001',
        'ai_food_analysis_id': 'a1c3e120-1111-4444-8888-000000000001',
        'food_name_en': 'Chicken',
        'food_name_tr': 'Tavuk',
        'estimated_portion_quantity': 150.0,
        'portion_unit': 'g',
        'estimated_grams': 150.0,
        'preparation_state': 'grilled',
        'confidence_score': 0.95,
        'candidate_food_catalog_item_id': 'f1c3e120-1111-4444-8888-000000000001',
        'candidate_food_catalog_item': {
          'id': 'f1c3e120-1111-4444-8888-000000000001',
          'name_en': 'Grilled Chicken Breast',
          'name_tr': 'Izgara Tavuk Göğsü',
          'category': 'meat',
          'default_portion_grams': 150.0,
          'calories_per_100g': 165.0,
          'protein_per_100g': 31.0,
          'carbs_per_100g': 0.0,
          'fat_per_100g': 3.6,
        },
        'match_candidates': [],
      };

      final dto = AIDetectedFoodItemDto.fromJson(json);
      final draft = dto.toDraft();

      expect(draft.id, 'd1c3e120-1111-4444-8888-000000000001');
      expect(draft.food.nameEn, 'Grilled Chicken Breast');
      expect(draft.estimatedPortionGrams, 150.0);
      expect(draft.preparationState, 'grilled');
      expect(draft.matchStatus, 'exact');
      expect(draft.isReadyToConfirm, isTrue);
      expect(draft.localizedPreparationState('en'), 'Grilled');
      expect(draft.localizedPreparationState('tr'), 'Izgara');
      expect(draft.localizedMatchStatus('en'), 'Exact Match');
      expect(draft.localizedMatchStatus('tr'), 'Tam Eşleşme');
    });

    test('AIDetectedFoodItemDto with unknown portion maps to unready draft', () {
      final json = {
        'id': 'd1c3e120-1111-4444-8888-000000000002',
        'ai_food_analysis_id': 'a1c3e120-1111-4444-8888-000000000001',
        'food_name_en': 'Olive Oil',
        'food_name_tr': 'Zeytinyağı',
        'estimated_grams': null,
        'preparation_state': 'raw',
        'candidate_food_catalog_item_id': null,
        'match_candidates': [],
      };

      final dto = AIDetectedFoodItemDto.fromJson(json);
      final draft = dto.toDraft();

      expect(draft.estimatedPortionGrams, isNull);
      expect(draft.isPortionValid, isFalse);
      expect(draft.matchStatus, 'unmatched');
      expect(draft.isReadyToConfirm, isFalse);
    });

    test('AIFoodAnalysisDto toDomain correctly builds multi-item AiFoodAnalysisEstimate', () {
      final json = {
        'id': 'analysis-uuid-1',
        'user_id': 'user-uuid-1',
        'source_type': 'meal_photo',
        'provider_name': 'mock_vision',
        'status': 'pending_confirmation',
        'items': [
          {
            'id': 'item-1',
            'ai_food_analysis_id': 'analysis-uuid-1',
            'food_name_en': 'Rice',
            'food_name_tr': 'Pirinç',
            'estimated_grams': 120.0,
            'preparation_state': 'cooked',
            'candidate_food_catalog_item_id': 'cat-1',
            'candidate_food_catalog_item': {
              'id': 'cat-1',
              'name_en': 'Steamed White Rice',
              'name_tr': 'Buharda Beyaz Pirinç',
              'category': 'grains',
              'default_portion_grams': 150.0,
              'calories_per_100g': 130.0,
              'protein_per_100g': 2.7,
              'carbs_per_100g': 28.0,
              'fat_per_100g': 0.3,
            },
          },
        ],
      };

      final dto = AIFoodAnalysisDto.fromJson(json);
      final estimate = dto.toDomain();

      expect(estimate.id, 'analysis-uuid-1');
      expect(estimate.detectedItems.length, 1);
      expect(estimate.canConfirm, isTrue);
      expect(estimate.totalEstimatedNutrition.caloriesKcal, closeTo(156.0, 0.1));
    });
  });

  group('Phase 3.4.4 Domain Discipline & Confirmation Guard', () {
    test('canConfirm requires all items to have valid portion and catalog match', () {
      final validDraft = AiDetectedFoodDraft(
        id: 'draft_1',
        food: const Food(
          id: 'cat_1',
          nameEn: 'Oats',
          nameTr: 'Yulaf',
          nutritionPer100g: MacronutrientValues(caloriesKcal: 389.0, proteinGrams: 16.9, carbsGrams: 66.3, fatGrams: 6.9),
          defaultServing: FoodServing(labelEn: '60g', labelTr: '60g', grams: 60.0),
        ),
        estimatedPortionGrams: 60.0,
        candidateFoodCatalogItemId: 'cat_1',
        matchStatus: 'exact',
      );

      final unreadyDraft = AiDetectedFoodDraft(
        id: 'draft_2',
        food: const Food(
          id: 'temp_unknown',
          nameEn: 'Unknown Salad',
          nameTr: 'Bilinmeyen Salata',
          nutritionPer100g: MacronutrientValues.zero,
          defaultServing: FoodServing(labelEn: '0g', labelTr: '0g', grams: 0.0),
        ),
        estimatedPortionGrams: 0.0, // Invalid portion
        candidateFoodCatalogItemId: null,
        matchStatus: 'unmatched',
      );

      final estimateBlocked = AiFoodAnalysisEstimate(
        id: 'est_1',
        sourceType: 'meal_photo',
        imageDescriptionEn: 'Meal',
        imageDescriptionTr: 'Yemek',
        targetCategory: MealCategory.lunch,
        detectedItems: [validDraft, unreadyDraft],
      );

      expect(estimateBlocked.canConfirm, isFalse);

      final estimateReady = estimateBlocked.copyWith(
        detectedItems: [validDraft],
      );
      expect(estimateReady.canConfirm, isTrue);
    });

    test('Empty detected items list cannot be confirmed', () {
      const estimateEmpty = AiFoodAnalysisEstimate(
        id: 'est_empty',
        sourceType: 'meal_photo',
        imageDescriptionEn: 'Empty Meal',
        imageDescriptionTr: 'Boş Yemek',
        targetCategory: MealCategory.lunch,
        detectedItems: [],
      );
      expect(estimateEmpty.canConfirm, isFalse);
    });

    test('Fuzzy match cannot confirm without explicit user selection of candidate', () {
      const candidateFood = Food(
        id: 'catalog-chicken-breast-1',
        nameEn: 'Grilled Chicken Breast',
        nameTr: 'Izgara Tavuk Göğsü',
        nutritionPer100g: MacronutrientValues(
          caloriesKcal: 165.0,
          proteinGrams: 31.0,
          carbsGrams: 0.0,
          fatGrams: 3.6,
        ),
        defaultServing: FoodServing(labelEn: '100g', labelTr: '100g', grams: 100.0),
      );

      final fuzzyDraft = AiDetectedFoodDraft(
        id: 'item-fuzzy-1',
        food: const Food(
          id: '',
          nameEn: 'Chicken strip',
          nameTr: 'Tavuk parçası',
          nutritionPer100g: MacronutrientValues.zero,
          defaultServing: FoodServing(labelEn: '100g', labelTr: '100g', grams: 100.0),
        ),
        estimatedPortionGrams: 150.0,
        rawFoodNameEn: 'Chicken strip',
        rawFoodNameTr: 'Tavuk parçası',
        candidateFoodCatalogItemId: null, // NOT linked yet
        matchStatus: 'fuzzy',
        matchCandidates: const [candidateFood],
      );

      // Invariant: fuzzy match alone CANNOT confirm and has ZERO estimated nutrition
      expect(fuzzyDraft.isMatched, isFalse);
      expect(fuzzyDraft.isReadyToConfirm, isFalse);
      expect(fuzzyDraft.estimatedNutrition, MacronutrientValues.zero);

      final estimate = AiFoodAnalysisEstimate(
        id: 'est-fuzzy',
        sourceType: 'meal_photo',
        imageDescriptionEn: 'Chicken',
        imageDescriptionTr: 'Tavuk',
        targetCategory: MealCategory.lunch,
        detectedItems: [fuzzyDraft],
      );
      expect(estimate.canConfirm, isFalse);
      expect(estimate.totalEstimatedNutrition, MacronutrientValues.zero);

      // Explicit user approval resolves the fuzzy candidate
      final approvedDraft = fuzzyDraft.copyWith(
        food: candidateFood,
        candidateFoodCatalogItemId: candidateFood.id,
        matchStatus: 'exact',
      );
      expect(approvedDraft.isMatched, isTrue);
      expect(approvedDraft.isReadyToConfirm, isTrue);
      expect(approvedDraft.estimatedNutrition.caloriesKcal, 247.5);

      final approvedEstimate = estimate.copyWith(detectedItems: [approvedDraft]);
      expect(approvedEstimate.canConfirm, isTrue);
      expect(approvedEstimate.totalEstimatedNutrition.caloriesKcal, 247.5);
    });

    test('Unknown portion draft (null grams) prevents confirmation until specified', () {
      const validCatalogFood = Food(
        id: 'catalog-egg-1',
        nameEn: 'Boiled Egg',
        nameTr: 'Haşlanmış Yumurta',
        nutritionPer100g: MacronutrientValues(
          caloriesKcal: 155.0,
          proteinGrams: 13.0,
          carbsGrams: 1.1,
          fatGrams: 11.0,
        ),
        defaultServing: FoodServing(labelEn: '50g', labelTr: '50g', grams: 50.0),
      );

      final nullPortionDraft = AiDetectedFoodDraft(
        id: 'item-egg-unknown-portion',
        food: validCatalogFood,
        estimatedPortionGrams: null, // Strictly unknown portion
        candidateFoodCatalogItemId: validCatalogFood.id,
        matchStatus: 'exact',
      );

      expect(nullPortionDraft.isPortionValid, isFalse);
      expect(nullPortionDraft.isMatched, isTrue);
      expect(nullPortionDraft.isReadyToConfirm, isFalse);
      expect(nullPortionDraft.estimatedNutrition, MacronutrientValues.zero);
    });
  });

  group('Phase 3.4.4 RemoteNutritionRepository Multi-Item API Integration', () {
    test('getAiAnalysisDetail queries GET /api/v1/nutrition/ai-analyses/{id}', () async {
      http.Request? capturedRequest;
      final mockClient = MockClient((request) async {
        capturedRequest = request;
        return http.Response(
          jsonEncode({
            'id': 'analysis-123',
            'user_id': 'u1',
            'source_type': 'meal_photo',
            'provider_name': 'mock_vision',
            'status': 'pending_confirmation',
            'items': [
              {
                'id': 'item-1',
                'ai_food_analysis_id': 'analysis-123',
                'food_name_en': 'Boiled Egg',
                'food_name_tr': 'Haşlanmış Yumurta',
                'estimated_grams': 100.0,
                'preparation_state': 'boiled',
                'candidate_food_catalog_item_id': 'cat-egg',
                'candidate_food_catalog_item': {
                  'id': 'cat-egg',
                  'name_en': 'Boiled Whole Egg',
                  'name_tr': 'Haşlanmış Yumurta',
                  'category': 'dairy',
                  'default_portion_grams': 50.0,
                  'calories_per_100g': 155.0,
                  'protein_per_100g': 13.0,
                  'carbs_per_100g': 1.1,
                  'fat_per_100g': 11.0,
                },
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final apiClient = CaloriApiClient(
        config: testConfig,
        httpClient: mockClient,
        tokenProvider: () async => 'jwt-test',
      );
      final repo = RemoteNutritionRepository(apiClient);

      final detail = await repo.getAiAnalysisDetail('analysis-123');
      expect(capturedRequest?.method, 'GET');
      expect(capturedRequest?.url.path, '/api/v1/nutrition/ai-analyses/analysis-123');
      expect(detail.id, 'analysis-123');
      expect(detail.items.length, 1);
      expect(detail.items.first.preparationState, 'boiled');
    });

    test('matchAnalysisCatalog queries POST /api/v1/nutrition/ai-analyses/{id}/match', () async {
      http.Request? capturedRequest;
      final mockClient = MockClient((request) async {
        capturedRequest = request;
        return http.Response(
          jsonEncode([
            {
              'id': 'item-1',
              'ai_food_analysis_id': 'analysis-123',
              'food_name_en': 'Chicken',
              'food_name_tr': 'Tavuk',
              'estimated_grams': 160.0,
              'preparation_state': 'grilled',
              'candidate_food_catalog_item_id': 'cat-chicken',
              'candidate_food_catalog_item': {
                'id': 'cat-chicken',
                'name_en': 'Grilled Chicken',
                'name_tr': 'Izgara Tavuk',
                'category': 'meat',
                'default_portion_grams': 150.0,
                'calories_per_100g': 165.0,
                'protein_per_100g': 31.0,
                'carbs_per_100g': 0.0,
                'fat_per_100g': 3.6,
              },
            },
          ]),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final apiClient = CaloriApiClient(
        config: testConfig,
        httpClient: mockClient,
        tokenProvider: () async => 'jwt-test',
      );
      final repo = RemoteNutritionRepository(apiClient);

      final matched = await repo.matchAnalysisCatalog('analysis-123');
      expect(capturedRequest?.method, 'POST');
      expect(capturedRequest?.url.path, '/api/v1/nutrition/ai-analyses/analysis-123/match');
      expect(matched.length, 1);
      expect(matched.first.candidateFoodCatalogItemId, 'cat-chicken');
    });

    test('updateAnalysisItem queries PATCH /api/v1/nutrition/ai-analyses/{id}/items/{itemId}', () async {
      http.Request? capturedRequest;
      final mockClient = MockClient((request) async {
        capturedRequest = request;
        return http.Response(
          jsonEncode({
            'id': 'item-1',
            'ai_food_analysis_id': 'analysis-123',
            'food_name_en': 'Chicken',
            'food_name_tr': 'Tavuk',
            'estimated_grams': 180.0,
            'preparation_state': 'baked',
            'candidate_food_catalog_item_id': 'cat-chicken',
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final apiClient = CaloriApiClient(
        config: testConfig,
        httpClient: mockClient,
        tokenProvider: () async => 'jwt-test',
      );
      final repo = RemoteNutritionRepository(apiClient);

      final updated = await repo.updateAnalysisItem(
        analysisId: 'analysis-123',
        itemId: 'item-1',
        portionGrams: 180.0,
        preparationState: 'baked',
      );

      expect(capturedRequest?.method, 'PATCH');
      expect(capturedRequest?.url.path, '/api/v1/nutrition/ai-analyses/analysis-123/items/item-1');
      final body = jsonDecode(capturedRequest!.body) as Map<String, dynamic>;
      expect(body['estimated_grams'], 180.0);
      expect(body['preparation_state'], 'baked');
      expect(updated.estimatedGrams, 180.0);
    });

    test('deleteAnalysisItem queries DELETE /api/v1/nutrition/ai-analyses/{id}/items/{itemId}', () async {
      http.Request? capturedRequest;
      final mockClient = MockClient((request) async {
        capturedRequest = request;
        return http.Response('', 204);
      });

      final apiClient = CaloriApiClient(
        config: testConfig,
        httpClient: mockClient,
        tokenProvider: () async => 'jwt-test',
      );
      final repo = RemoteNutritionRepository(apiClient);

      await repo.deleteAnalysisItem(analysisId: 'analysis-123', itemId: 'item-1');
      expect(capturedRequest?.method, 'DELETE');
      expect(capturedRequest?.url.path, '/api/v1/nutrition/ai-analyses/analysis-123/items/item-1');
    });

    test('addAnalysisItem queries POST /api/v1/nutrition/ai-analyses/{id}/items', () async {
      http.Request? capturedRequest;
      final mockClient = MockClient((request) async {
        capturedRequest = request;
        return http.Response(
          jsonEncode({
            'id': 'item-new',
            'ai_food_analysis_id': 'analysis-123',
            'food_name_en': 'Olive Oil',
            'food_name_tr': 'Zeytinyağı',
            'estimated_grams': 15.0,
            'preparation_state': 'raw',
            'candidate_food_catalog_item_id': 'cat-oil',
          }),
          201,
          headers: {'content-type': 'application/json'},
        );
      });

      final apiClient = CaloriApiClient(
        config: testConfig,
        httpClient: mockClient,
        tokenProvider: () async => 'jwt-test',
      );
      final repo = RemoteNutritionRepository(apiClient);

      final added = await repo.addAnalysisItem(
        analysisId: 'analysis-123',
        nameEn: 'Olive Oil',
        nameTr: 'Zeytinyağı',
        portionGrams: 15.0,
        preparationState: 'raw',
        catalogItemId: 'cat-oil',
      );

      expect(capturedRequest?.method, 'POST');
      expect(capturedRequest?.url.path, '/api/v1/nutrition/ai-analyses/analysis-123/items');
      final body = jsonDecode(capturedRequest!.body) as Map<String, dynamic>;
      expect(body['food_name_en'], 'Olive Oil');
      expect(body['estimated_grams'], 15.0);
      expect(added.id, 'item-new');
    });

    test('confirmAiEstimate for meal_photo routes to POST /confirm-multi with item_overrides', () async {
      http.Request? confirmRequest;
      final mockClient = MockClient((request) async {
        if (request.url.path.endsWith('/confirm-multi')) {
          confirmRequest = request;
          return http.Response(
            jsonEncode({
              'ai_food_analysis_id': 'a1c3e120-1111-4444-8888-000000000001',
              'confirmed_meal_entries_count': 1,
              'log_date': '2026-04-06',
              'meal_type': 'lunch',
              'meal_entry_ids': ['entry-1'],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        // summary endpoint
        return http.Response(
          jsonEncode({
            'log_date': '2026-04-06',
            'logging_status': 'partial',
            'total_calories_kcal': 330.0,
            'total_protein_grams': 62.0,
            'total_carbs_grams': 0.0,
            'total_fat_grams': 7.2,
            'meal_count': 1,
            'categories_with_entries_count': 1,
            'breakdown_by_meal_type': {
              'lunch': {
                'meal_type': 'lunch',
                'item_count': 1,
                'calories_kcal': 330.0,
                'protein_grams': 62.0,
                'carbs_grams': 0.0,
                'fat_grams': 7.2,
                'items': [
                  {
                    'id': 'entry-1',
                    'nutrition_day_id': 'day-1',
                    'user_id': 'u1',
                    'meal_type': 'lunch',
                    'source': 'ai_assisted',
                    'food_catalog_item_id': 'f1c3e120-1111-4444-8888-000000000001',
                    'food_name_en_snapshot': 'Grilled Chicken',
                    'food_name_tr_snapshot': 'Izgara Tavuk',
                    'portion_grams': 200.0,
                    'calories_kcal_snapshot': 330.0,
                    'protein_grams_snapshot': 62.0,
                    'carbs_grams_snapshot': 0.0,
                    'fat_grams_snapshot': 7.2,
                    'logged_at': '2026-04-06T12:00:00Z',
                  },
                ],
              },
            },
            'water_intake_ml': 500,
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final apiClient = CaloriApiClient(
        config: testConfig,
        httpClient: mockClient,
        tokenProvider: () async => 'jwt-test',
      );
      final repo = RemoteNutritionRepository(apiClient);

      final estimate = AiFoodAnalysisEstimate(
        id: 'a1c3e120-1111-4444-8888-000000000001',
        sourceType: 'meal_photo',
        imageDescriptionEn: 'Chicken Bowl',
        imageDescriptionTr: 'Tavuk Kasesi',
        targetCategory: MealCategory.lunch,
        isConfirmed: true,
        detectedItems: [
          AiDetectedFoodDraft(
            id: 'item-1',
            food: const Food(
              id: 'f1c3e120-1111-4444-8888-000000000001',
              nameEn: 'Grilled Chicken',
              nameTr: 'Izgara Tavuk',
              nutritionPer100g: MacronutrientValues(caloriesKcal: 165.0, proteinGrams: 31.0, carbsGrams: 0.0, fatGrams: 3.6),
              defaultServing: FoodServing(labelEn: '150g', labelTr: '150g', grams: 150.0),
            ),
            estimatedPortionGrams: 200.0,
            candidateFoodCatalogItemId: 'f1c3e120-1111-4444-8888-000000000001',
            matchStatus: 'exact',
          ),
        ],
      );

      final summary = await repo.confirmAiEstimate(
        dateKey: '2026-04-06',
        estimate: estimate,
      );

      expect(confirmRequest, isNotNull);
      expect(confirmRequest!.url.path, '/api/v1/nutrition/ai-analyses/a1c3e120-1111-4444-8888-000000000001/confirm-multi');
      final confirmBody = jsonDecode(confirmRequest!.body) as Map<String, dynamic>;
      expect(confirmBody['log_date'], '2026-04-06');
      expect(confirmBody['meal_type'], 'lunch');
      expect(confirmBody['item_overrides'], isList);
      expect((confirmBody['item_overrides'] as List).length, 1);
      expect(summary.dailyTotals.caloriesKcal, 330.0);
    });
  });

  group('Phase 3.4.4 AiPhotoAnalysisSheet Multi-Item Review Widget Tests', () {
    Widget buildTestApp({
      required WidgetRef? Function(WidgetRef) captureRef,
      required AiFoodAnalysisEstimate initialEstimate,
    }) {
      return ProviderScope(
        overrides: [
          repositoryTargetTypeProvider.overrideWithValue(RepositoryTargetType.localMock),
        ],
        child: Consumer(
          builder: (context, ref, child) {
            captureRef(ref);
            return MaterialApp(
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              supportedLocales: AppLocalizations.supportedLocales,
              theme: ThemeData(
                extensions: [
                  CaloriThemeTokens.fromSpec(CaloriPaletteSpec.amberWarm),
                ],
              ),
              home: Scaffold(
                body: const AiPhotoAnalysisSheet(),
              ),
            );
          },
        ),
      );
    }

    testWidgets('Renders multi-item cards with match status badges, prep state, and portion steppers', (tester) async {
      late WidgetRef capturedRef;

      final testEstimate = AiFoodAnalysisEstimate(
        id: 'est-widget-1',
        sourceType: 'meal_photo',
        imageDescriptionEn: 'Chicken and Rice',
        imageDescriptionTr: 'Tavuk ve Pirinç',
        targetCategory: MealCategory.lunch,
        detectedItems: [
          const AiDetectedFoodDraft(
            id: 'item-chicken',
            food: Food(
              id: 'cat-chicken',
              nameEn: 'Grilled Chicken Breast',
              nameTr: 'Izgara Tavuk Göğsü',
              nutritionPer100g: MacronutrientValues(caloriesKcal: 165.0, proteinGrams: 31.0, carbsGrams: 0.0, fatGrams: 3.6),
              defaultServing: FoodServing(labelEn: '100g', labelTr: '100g', grams: 100.0),
            ),
            estimatedPortionGrams: 160.0,
            preparationState: 'grilled',
            candidateFoodCatalogItemId: 'cat-chicken',
            matchStatus: 'exact',
          ),
          const AiDetectedFoodDraft(
            id: 'item-rice',
            food: Food(
              id: 'cat-rice',
              nameEn: 'Steamed White Rice',
              nameTr: 'Buharda Beyaz Pirinç',
              nutritionPer100g: MacronutrientValues(caloriesKcal: 130.0, proteinGrams: 2.7, carbsGrams: 28.0, fatGrams: 0.3),
              defaultServing: FoodServing(labelEn: '100g', labelTr: '100g', grams: 100.0),
            ),
            estimatedPortionGrams: 120.0,
            preparationState: 'steamed',
            candidateFoodCatalogItemId: 'cat-rice',
            matchStatus: 'fuzzy',
          ),
        ],
      );

      await tester.pumpWidget(
        buildTestApp(
          captureRef: (ref) => capturedRef = ref,
          initialEstimate: testEstimate,
        ),
      );

      // Inject estimate into controller state
      capturedRef.read(nutritionControllerProvider.notifier).state =
          capturedRef.read(nutritionControllerProvider).copyWith(
                activeAiEstimate: testEstimate,
              );
      await tester.pumpAndSettle();

      // Check cards exist
      expect(find.byKey(const ValueKey('ai_detected_draft_item-chicken')), findsOneWidget);
      expect(find.byKey(const ValueKey('ai_detected_draft_item-rice')), findsOneWidget);

      // Check food names
      expect(find.text('Grilled Chicken Breast'), findsOneWidget);
      expect(find.text('Steamed White Rice'), findsOneWidget);

      // Check match status badges
      expect(find.byKey(const ValueKey('ai_match_status_badge_item-chicken')), findsOneWidget);
      expect(find.text('Exact Match'), findsOneWidget);
      expect(find.byKey(const ValueKey('ai_match_status_badge_item-rice')), findsOneWidget);
      expect(find.text('Suggested'), findsOneWidget);

      // Check preparation state badges
      expect(find.byKey(const ValueKey('ai_prep_state_badge_item-chicken')), findsOneWidget);
      expect(find.text('Grilled'), findsOneWidget);
      expect(find.byKey(const ValueKey('ai_prep_state_badge_item-rice')), findsOneWidget);
      expect(find.text('Steamed'), findsOneWidget);

      // Check portions
      expect(find.byKey(const ValueKey('ai_draft_grams_item-chicken')), findsOneWidget);
      expect(find.text('160g'), findsOneWidget);
      expect(find.byKey(const ValueKey('ai_draft_grams_item-rice')), findsOneWidget);
      expect(find.text('120g'), findsOneWidget);

      // Test stepper: tap plus on chicken (+20g -> 180g)
      await tester.tap(find.byKey(const ValueKey('ai_draft_plus_item-chicken')));
      await tester.pumpAndSettle();
      expect(find.text('180g'), findsOneWidget);

      // Test delete: tap delete on rice
      await tester.tap(find.byKey(const ValueKey('ai_draft_delete_item-rice')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('ai_detected_draft_item-rice')), findsNothing);

      // Confirm button is enabled and can be tapped
      final confirmBtnFinder = find.byKey(const ValueKey('ai_confirm_save_button'));
      expect(confirmBtnFinder, findsOneWidget);
      final button = tester.widget<FilledButton>(confirmBtnFinder);
      expect(button.onPressed, isNotNull);
    });

    testWidgets('Confirmation button is disabled and shows hint when portion is missing or unmatched', (tester) async {
      late WidgetRef capturedRef;

      final testEstimateIncomplete = AiFoodAnalysisEstimate(
        id: 'est-incomplete-1',
        sourceType: 'meal_photo',
        imageDescriptionEn: 'Incomplete Item',
        imageDescriptionTr: 'Eksik Ürün',
        targetCategory: MealCategory.lunch,
        detectedItems: [
          const AiDetectedFoodDraft(
            id: 'item-unmatched',
            food: Food(
              id: 'temp_unknown',
              nameEn: 'Unmatched Soup',
              nameTr: 'Eşleşmemiş Çorba',
              nutritionPer100g: MacronutrientValues.zero,
              defaultServing: FoodServing(labelEn: '0g', labelTr: '0g', grams: 0.0),
            ),
            estimatedPortionGrams: 0.0, // Invalid portion
            preparationState: 'unknown',
            candidateFoodCatalogItemId: null,
            matchStatus: 'unmatched',
          ),
        ],
      );

      await tester.pumpWidget(
        buildTestApp(
          captureRef: (ref) => capturedRef = ref,
          initialEstimate: testEstimateIncomplete,
        ),
      );

      capturedRef.read(nutritionControllerProvider.notifier).state =
          capturedRef.read(nutritionControllerProvider).copyWith(
                activeAiEstimate: testEstimateIncomplete,
              );
      await tester.pumpAndSettle();

      // Check portion warning chip is displayed
      expect(find.byKey(const ValueKey('ai_portion_warning_item-unmatched')), findsOneWidget);
      expect(find.text('Specify portion'), findsOneWidget);

      // Check confirm button is disabled
      final confirmBtnFinder = find.byKey(const ValueKey('ai_confirm_save_button'));
      final button = tester.widget<FilledButton>(confirmBtnFinder);
      expect(button.onPressed, isNull);

      // Check disabled warning hint text is visible
      expect(find.byKey(const ValueKey('ai_confirm_disabled_hint')), findsOneWidget);
    });

    testWidgets('Interactive resolution of fuzzy candidate and unknown portion enables confirmation', (tester) async {
      late WidgetRef capturedRef;

      const candidateChicken = Food(
        id: 'cand-chicken-1',
        nameEn: 'Grilled Chicken Breast',
        nameTr: 'Izgara Tavuk Göğsü',
        nutritionPer100g: MacronutrientValues(
          caloriesKcal: 165.0,
          proteinGrams: 31.0,
          carbsGrams: 0.0,
          fatGrams: 3.6,
        ),
        defaultServing: FoodServing(labelEn: '100g', labelTr: '100g', grams: 100.0),
      );

      final testEstimateFuzzy = AiFoodAnalysisEstimate(
        id: 'est-fuzzy-interactive',
        sourceType: 'meal_photo',
        imageDescriptionEn: 'Chicken Meal',
        imageDescriptionTr: 'Tavuk Yemeği',
        targetCategory: MealCategory.lunch,
        detectedItems: [
          const AiDetectedFoodDraft(
            id: 'item-interactive-1',
            food: Food(
              id: '',
              nameEn: 'Chicken Strip',
              nameTr: 'Tavuk Şeridi',
              nutritionPer100g: MacronutrientValues.zero,
              defaultServing: FoodServing(labelEn: '100g', labelTr: '100g', grams: 100.0),
            ),
            estimatedPortionGrams: null, // Unknown portion
            rawFoodNameEn: 'Chicken Strip',
            rawFoodNameTr: 'Tavuk Şeridi',
            preparationState: 'grilled',
            candidateFoodCatalogItemId: null,
            matchStatus: 'fuzzy',
            matchCandidates: [candidateChicken],
          ),
        ],
      );

      await tester.pumpWidget(
        buildTestApp(
          captureRef: (ref) => capturedRef = ref,
          initialEstimate: testEstimateFuzzy,
        ),
      );

      capturedRef.read(nutritionControllerProvider.notifier).state =
          capturedRef.read(nutritionControllerProvider).copyWith(
                activeAiEstimate: testEstimateFuzzy,
              );
      await tester.pumpAndSettle();

      // 1. Initial State: Unknown portion rendered as '---g', warning shown, confirm disabled
      expect(find.text('---g'), findsOneWidget);
      expect(find.text('Specify portion'), findsOneWidget);
      expect(find.byKey(const ValueKey('ai_candidate_chip_item-interactive-1_cand-chicken-1')), findsOneWidget);

      var confirmBtn = tester.widget<FilledButton>(find.byKey(const ValueKey('ai_confirm_save_button')));
      expect(confirmBtn.onPressed, isNull);

      // 2. Tap plus button -> portion defaults to 100g, warning disappears
      await tester.tap(find.byKey(const ValueKey('ai_draft_plus_item-interactive-1')));
      await tester.pumpAndSettle();

      expect(find.text('100g'), findsOneWidget);
      expect(find.text('Specify portion'), findsNothing);

      // Still disabled because fuzzy match is not explicitly selected
      confirmBtn = tester.widget<FilledButton>(find.byKey(const ValueKey('ai_confirm_save_button')));
      expect(confirmBtn.onPressed, isNull);

      // 3. Tap fuzzy candidate chip to explicitly approve catalog item
      await tester.tap(find.byKey(const ValueKey('ai_candidate_chip_item-interactive-1_cand-chicken-1')));
      await tester.pumpAndSettle();

      // Verified catalog item is now linked, AI-detected name is preserved distinctly
      expect(find.text('Grilled Chicken Breast'), findsAtLeastNWidgets(1));
      expect(find.textContaining('Detected: Chicken Strip'), findsOneWidget);

      // Confirm button is now ENABLED!
      confirmBtn = tester.widget<FilledButton>(find.byKey(const ValueKey('ai_confirm_save_button')));
      expect(confirmBtn.onPressed, isNotNull);
    });
  });
}
