import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import 'image_acquisition_models.dart';

/// Clean interface abstraction for platform camera and photo gallery selection.
abstract class ImagePickerService {
  /// Prompts the user to capture an image via the device camera or select one from the gallery.
  ///
  /// Returns `null` if the user cancels selection without choosing an image.
  /// Throws [ImageAcquisitionException] on permission denials or platform failures.
  Future<XFile?> pickImage({required ImageAcquisitionSource source});
}

/// Production implementation of [ImagePickerService] backed by the official `image_picker` plugin.
class DefaultImagePickerService implements ImagePickerService {
  DefaultImagePickerService({ImagePicker? picker})
      : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  Future<XFile?> pickImage({required ImageAcquisitionSource source}) async {
    final imageSource = source == ImageAcquisitionSource.camera
        ? ImageSource.camera
        : ImageSource.gallery;

    try {
      final pickedFile = await _picker.pickImage(
        source: imageSource,
        requestFullMetadata: false, // Minimizes unnecessary system metadata loading
      );
      return pickedFile;
    } on PlatformException catch (e) {
      final codeLower = e.code.toLowerCase();
      final msgLower = (e.message ?? '').toLowerCase();

      if (codeLower.contains('camera_access_denied') ||
          codeLower.contains('photo_access_denied') ||
          msgLower.contains('denied') ||
          msgLower.contains('permission')) {
        if (codeLower.contains('permanently') ||
            msgLower.contains('permanently') ||
            codeLower.contains('restricted')) {
          throw ImageAcquisitionException(
            code: ImageAcquisitionErrorCode.permissionPermanentlyDenied,
            message: 'Permission was permanently denied. Please enable access in Settings.',
            underlyingError: e,
          );
        }
        throw ImageAcquisitionException(
          code: ImageAcquisitionErrorCode.permissionDenied,
          message: 'Permission was denied to access ${source.name}.',
          underlyingError: e,
        );
      }

      throw ImageAcquisitionException(
        code: ImageAcquisitionErrorCode.platformError,
        message: 'Platform failed while picking image: ${e.message ?? e.code}',
        underlyingError: e,
      );
    } catch (e) {
      if (e is ImageAcquisitionException) {
        rethrow;
      }
      throw ImageAcquisitionException(
        code: ImageAcquisitionErrorCode.platformError,
        message: 'Unexpected failure while picking image: $e',
        underlyingError: e,
      );
    }
  }
}

/// Testable fake implementation of [ImagePickerService] for unit and widget tests.
class FakeImagePickerService implements ImagePickerService {
  FakeImagePickerService({
    this.configuredResult,
    this.configuredException,
  });

  XFile? configuredResult;
  Exception? configuredException;

  ImageAcquisitionSource? lastSource;
  int pickCallCount = 0;

  @override
  Future<XFile?> pickImage({required ImageAcquisitionSource source}) async {
    pickCallCount++;
    lastSource = source;

    if (configuredException != null) {
      throw configuredException!;
    }
    return configuredResult;
  }
}
