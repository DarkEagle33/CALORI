import 'dart:async';

import '../../../core/network/api_exceptions.dart';
import '../../../core/network/calori_api_client.dart';
import '../../../core/network/dto/nutrition_dto.dart';
import 'nutrition_models.dart';
import 'nutrition_repository.dart';

/// Production implementation of [NutritionRepository] communicating with the
/// CALORI FastAPI backend via [CaloriApiClient].
///
/// Features supported:
/// - Food catalog search and full listing (`GET /api/v1/nutrition/foods`)
/// - Daily nutrition summaries (`GET /api/v1/nutrition/summary/{summary_date}`)
/// - Meal logging (`POST /api/v1/nutrition/meals`)
/// - Meal editing and moving (`PATCH /api/v1/nutrition/meals/{meal_id}`)
/// - Meal deletion (`DELETE /api/v1/nutrition/meals/{meal_id}`)
/// - Hydration tracking (`PUT /api/v1/nutrition/hydration/{hydration_date}`)
/// - Target management (`PATCH /api/v1/profile/goals`)
/// - Logging completeness status management (`PATCH /api/v1/nutrition/days/{log_date}/status`)
/// - AI food analysis confirmation (`POST /api/v1/nutrition/ai-analyses/{analysis_id}/confirm` or meal logs)
///
/// Error Handling & Security:
/// - Passes bearer authentication automatically via [CaloriApiClient].
/// - Propagates [CaloriApiException] subclasses (401, 403, 404, 422, network) without silent fallback.
/// - Validates catalog UUIDs vs custom fallback food representations.
class RemoteNutritionRepository implements NutritionRepository {
  RemoteNutritionRepository(this._client);

  final CaloriApiClient _client;

  static final RegExp _uuidRegex = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  @override
  Future<List<Food>> searchFoods(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      return getAllFoods();
    }

    final response = await _client.get(
      '/api/v1/nutrition/foods',
      queryParameters: {'query': trimmed},
    );

