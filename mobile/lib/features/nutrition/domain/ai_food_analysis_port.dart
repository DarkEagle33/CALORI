import 'image_acquisition_models.dart';
import 'nutrition_models.dart';
import 'nutrition_repository.dart';

/// Clean port interface for future AI vision / meal photo analysis integration.
///
/// Implementations must return an unconfirmed [AiFoodAnalysisEstimate] (`isConfirmed: false`)
/// and must NEVER automatically persist items into the confirmed meal diary.
abstract class AiFoodAnalysisServicePort {
  Future<AiFoodAnalysisEstimate> analyzeMealPhoto({
    required String sourceType,
    required MealCategory targetCategory,
    AcquiredImage? acquiredImage,
  });
}

/// Explicitly labeled development mock implementation of [AiFoodAnalysisServicePort].
class DevelopmentMockAiFoodAnalysisService
    implements AiFoodAnalysisServicePort {
  DevelopmentMockAiFoodAnalysisService({
    this.simulatedDelay = const Duration(milliseconds: 350),
  });

  final Duration simulatedDelay;

  @override
  Future<AiFoodAnalysisEstimate> analyzeMealPhoto({
    required String sourceType,
    required MealCategory targetCategory,
    AcquiredImage? acquiredImage,
  }) async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }

    final chicken = LocalDevelopmentNutritionRepository.devCatalogFoods[2];
    final quinoa = LocalDevelopmentNutritionRepository.devCatalogFoods[5];
    final yogurt = LocalDevelopmentNutritionRepository.devCatalogFoods[6];

    return AiFoodAnalysisEstimate(
      id: 'mock_ai_estimate_${DateTime.now().millisecondsSinceEpoch}',
      sourceType: sourceType,
      imageDescriptionEn:
          'Simulated $sourceType capture: High-Protein Chicken & Quinoa Bowl (Dev Mock)',
      imageDescriptionTr:
          'Simüle edilen $sourceType görüntüsü: Yüksek Proteinli Tavuk ve Kinoa Kasesi (Geliştirici Mock)',
      targetCategory: targetCategory,
      isConfirmed: false,
      isDevelopmentMockEstimate: true,
      detectedItems: [
        AiDetectedFoodDraft(
          id: 'ai_draft_chicken',
          food: chicken,
          estimatedPortionGrams: 160.0,
          rawFoodNameEn: chicken.nameEn,
          rawFoodNameTr: chicken.nameTr,
          preparationState: 'grilled',
          candidateFoodCatalogItemId: chicken.id,
          matchStatus: 'exact',
        ),
        AiDetectedFoodDraft(
          id: 'ai_draft_quinoa',
          food: quinoa,
          estimatedPortionGrams: 130.0,
          rawFoodNameEn: quinoa.nameEn,
          rawFoodNameTr: quinoa.nameTr,
          preparationState: 'cooked',
          candidateFoodCatalogItemId: quinoa.id,
          matchStatus: 'exact',
        ),
        AiDetectedFoodDraft(
          id: 'ai_draft_yogurt',
          food: yogurt,
          estimatedPortionGrams: 90.0,
          rawFoodNameEn: yogurt.nameEn,
          rawFoodNameTr: yogurt.nameTr,
          preparationState: 'standard',
          candidateFoodCatalogItemId: yogurt.id,
          matchStatus: 'exact',
        ),
      ],
    );
  }
}
