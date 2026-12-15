import '../../../core/network/api_exceptions.dart';
import '../../../core/network/calori_api_client.dart';
import '../../../core/network/dto/nutrition_dto.dart';
import 'ai_food_analysis_port.dart';
import 'image_acquisition_models.dart';
import 'nutrition_models.dart';

/// Production remote implementation of [AiFoodAnalysisServicePort].
///
/// Uploads the locally sanitized, EXIF-stripped JPEG bytes to
/// `POST /api/v1/nutrition/ai/recognize` and maps the backend's
/// `AIVisionRecognitionResponse` into an unconfirmed [AiFoodAnalysisEstimate].
///
/// SAFETY GUARANTEES:
/// - Always returns `isConfirmed: false` so no unconfirmed AI draft ever enters
///   the user's daily nutrition diary without explicit confirmation.
/// - Never falls back to mock data on network, auth, consent (403), or server errors.
class RemoteAiFoodAnalysisService implements AiFoodAnalysisServicePort {
  RemoteAiFoodAnalysisService(this._apiClient);

  final CaloriApiClient _apiClient;

  @override
  Future<AiFoodAnalysisEstimate> analyzeMealPhoto({
    required String sourceType,
    required MealCategory targetCategory,
    AcquiredImage? acquiredImage,
  }) async {
    if (acquiredImage == null) {
      throw const CaloriNetworkException(
        'A sanitized meal photo is required for AI vision analysis.',
      );
    }

    final bytes = await acquiredImage.sanitizedFile.readAsBytes();
    if (bytes.isEmpty) {
      throw const CaloriNetworkException(
        'Selected meal image could not be read or is empty.',
      );
    }

    final response = await _apiClient.postMultipart(
      '/nutrition/ai/recognize',
      fileField: 'image',
      fileBytes: bytes,
      filename: 'meal.jpg',
      contentType: 'image/jpeg',
      fields: {'meal_type': _mealTypeKey(targetCategory)},
      timeout: const Duration(seconds: 35),
    );

    if (response is! Map<String, dynamic>) {
      throw const CaloriNetworkException(
        'Invalid response received from AI vision recognition service.',
      );
    }

    final analysisId = (response['analysis_id'] ?? response['id'] ?? '').toString();
    final rawItems = response['detected_items'];
    final drafts = <AiDetectedFoodDraft>[];

    if (rawItems is List) {
      for (final raw in rawItems.whereType<Map<String, dynamic>>()) {
        drafts.add(AIDetectedFoodItemDto.fromJson(raw).toDraft());
      }
    }

    final titleEn = drafts.isNotEmpty
        ? drafts.map((d) => d.rawFoodNameEn ?? d.food.nameEn).take(3).join(', ')
        : 'Recognized Meal Photo';
    final titleTr = drafts.isNotEmpty
        ? drafts.map((d) => d.rawFoodNameTr ?? d.food.nameTr).take(3).join(', ')
        : 'Tanınan Yemek Fotoğrafı';

    return AiFoodAnalysisEstimate(
      id: analysisId.isNotEmpty
          ? analysisId
          : 'ai_est_${DateTime.now().millisecondsSinceEpoch}',
      sourceType: (response['source_type'] as String?) ?? sourceType,
      imageDescriptionEn: titleEn,
      imageDescriptionTr: titleTr,
      targetCategory: targetCategory,
      detectedItems: drafts,
      isConfirmed: false,
      isDevelopmentMockEstimate: false,
      acquiredImage: acquiredImage,
    );
  }

  String _mealTypeKey(MealCategory category) {
    switch (category) {
      case MealCategory.breakfast:
        return 'breakfast';
      case MealCategory.lunch:
        return 'lunch';
      case MealCategory.dinner:
        return 'dinner';
      case MealCategory.snacks:
        return 'snacks';
    }
  }
}