    if (response is List) {
      return response
          .whereType<Map<String, dynamic>>()
          .map((item) => FoodCatalogItemDto.fromJson(item).toDomain())
          .toList(growable: false);
    }
    return const <Food>[];
  }

  @override
  Future<List<Food>> getAllFoods() async {
    final response = await _client.get('/api/v1/nutrition/foods');

    if (response is List) {
      return response
          .whereType<Map<String, dynamic>>()
          .map((item) => FoodCatalogItemDto.fromJson(item).toDomain())
          .toList(growable: false);
    }
    return const <Food>[];
  }

  @override
  Future<DailyNutritionSummary> getDailySummary(String dateKey) async {
    final response = await _client.get('/api/v1/nutrition/summary/$dateKey');

    if (response is Map<String, dynamic>) {
      return DailyNutritionSummaryDto.fromJson(response).toDomain();
    }

    throw CaloriUnprocessableEntityException(
      statusCode: 422,
      message: 'Invalid daily nutrition summary response format for date: $dateKey',
    );
  }

  @override
  Future<DailyNutritionSummary> addMealItem({
    required String dateKey,
    required Food food,
    required double portionGrams,
    required MealCategory category,
  }) async {
    final isCatalogUuid = _uuidRegex.hasMatch(food.id);

    final payload = <String, dynamic>{
      'log_date': dateKey,
      'meal_type': category.name,
      'source': 'catalog',
      'portion_grams': portionGrams,
      if (isCatalogUuid) 'food_catalog_item_id': food.id,
      'food_name_en': food.nameEn,
      'food_name_tr': food.nameTr,
      'calories_per_100g': food.nutritionPer100g.caloriesKcal,
      'protein_per_100g': food.nutritionPer100g.proteinGrams,
      'carbs_per_100g': food.nutritionPer100g.carbsGrams,
      'fat_per_100g': food.nutritionPer100g.fatGrams,
    };

    await _client.post('/api/v1/nutrition/meals', body: payload);
    return getDailySummary(dateKey);
  }

  @override
  Future<DailyNutritionSummary> updateMealItem({
    required String dateKey,
    required String itemId,
    required double newPortionGrams,
    required MealCategory newCategory,
  }) async {
    final payload = <String, dynamic>{
      'portion_grams': newPortionGrams,
      'meal_type': newCategory.name,
    };

    await _client.patch('/api/v1/nutrition/meals/$itemId', body: payload);
    return getDailySummary(dateKey);
  }

  @override
  Future<DailyNutritionSummary> deleteMealItem({
    required String dateKey,
    required String itemId,
  }) async {
    await _client.delete('/api/v1/nutrition/meals/$itemId');
    return getDailySummary(dateKey);
  }

  @override
  Future<DailyNutritionSummary> confirmAiEstimate({
    required String dateKey,
    required AiFoodAnalysisEstimate estimate,
  }) async {
    final isServerUuid = _uuidRegex.hasMatch(estimate.id);

    if (isServerUuid) {
      final isMultiItem = estimate.sourceType == 'meal_photo' || estimate.detectedItems.length > 1;
      if (isMultiItem) {
        final payload = <String, dynamic>{
          'log_date': dateKey,
          'meal_type': estimate.targetCategory.name,
          'item_overrides': estimate.detectedItems.map((draft) {
            final isCatalogUuid = _uuidRegex.hasMatch(draft.food.id);
            return <String, dynamic>{
              'item_id': draft.id,
              'portion_grams': draft.estimatedPortionGrams,
              if (isCatalogUuid) 'candidate_food_catalog_item_id': draft.food.id,
            };
          }).toList(),
        };
        await _client.post(
          '/api/v1/nutrition/ai-analyses/${estimate.id}/confirm-multi',
          body: payload,
        );
      } else {
        final payload = <String, dynamic>{
          'log_date': dateKey,
          'meal_type': estimate.targetCategory.name,
          if (estimate.detectedItems.isNotEmpty)
            'portion_grams': estimate.detectedItems.first.estimatedPortionGrams,
        };
        await _client.post(
          '/api/v1/nutrition/ai-analyses/${estimate.id}/confirm',
          body: payload,
        );
      }
    } else {
      for (final draft in estimate.detectedItems) {
        final isCatalogUuid = _uuidRegex.hasMatch(draft.food.id);
        final payload = <String, dynamic>{
          'log_date': dateKey,
          'meal_type': estimate.targetCategory.name,
          'source': 'ai_assisted',
          'portion_grams': draft.estimatedPortionGrams,
          if (isCatalogUuid) 'food_catalog_item_id': draft.food.id,
          'food_name_en': draft.food.nameEn,
          'food_name_tr': draft.food.nameTr,
          'calories_per_100g': draft.food.nutritionPer100g.caloriesKcal,
          'protein_per_100g': draft.food.nutritionPer100g.proteinGrams,
          'carbs_per_100g': draft.food.nutritionPer100g.carbsGrams,
          'fat_per_100g': draft.food.nutritionPer100g.fatGrams,
        };
        await _client.post('/api/v1/nutrition/meals', body: payload);
      }
    }

    return getDailySummary(dateKey);
  }


  @override
  Future<DailyNutritionSummary> updateWaterIntake({
    required String dateKey,
    required int waterIntakeMl,
  }) async {
    final sanitizedMl = waterIntakeMl < 0 ? 0 : waterIntakeMl;
    final payload = <String, dynamic>{
      'water_ml': sanitizedMl,
    };

    await _client.put(
      '/api/v1/nutrition/hydration/$dateKey',
      body: payload,
    );
    return getDailySummary(dateKey);
  }

  @override
  Future<DailyNutritionSummary> setOptionalTargets({
    required String dateKey,
    required double? calorieTargetKcal,
    required double? proteinTargetGrams,
  }) async {
    final payload = <String, dynamic>{
      'daily_calorie_target_kcal': calorieTargetKcal?.round(),
      'daily_protein_target_grams': proteinTargetGrams?.round(),
    };

    await _client.patch(
      '/api/v1/profile/goals',
      body: payload,
    );
    return getDailySummary(dateKey);
  }

  @override
  Future<DailyNutritionSummary> updateLoggingStatus({
    required String dateKey,
    required String loggingStatus,
  }) async {
    final payload = <String, dynamic>{
      'logging_status': loggingStatus,
    };

    await _client.patch(
      '/api/v1/nutrition/days/$dateKey/status',
      body: payload,
    );
    return getDailySummary(dateKey);
  }

  @override
  Future<AIFoodAnalysisDto> getAiAnalysisDetail(String analysisId) async {
    final response = await _client.get('/api/v1/nutrition/ai-analyses/$analysisId');
    if (response is Map<String, dynamic>) {
      return AIFoodAnalysisDto.fromJson(response);
    }
    throw CaloriUnprocessableEntityException(
      statusCode: 422,
      message: 'Invalid AI analysis detail response format',
    );
  }

  @override
  Future<List<AIDetectedFoodItemDto>> matchAnalysisCatalog(String analysisId) async {
    final response = await _client.post('/api/v1/nutrition/ai-analyses/$analysisId/match');
    if (response is Map<String, dynamic> && response['items'] is List) {
      return (response['items'] as List)
          .whereType<Map<String, dynamic>>()
          .map((i) => AIDetectedFoodItemDto.fromJson(i))
          .toList();
    } else if (response is List) {
      return response
          .whereType<Map<String, dynamic>>()
          .map((i) => AIDetectedFoodItemDto.fromJson(i))
          .toList();
    }
    return const [];
  }

  @override
  Future<AIDetectedFoodItemDto> updateAnalysisItem({
    required String analysisId,
    required String itemId,
    double? portionGrams,
    String? portionUnit,
    String? preparationState,
    String? catalogItemId,
  }) async {
    final payload = <String, dynamic>{};
    if (portionGrams != null) payload['estimated_grams'] = portionGrams;
    if (portionUnit != null) payload['portion_unit'] = portionUnit;
    if (preparationState != null) payload['preparation_state'] = preparationState;
    if (catalogItemId != null) {
      payload['candidate_food_catalog_item_id'] = catalogItemId;
    }
    final response = await _client.patch(
      '/api/v1/nutrition/ai-analyses/$analysisId/items/$itemId',
      body: payload,
    );
    if (response is Map<String, dynamic>) {
      return AIDetectedFoodItemDto.fromJson(response);
    }
    throw CaloriUnprocessableEntityException(
      statusCode: 422,
      message: 'Failed to update analysis item',
    );
  }

  @override
  Future<void> deleteAnalysisItem({
    required String analysisId,
    required String itemId,
  }) async {
    await _client.delete('/api/v1/nutrition/ai-analyses/$analysisId/items/$itemId');
  }

  @override
  Future<AIDetectedFoodItemDto> addAnalysisItem({
    required String analysisId,
    required String nameEn,
    required String nameTr,
    double? portionGrams,
    String? portionUnit,
    String? preparationState,
    String? catalogItemId,
  }) async {
    final payload = <String, dynamic>{
      'food_name_en': nameEn,
      'food_name_tr': nameTr,
    };
    if (portionGrams != null) payload['estimated_grams'] = portionGrams;
    if (portionUnit != null) payload['portion_unit'] = portionUnit;
    if (preparationState != null) payload['preparation_state'] = preparationState;
    if (catalogItemId != null) {
      payload['candidate_food_catalog_item_id'] = catalogItemId;
    }
    final response = await _client.post(
      '/api/v1/nutrition/ai-analyses/$analysisId/items',
      body: payload,
    );
    if (response is Map<String, dynamic>) {
      return AIDetectedFoodItemDto.fromJson(response);
    }
    throw CaloriUnprocessableEntityException(
      statusCode: 422,
      message: 'Failed to add analysis item',
    );
  }
}
