import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/calori_theme_palette.dart';
import '../../profile/application/profile_settings_controller.dart';
import '../application/image_acquisition_controller.dart';
import '../application/nutrition_controller.dart';
import '../domain/image_acquisition_models.dart';
import '../domain/nutrition_models.dart';
import 'food_search_sheet.dart';

/// Modal bottom sheet for the AI Food Photo Analysis flow:
/// Camera/Gallery selection -> Local image sanitization -> Image preview ->
/// Retake/replace options -> Detected food list -> Portion editing -> Explicit confirm & save.
class AiPhotoAnalysisSheet extends ConsumerWidget {
  const AiPhotoAnalysisSheet({
    super.key,
    this.customPreviewWidget,
  });

  /// Optional custom image preview widget to allow headless test environments to bypass FileImage decoding.
  final Widget? customPreviewWidget;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = theme.extension<CaloriThemeTokens>();
    final languageCode = Localizations.localeOf(context).languageCode;

    final nutritionState = ref.watch(nutritionControllerProvider);
    final nutritionController = ref.read(nutritionControllerProvider.notifier);
    final estimate = nutritionState.activeAiEstimate;

    final imageState = ref.watch(imageAcquisitionControllerProvider);
    final imageController = ref.read(imageAcquisitionControllerProvider.notifier);
    final acquiredImage = imageState.acquiredImage ?? estimate?.acquiredImage;
    final isDevMode = ref.watch(caloriDevelopmentModeProvider) && !kReleaseMode;
    final showMockDisclaimer =
        isDevMode || (estimate?.isDevelopmentMockEstimate ?? false);

    Future<void> acquireAndAnalyze(ImageAcquisitionSource source) async {
      final acquiredOk = await imageController.acquireImage(source);
      if (!acquiredOk) {
        return;
      }
      final nextImage =
          ref.read(imageAcquisitionControllerProvider).acquiredImage;
      if (nextImage == null) {
        return;
      }
      await nutritionController.startAiPhotoAnalysis(
        sourceType: source == ImageAcquisitionSource.camera ? 'Camera' : 'Gallery',
        targetCategory: estimate?.targetCategory ?? MealCategory.dinner,
        acquiredImage: nextImage,
      );
    }

