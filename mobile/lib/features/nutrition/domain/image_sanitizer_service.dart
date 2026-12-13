import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import 'image_acquisition_models.dart';

/// Dedicated image sanitization service responsible for validating, normalizing,
/// stripping EXIF metadata, resizing, compressing, and managing temporary storage.
class ImageSanitizerService {
  ImageSanitizerService({
    Future<Directory> Function()? tempDirectoryProvider,
  }) : _tempDirectoryProvider = tempDirectoryProvider ?? getTemporaryDirectory;

  final Future<Directory> Function() _tempDirectoryProvider;

  static const String managedSubdirectory = 'calori_sanitized_meals';

  /// Sanitizes an acquired image file:
  /// 1. Reads raw bytes safely without altering original file.
  /// 2. Validates image decodeability.
  /// 3. Bakes EXIF orientation into pixel data.
  /// 4. Strips all EXIF, GPS, device, and maker metadata.
  /// 5. Resizes to configurable bounds while preserving aspect ratio.
  /// 6. Progressively compresses to JPEG within target byte limit.
  /// 7. Writes to an application-managed temporary file.
  Future<AcquiredImage> sanitizeImage({
    required XFile file,
    required ImageAcquisitionSource source,
    ImageProcessingConfig config = const ImageProcessingConfig(),
    String? customId,
  }) async {
    final Uint8List rawBytes;
    try {
      rawBytes = await file.readAsBytes();
    } catch (e) {
      throw ImageAcquisitionException(
        code: ImageAcquisitionErrorCode.fileReadError,
        message: 'Could not read selected image file: $e',
        underlyingError: e,
      );
    }

    if (rawBytes.isEmpty) {
      throw const ImageAcquisitionException(
        code: ImageAcquisitionErrorCode.fileReadError,
        message: 'Selected image file is empty (0 bytes).',
      );
    }

    // Decode image from memory
    img.Image? decoded;
    try {
      decoded = img.decodeImage(rawBytes);
    } catch (e) {
      throw ImageAcquisitionException(
        code: ImageAcquisitionErrorCode.unsupportedFormat,
        message: 'Image data corrupted or unsupported format: $e',
        underlyingError: e,
      );
    }

    if (decoded == null) {
      throw const ImageAcquisitionException(
        code: ImageAcquisitionErrorCode.unsupportedFormat,
        message: 'Failed to decode image. Format is not supported for food recognition.',
      );
    }

    // Normalize orientation: bakes any rotation/flip into actual pixel rows
    var processed = img.bakeOrientation(decoded);

    // Resize if dimensions exceed maxDimensionPixels
    final origWidth = processed.width;
    final origHeight = processed.height;
    final maxDim = config.maxDimensionPixels;

    if (origWidth > maxDim || origHeight > maxDim) {
      final int newWidth;
      final int newHeight;
      if (origWidth >= origHeight) {
        newWidth = maxDim;
        newHeight = (origHeight * maxDim / origWidth).round();
      } else {
        newHeight = maxDim;
        newWidth = (origWidth * maxDim / origHeight).round();
      }
      processed = img.copyResize(
        processed,
        width: newWidth,
        height: newHeight,
        interpolation: img.Interpolation.linear,
      );
    }

    // Progressive JPEG compression: starts at initial quality and decreases
    // if targetMaxBytes is exceeded, but never drops below minCompressionQuality.
    int currentQuality = config.initialCompressionQuality;
    Uint8List encodedJpg = img.encodeJpg(processed, quality: currentQuality);

    while (encodedJpg.lengthInBytes > config.targetMaxBytes &&
        currentQuality > config.minCompressionQuality) {
      currentQuality = (currentQuality - 10).clamp(
        config.minCompressionQuality,
        config.initialCompressionQuality,
      );
      encodedJpg = img.encodeJpg(processed, quality: currentQuality);
      if (currentQuality == config.minCompressionQuality) {
        break;
      }
    }

    // Save to managed temporary storage
    final sessionId = customId ??
        'meal_img_${DateTime.now().millisecondsSinceEpoch}_${(1000 + (DateTime.now().microsecond % 9000))}';
    final targetDir = await getManagedDirectory();
    final targetFile = File('${targetDir.path}/$sessionId.jpg');

    try {
      await targetFile.writeAsBytes(encodedJpg, flush: true);
    } catch (e) {
      throw ImageAcquisitionException(
        code: ImageAcquisitionErrorCode.processingError,
        message: 'Failed to write sanitized image to temporary storage: $e',
        underlyingError: e,
      );
    }

    return AcquiredImage(
      id: sessionId,
      source: source,
      sanitizedFile: targetFile,
      width: processed.width,
      height: processed.height,
      fileSizeBytes: encodedJpg.lengthInBytes,
      mimeType: config.outputMimeType,
      isExifStripped: true,
      acquiredAt: DateTime.now().toUtc(),
    );
  }

  /// Returns the application-managed temporary directory for sanitized meal images.
  Future<Directory> getManagedDirectory() async {
    final rootTemp = await _tempDirectoryProvider();
    final managed = Directory('${rootTemp.path}/$managedSubdirectory');
    if (!await managed.exists()) {
      await managed.create(recursive: true);
    }
    return managed;
  }

  /// Purges orphaned temporary image files older than [maxAge] (defaults to 24 hours).
  Future<int> cleanupOrphanedFiles({
    Duration maxAge = const Duration(hours: 24),
  }) async {
    var deletedCount = 0;
    try {
      final managed = await getManagedDirectory();
      if (!await managed.exists()) {
        return 0;
      }

      final now = DateTime.now();
      await for (final entity in managed.list()) {
        if (entity is File) {
          try {
            final stat = await entity.stat();
            if (now.difference(stat.modified) > maxAge) {
              await entity.delete();
              deletedCount++;
            }
          } catch (_) {}
        }
      }
    } catch (_) {}
    return deletedCount;
  }

  /// Purges all files in the managed temporary directory immediately.
  Future<void> purgeAllTempFiles() async {
    try {
      final managed = await getManagedDirectory();
      if (await managed.exists()) {
        await managed.delete(recursive: true);
      }
    } catch (_) {}
  }
}
