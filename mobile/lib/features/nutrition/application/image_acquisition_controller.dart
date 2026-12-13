import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/image_acquisition_models.dart';
import '../domain/image_picker_service.dart';
import '../domain/image_sanitizer_service.dart';

/// Immutable state for the local image acquisition and sanitization workflow.
@immutable
class ImageAcquisitionState {
  const ImageAcquisitionState({
    this.status = ImageProcessingStatus.idle,
    this.acquiredImage,
    this.errorMessage,
    this.errorCode,
    this.config = const ImageProcessingConfig(),
  });

  final ImageProcessingStatus status;
  final AcquiredImage? acquiredImage;
  final String? errorMessage;
  final ImageAcquisitionErrorCode? errorCode;
  final ImageProcessingConfig config;

  bool get isIdle => status == ImageProcessingStatus.idle;
  bool get isSelecting => status == ImageProcessingStatus.selecting;
  bool get isSanitizing => status == ImageProcessingStatus.sanitizing;
  bool get isReady => status == ImageProcessingStatus.ready && acquiredImage != null;
  bool get hasError => status == ImageProcessingStatus.error;

  bool get isPermissionError =>
      errorCode == ImageAcquisitionErrorCode.permissionDenied ||
      errorCode == ImageAcquisitionErrorCode.permissionPermanentlyDenied;

  bool get isPermanentlyDenied =>
      errorCode == ImageAcquisitionErrorCode.permissionPermanentlyDenied;

  ImageAcquisitionState copyWith({
    ImageProcessingStatus? status,
    AcquiredImage? acquiredImage,
    bool clearAcquiredImage = false,
    String? errorMessage,
    bool clearError = false,
    ImageAcquisitionErrorCode? errorCode,
    ImageProcessingConfig? config,
  }) {
    return ImageAcquisitionState(
      status: status ?? this.status,
      acquiredImage: clearAcquiredImage
          ? null
          : (acquiredImage ?? this.acquiredImage),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      errorCode: clearError ? null : (errorCode ?? this.errorCode),
      config: config ?? this.config,
    );
  }
}

/// Controller coordinating platform image selection, sanitization, and temporary file lifecycle.
class ImageAcquisitionController extends StateNotifier<ImageAcquisitionState> {
  ImageAcquisitionController({
    required this.pickerService,
    required this.sanitizerService,
    ImageProcessingConfig config = const ImageProcessingConfig(),
  }) : super(ImageAcquisitionState(config: config));

  final ImagePickerService pickerService;
  final ImageSanitizerService sanitizerService;

  /// Prompts the user to capture or pick an image and runs it through the sanitization pipeline.
  Future<bool> acquireImage(ImageAcquisitionSource source) async {
    state = state.copyWith(
      status: ImageProcessingStatus.selecting,
      clearError: true,
    );

    try {
      final pickedFile = await pickerService.pickImage(source: source);
      if (pickedFile == null) {
        // User cancelled selection
        state = state.copyWith(
          status: state.acquiredImage != null
              ? ImageProcessingStatus.ready
              : ImageProcessingStatus.idle,
        );
        return false;
      }

      state = state.copyWith(status: ImageProcessingStatus.sanitizing);

      // Clean up previous image file if replacing
      final previous = state.acquiredImage;
      if (previous != null) {
        await previous.deleteManagedFile();
      }

      final sanitized = await sanitizerService.sanitizeImage(
        file: pickedFile,
        source: source,
        config: state.config,
      );

      state = state.copyWith(
        status: ImageProcessingStatus.ready,
        acquiredImage: sanitized,
        clearError: true,
      );
      return true;
    } on ImageAcquisitionException catch (e) {
      state = state.copyWith(
        status: ImageProcessingStatus.error,
        errorMessage: e.message,
        errorCode: e.code,
      );
      return false;
    } catch (e) {
      state = state.copyWith(
        status: ImageProcessingStatus.error,
        errorMessage: 'An unexpected error occurred while processing the image: $e',
        errorCode: ImageAcquisitionErrorCode.processingError,
      );
      return false;
    }
  }

  /// Updates the runtime processing configuration (max dimensions, target bytes, quality).
  void updateConfig(ImageProcessingConfig config) {
    state = state.copyWith(config: config);
  }

  /// Clears the currently selected and sanitized image, deleting its temporary file.
  Future<void> clearImage() async {
    final current = state.acquiredImage;
    if (current != null) {
      await current.deleteManagedFile();
    }
    state = state.copyWith(
      status: ImageProcessingStatus.idle,
      clearAcquiredImage: true,
      clearError: true,
    );
  }

  /// Cancels the workflow and purges any active temporary image files.
  Future<void> cancel() async {
    await clearImage();
  }

  @override
  void dispose() {
    state.acquiredImage?.deleteManagedFile();
    super.dispose();
  }
}

/// Provider for the platform [ImagePickerService].
final imagePickerServiceProvider = Provider<ImagePickerService>((ref) {
  return DefaultImagePickerService();
});

/// Provider for the [ImageSanitizerService].
final imageSanitizerServiceProvider = Provider<ImageSanitizerService>((ref) {
  return ImageSanitizerService();
});

/// StateNotifierProvider for [ImageAcquisitionController].
final imageAcquisitionControllerProvider =
    StateNotifierProvider<ImageAcquisitionController, ImageAcquisitionState>((ref) {
  final picker = ref.watch(imagePickerServiceProvider);
  final sanitizer = ref.watch(imageSanitizerServiceProvider);
  return ImageAcquisitionController(
    pickerService: picker,
    sanitizerService: sanitizer,
  );
});