    Future<void> grantConsentAndRetry() async {
      if (acquiredImage == null) {
        return;
      }
      final settingsState = ref.read(profileSettingsControllerProvider);
      final nextAi = settingsState.aiProviderSettings.copyWith(
        aiVisionConsentGranted: true,
        aiVisionConsentAt: DateTime.now().toUtc(),
        clearConsentTimestamp: false,
      );
      await ref
          .read(profileSettingsControllerProvider.notifier)
          .updateAiProviderSettings(nextAi);
      await nutritionController.startAiPhotoAnalysis(
        sourceType: acquiredImage.source == ImageAcquisitionSource.camera
            ? 'Camera'
            : 'Gallery',
        targetCategory: estimate?.targetCategory ?? MealCategory.dinner,
        acquiredImage: acquiredImage,
      );
    }

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          bottom: MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      showMockDisclaimer
                          ? l10n.nutritionAiSheetTitle
                          : (languageCode == 'tr'
                              ? 'AI Fotoğrafla Öğün Analizi'
                              : 'AI Meal Photo Analysis'),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('ai_sheet_close_button'),
                    onPressed: () {
                      imageController.cancel();
                      nutritionController.discardAiEstimate();
                      Navigator.of(context).pop();
                    },
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Development Mock Estimate Disclaimer (only in dev/mock mode)
              if (showMockDisclaimer) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: tokens?.mutedSurface ??
                        colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: tokens?.borderOutline ?? colorScheme.outlineVariant,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.science_outlined,
                        size: 16,
                        color: colorScheme.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          l10n.nutritionAiMockDisclaimer,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // Image Preview: Either real sanitized image or simulated placeholder
              if (acquiredImage != null) ...[
                Container(
                  key: const ValueKey('ai_photo_image_preview'),
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: tokens?.cardSurface ?? colorScheme.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: tokens?.borderOutline ?? colorScheme.outlineVariant,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 220),
                        child: SizedBox(
                          width: double.infinity,
                          child: customPreviewWidget ??
                              Image.file(
                                acquiredImage.sanitizedFile,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) => Container(
                                  height: 140,
                                  color: colorScheme.surfaceContainerHighest,
                                  child: Center(
                                    child: Text(
                                      l10n.nutritionAiImagePreviewLabel,
                                      style: theme.textTheme.bodyMedium,
                                    ),
                                  ),
                                ),
                              ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        child: Row(
                          children: [
                            Icon(
                              Icons.verified_user_outlined,
                              size: 14,
                              color: colorScheme.primary,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                '${acquiredImage.width}x${acquiredImage.height} • '
                                '${(acquiredImage.fileSizeBytes / 1024).toStringAsFixed(0)} KB • '
                                '${l10n.nutritionAiImageSanitizedBadge}',
                                key: const ValueKey('ai_sanitized_image_metadata'),
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                // Retake / Replace / Clear image controls
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const ValueKey('ai_retake_camera_button'),
                        onPressed: () =>
                            acquireAndAnalyze(ImageAcquisitionSource.camera),
                        icon: const Icon(Icons.photo_camera_outlined, size: 16),
                        label: Text(l10n.nutritionAiRetakeAction),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const ValueKey('ai_replace_gallery_button'),
                        onPressed: () =>
                            acquireAndAnalyze(ImageAcquisitionSource.gallery),
                        icon: const Icon(Icons.photo_library_outlined, size: 16),
                        label: Text(languageCode == 'tr' ? 'Galeri' : 'Gallery'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.outlined(
                      key: const ValueKey('ai_clear_image_button'),
                      tooltip: l10n.nutritionAiClearImageAction,
                      onPressed: () {
                        imageController.clearImage();
                        nutritionController.discardAiEstimate();
                      },
                      icon: const Icon(Icons.delete_outline_rounded, size: 18),
                    ),
                  ],
                ),
              ] else ...[
                // Simulated or Empty Meal Photo Preview
                Container(
                  key: const ValueKey('ai_photo_image_preview'),
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: colorScheme.primary.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: colorScheme.primary,
                        foregroundColor: colorScheme.onPrimary,
                        child: const Icon(Icons.photo_camera_back_rounded),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.nutritionAiImagePreviewLabel,
                              style: theme.textTheme.labelMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            if (estimate != null) ...[
                              const SizedBox(height: 2),
                              Text(
                                estimate.localizedImageDescription(languageCode),
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),

              // Image acquisition error handling state
              if (imageState.hasError) ...[
                Container(
                  key: const ValueKey('ai_image_error_card'),
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colorScheme.errorContainer.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: colorScheme.error),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.error_outline_rounded, size: 18, color: colorScheme.error),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              imageState.isPermissionError
                                  ? (imageState.errorCode == ImageAcquisitionErrorCode.permissionDenied
                                      ? l10n.nutritionAiPermissionCameraDenied
                                      : l10n.nutritionAiPermissionGalleryDenied)
                                  : (imageState.errorMessage ?? l10n.nutritionAiImageProcessingError),
                              key: const ValueKey('ai_image_error_message'),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onErrorContainer,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              key: const ValueKey('ai_error_retry_camera'),
                              onPressed: () => acquireAndAnalyze(
                                ImageAcquisitionSource.camera,
                              ),
                              icon: const Icon(Icons.photo_camera_outlined, size: 16),
                              label: Text(languageCode == 'tr' ? 'Kamera' : 'Camera'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              key: const ValueKey('ai_error_retry_gallery'),
                              onPressed: () => acquireAndAnalyze(
                                ImageAcquisitionSource.gallery,
                              ),
                              icon: const Icon(Icons.photo_library_outlined, size: 16),
                              label: Text(languageCode == 'tr' ? 'Galeri' : 'Gallery'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // AI Vision Backend Analysis Error State
              if (nutritionState.aiAnalysisError != null &&
                  !nutritionState.isAnalyzingPhoto) ...[
                Container(
                  key: const ValueKey('ai_analysis_error_card'),
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colorScheme.errorContainer.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: colorScheme.error),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            nutritionState.aiAnalysisRequiresConsent
                                ? Icons.privacy_tip_outlined
                                : Icons.cloud_off_rounded,
                            size: 18,
                            color: colorScheme.error,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              nutritionState.aiAnalysisRequiresConsent
                                  ? (languageCode == 'tr'
                                      ? 'Yemek fotoğraflarının yapay zeka ile analiz edilebilmesi için KVKK açık rızası gerekiyor.'
                                      : 'Explicit AI Vision consent (KVKK Art. 9) is required to analyze meal photos.')
                                  : nutritionState.aiAnalysisError!,
                              key: const ValueKey('ai_analysis_error_message'),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onErrorContainer,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (acquiredImage != null) ...[
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: nutritionState.aiAnalysisRequiresConsent
                              ? FilledButton.icon(
                                  key: const ValueKey(
                                    'ai_grant_consent_and_retry_button',
                                  ),
                                  onPressed: grantConsentAndRetry,
                                  icon: const Icon(
                                    Icons.verified_user_outlined,
                                    size: 18,
                                  ),
                                  label: Text(
                                    languageCode == 'tr'
                                        ? 'İzni Onayla ve Fotoğrafı Analiz Et'
                                        : 'Grant Consent & Analyze Photo',
                                  ),
                                )
                              : FilledButton.tonalIcon(
                                  key: const ValueKey(
                                    'ai_retry_analysis_button',
                                  ),
                                  onPressed: () =>
                                      nutritionController.startAiPhotoAnalysis(
                                    sourceType: acquiredImage.source ==
                                            ImageAcquisitionSource.camera
                                        ? 'Camera'
                                        : 'Gallery',
                                    targetCategory: estimate?.targetCategory ??
                                        MealCategory.dinner,
                                    acquiredImage: acquiredImage,
                                  ),
                                  icon: const Icon(
                                    Icons.refresh_rounded,
                                    size: 18,
                                  ),
                                  label: Text(
                                    languageCode == 'tr'
                                        ? 'Tekrar Dene'
                                        : 'Retry Analysis',
                                  ),
                                ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // Loading / Processing State
              if (imageState.isSanitizing || nutritionState.isAnalyzingPhoto) ...[
                Padding(
                  key: const ValueKey('ai_photo_loading_state'),
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Column(
                    children: [
                      const Center(child: CircularProgressIndicator()),
                      const SizedBox(height: 12),
                      Text(
                        imageState.isSanitizing
                            ? (languageCode == 'tr'
                                ? 'Fotoğraf hazırlanıyor (EXIF temizleniyor, sıkıştırılıyor)...'
                                : 'Sanitizing image (stripping EXIF, normalizing orientation, compressing)...')
                            : l10n.nutritionAiAnalyzingStatus,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ] else if (acquiredImage != null && estimate == null) ...[
                // Image prepared state (distinguished from AI recognition)
                Container(
                  key: const ValueKey('ai_image_prepared_banner'),
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: tokens?.mutedSurface ?? colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: tokens?.borderOutline ?? colorScheme.outlineVariant,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.check_circle_outline_rounded,
                        color: colorScheme.primary,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          showMockDisclaimer
                              ? l10n.nutritionAiImagePreparationStatus
                              : (languageCode == 'tr'
                                  ? 'Fotoğraf analiz için hazır. Aşağıdaki butona dokunarak kalori ve makro analizini başlatabilirsiniz.'
                                  : 'Photo is ready for analysis. Tap below to start calorie and macro analysis.'),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurface,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        key: const ValueKey('ai_discard_button'),
                        onPressed: () {
                          imageController.cancel();
                          nutritionController.discardAiEstimate();
                          Navigator.of(context).pop();
                        },
                        child: Text(l10n.nutritionAiDiscardAction),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: FilledButton.icon(
                        key: const ValueKey('ai_start_analysis_button'),
                        onPressed: () =>
                            nutritionController.startAiPhotoAnalysis(
                          sourceType: acquiredImage.source ==
                                  ImageAcquisitionSource.camera
                              ? 'Camera'
                              : 'Gallery',
                          targetCategory: MealCategory.dinner,
                          acquiredImage: acquiredImage,
                        ),
                        icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                        label: Text(
                          languageCode == 'tr'
                              ? 'Fotoğrafı Analiz Et'
                              : 'Analyze Photo',
                        ),
                      ),
                    ),
                  ],
                ),
              ] else if (estimate != null) ...[
                Text(
                  l10n.nutritionTargetMealCategoryLabel,
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final category in MealCategory.values)
                      ChoiceChip(
                        key: ValueKey('ai_target_category_${category.name}'),
                        label: Text(localizedMealCategoryName(l10n, category)),
                        selected: estimate.targetCategory == category,
                        onSelected: (_) =>
                            nutritionController.updateAiTargetCategory(category),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        l10n.nutritionAiDetectedFoodsTitle,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    TextButton.icon(
                      key: const ValueKey('ai_add_food_button'),
                      onPressed: () {
                        showModalBottomSheet<void>(
                          context: context,
                          isScrollControlled: true,
                          builder: (sheetCtx) => FoodSearchSheet(
                            initialCategory: estimate.targetCategory,
                            onFoodSelected: (selectedFood) {
                              nutritionController.addFoodToAiDraft(selectedFood);
                            },
                          ),
                        );
                      },
                      icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                      label: Text(
                        languageCode == 'tr' ? 'Yemek Ekle' : 'Add Food',
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: colorScheme.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (estimate.detectedItems.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: tokens?.mutedSurface ?? colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                      child: Text(
                        languageCode == 'tr'
                            ? 'Hiç ürün kalmadı. Onaylamak için en az bir yemek ekleyin.'
                            : 'No items remaining. Add at least one food to confirm.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                for (final draft in estimate.detectedItems) ...[
                  Container(
                    key: ValueKey('ai_detected_draft_${draft.id}'),
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: tokens?.cardSurface ?? colorScheme.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: !draft.isReadyToConfirm
                            ? colorScheme.error.withValues(alpha: 0.5)
                            : (tokens?.borderOutline ?? colorScheme.outlineVariant),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Row 1: Food Name + Match Status + Delete
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    draft.food.localizedName(languageCode),
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  if (draft.rawFoodNameEn != null &&
                                      draft.rawFoodNameEn != draft.food.nameEn) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      '${languageCode == 'tr' ? "Algılanan" : "Detected"}: '
                                      '${languageCode == 'tr' ? (draft.rawFoodNameTr ?? draft.rawFoodNameEn) : draft.rawFoodNameEn}',
                                      style: theme.textTheme.labelSmall?.copyWith(
                                        color: colorScheme.onSurfaceVariant,
                                        fontStyle: FontStyle.italic,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            // Match status chip
                            Container(
                              key: ValueKey('ai_match_status_badge_${draft.id}'),
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: draft.matchStatus == 'exact'
                                    ? colorScheme.primaryContainer
                                    : (draft.matchStatus == 'fuzzy'
                                        ? Colors.amber.withValues(alpha: 0.2)
                                        : colorScheme.errorContainer),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    draft.matchStatus == 'exact'
                                        ? Icons.check_circle_rounded
                                        : (draft.matchStatus == 'fuzzy'
                                            ? Icons.lightbulb_outline_rounded
                                            : Icons.warning_amber_rounded),
                                    size: 13,
                                    color: draft.matchStatus == 'exact'
                                        ? colorScheme.primary
                                        : (draft.matchStatus == 'fuzzy'
                                            ? Colors.amber.shade900
                                            : colorScheme.error),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    draft.localizedMatchStatus(languageCode),
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: draft.matchStatus == 'exact'
                                          ? colorScheme.onPrimaryContainer
                                          : (draft.matchStatus == 'fuzzy'
                                              ? Colors.amber.shade900
                                              : colorScheme.onErrorContainer),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 4),
                            // Delete item button
                            IconButton(
                              key: ValueKey('ai_draft_delete_${draft.id}'),
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                              onPressed: () => nutritionController.removeAiDraftItem(draft.id),
                              icon: const Icon(Icons.close_rounded, size: 20),
                              tooltip: languageCode == 'tr' ? 'Sil' : 'Remove',
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),

                        // Row 2: Preparation State Badge + Change Food Action
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            PopupMenuButton<String>(
                              key: ValueKey('ai_prep_state_badge_${draft.id}'),
                              tooltip: languageCode == 'tr' ? 'Hazırlanma Durumu' : 'Preparation State',
                              onSelected: (newState) {
                                nutritionController.updateAiDraftPreparationState(
                                  draftId: draft.id,
                                  preparationState: newState,
                                );
                              },
                              itemBuilder: (context) => [
                                for (final state in const [
                                  'raw',
                                  'cooked',
                                  'grilled',
                                  'fried',
                                  'steamed',
                                  'baked',
                                  'boiled',
                                  'roasted',
                                ])
                                  PopupMenuItem(
                                    value: state,
                                    child: Text(
                                      draft.copyWith(preparationState: state).localizedPreparationState(languageCode),
                                    ),
                                  ),
                              ],
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: tokens?.mutedSurface ?? colorScheme.surfaceContainerHighest,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: tokens?.borderOutline ?? colorScheme.outlineVariant,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.restaurant_outlined, size: 13, color: colorScheme.onSurfaceVariant),
                                    const SizedBox(width: 4),
                                    Text(
                                      draft.localizedPreparationState(languageCode),
                                      style: theme.textTheme.labelSmall?.copyWith(
                                        fontWeight: FontWeight.w600,
                                        color: colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                    const SizedBox(width: 2),
                                    Icon(Icons.arrow_drop_down, size: 16, color: colorScheme.onSurfaceVariant),
                                  ],
                                ),
                              ),
                            ),
                            InkWell(
                              key: ValueKey('ai_change_food_${draft.id}'),
                              borderRadius: BorderRadius.circular(8),
                              onTap: () {
                                showModalBottomSheet<void>(
                                  context: context,
                                  isScrollControlled: true,
                                  builder: (sheetCtx) => FoodSearchSheet(
                                    initialCategory: estimate.targetCategory,
                                    onFoodSelected: (selectedFood) {
                                      nutritionController.updateAiDraftCatalogMatch(
                                        draftId: draft.id,
                                        selectedFood: selectedFood,
                                      );
                                    },
                                  ),
                                );
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.swap_horiz_rounded, size: 14, color: colorScheme.primary),
                                    const SizedBox(width: 4),
                                    Text(
                                      languageCode == 'tr' ? 'Yemeği Değiştir' : 'Change Food',
                                      style: theme.textTheme.labelSmall?.copyWith(
                                        fontWeight: FontWeight.w700,
                                        color: colorScheme.primary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),

                        // Row 3: Match candidate suggestions
                        if (draft.matchCandidates.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                '${languageCode == 'tr' ? "Öneriler" : "Suggestions"}:',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              for (final candidate in draft.matchCandidates.take(3))
                                ActionChip(
                                  key: ValueKey('ai_candidate_chip_${draft.id}_${candidate.id}'),
                                  visualDensity: VisualDensity.compact,
                                  label: Text(
                                    candidate.localizedName(languageCode),
                                    style: theme.textTheme.labelSmall,
                                  ),
                                  onPressed: () {
                                    nutritionController.updateAiDraftCatalogMatch(
                                      draftId: draft.id,
                                      selectedFood: candidate,
                                      matchStatus: 'exact',
                                    );
                                  },
                                ),
                            ],
                          ),
                        ],

                        const SizedBox(height: 10),

                        // Row 4: Portion Controls
                        Row(
                          children: [
                            if (!draft.isPortionValid)
                              Container(
                                key: ValueKey('ai_portion_warning_${draft.id}'),
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                margin: const EdgeInsets.only(right: 8),
                                decoration: BoxDecoration(
                                  color: colorScheme.errorContainer,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  languageCode == 'tr' ? 'Porsiyon giriniz' : 'Specify portion',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: colorScheme.onErrorContainer,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            const Spacer(),
                            IconButton(
                              key: ValueKey('ai_draft_minus_${draft.id}'),
                              visualDensity: VisualDensity.compact,
                              onPressed: (draft.estimatedPortionGrams ?? 0) > 20
                                  ? () => nutritionController.updateAiDraftPortion(
                                        draftId: draft.id,
                                        newPortionGrams:
                                            (draft.estimatedPortionGrams ?? 0) - 20.0,
                                      )
                                  : null,
                              icon: const Icon(
                                Icons.remove_circle_outline_rounded,
                                size: 20,
                              ),
                            ),
                            Text(
                              draft.estimatedPortionGrams != null && draft.estimatedPortionGrams! > 0
                                  ? '${draft.estimatedPortionGrams!.toStringAsFixed(0)}g'
                                  : '---g',
                              key: ValueKey('ai_draft_grams_${draft.id}'),
                              style: theme.textTheme.labelMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: !draft.isPortionValid ? colorScheme.error : null,
                              ),
                            ),
                            IconButton(
                              key: ValueKey('ai_draft_plus_${draft.id}'),
                              visualDensity: VisualDensity.compact,
                              onPressed: () => nutritionController.updateAiDraftPortion(
                                draftId: draft.id,
                                newPortionGrams: (draft.estimatedPortionGrams != null && draft.estimatedPortionGrams! > 0)
                                    ? draft.estimatedPortionGrams! + 20.0
                                    : 100.0,
                              ),
                              icon: const Icon(
                                Icons.add_circle_outline_rounded,
                                size: 20,
                              ),
                            ),
                          ],
                        ),

                        // Row 5: Item Macronutrients preview
                        const SizedBox(height: 4),
                        Text(
                          draft.isReadyToConfirm
                              ? '${draft.estimatedNutrition.caloriesKcal.toStringAsFixed(1)} kcal • '
                                'P ${draft.estimatedNutrition.proteinGrams.toStringAsFixed(1)}g • '
                                'C ${draft.estimatedNutrition.carbsGrams.toStringAsFixed(1)}g • '
                                'F ${draft.estimatedNutrition.fatGrams.toStringAsFixed(1)}g'
                              : (languageCode == 'tr'
                                  ? 'Besin değerleri onay için porsiyon ve katalog eşleşmesi bekliyor'
                                  : 'Nutrition pending portion and catalog match'),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: draft.isReadyToConfirm
                                ? colorScheme.onSurfaceVariant
                                : colorScheme.error,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 6),

                // Total Estimated Nutrition Card
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: tokens?.mutedSurface ??
                        colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${l10n.nutritionCalculatedMacrosTitle}: '
                        '${estimate.totalEstimatedNutrition.caloriesKcal.toStringAsFixed(1)} kcal • '
                        '${l10n.homeMacroProtein}: ${estimate.totalEstimatedNutrition.proteinGrams.toStringAsFixed(1)} g • '
                        '${l10n.homeMacroCarbs}: ${estimate.totalEstimatedNutrition.carbsGrams.toStringAsFixed(1)} g • '
                        '${l10n.homeMacroFat}: ${estimate.totalEstimatedNutrition.fatGrams.toStringAsFixed(1)} g',
                        key: const ValueKey('ai_total_estimated_macros'),
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        languageCode == 'tr'
                            ? 'Besin değerleri doğrulanmış katalog verilerinden kesin olarak hesaplanmıştır.'
                            : 'Nutrition calculated strictly from verified food catalog metrics.',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Action Buttons
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        key: const ValueKey('ai_discard_button'),
                        onPressed: () {
                          imageController.cancel();
                          nutritionController.discardAiEstimate();
                          Navigator.of(context).pop();
                        },
                        child: Text(l10n.nutritionAiDiscardAction),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: FilledButton.icon(
                        key: const ValueKey('ai_confirm_save_button'),
                        onPressed: estimate.canConfirm
                            ? () async {
                                imageController.cancel();
                                final confirmed = await nutritionController.confirmAndSaveAiEstimate();
                                if (confirmed && context.mounted) {
                                  Navigator.of(context).pop();
                                }
                              }
                            : null,
                        icon: const Icon(Icons.check_circle_outline_rounded),
                        label: Text(l10n.nutritionAiConfirmSaveAction),
                      ),
                    ),
                  ],
                ),
                if (!estimate.canConfirm) ...[
                  const SizedBox(height: 6),
                  Center(
                    child: Text(
                      languageCode == 'tr'
                          ? 'Onaylamak için tüm ürünlerin porsiyonunu ve katalog eşleşmesini tamamlayın.'
                          : 'All items must have a valid portion and matched catalog item before confirming.',
                      key: const ValueKey('ai_confirm_disabled_hint'),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}
