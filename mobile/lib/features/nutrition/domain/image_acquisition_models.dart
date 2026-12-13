import 'dart:io';
import 'package:flutter/foundation.dart';

/// Source of an acquired meal image.
enum ImageAcquisitionSource {
  camera,
  gallery,
}

/// Status of image acquisition and local sanitization.
enum ImageProcessingStatus {
  idle,
  selecting,
  sanitizing,
  ready,
  error,
}

/// Configurable image processing limits with documented engineering defaults.
///
/// These parameters are intentionally configurable to allow optimization
/// based on device constraints and future vision model token/bandwidth requirements.
@immutable
class ImageProcessingConfig {
  const ImageProcessingConfig({
    this.maxDimensionPixels = 1280,
    this.targetMaxBytes = 600 * 1024, // 600 KB
    this.initialCompressionQuality = 85,
    this.minCompressionQuality = 60,
    this.outputMimeType = 'image/jpeg',
  }) : assert(maxDimensionPixels > 0, 'maxDimensionPixels must be positive'),
       assert(targetMaxBytes > 0, 'targetMaxBytes must be positive'),
       assert(
         initialCompressionQuality >= 1 && initialCompressionQuality <= 100,
         'initialCompressionQuality must be between 1 and 100',
       ),
       assert(
         minCompressionQuality >= 1 &&
             minCompressionQuality <= initialCompressionQuality,
         'minCompressionQuality must be between 1 and initialCompressionQuality',
       );

  /// Maximum allowed dimension (width or height) in pixels.
  ///
  /// Engineering default: 1280px. Preserves fine visual food textures (rice grains,
  /// seeds, grill marks) while drastically reducing memory footprint and transfer latency.
  final int maxDimensionPixels;

  /// Target maximum payload size in bytes.
  ///
  /// Engineering default: 600 KB. Provides an optimal compromise between high visual
  /// clarity for plate decomposition and low bandwidth/cost on mobile networks.
  final int targetMaxBytes;

  /// Initial JPEG compression quality (1-100).
  ///
  /// Engineering default: 85. Standard high-quality photographic setting.
  final int initialCompressionQuality;

  /// Minimum JPEG compression quality during progressive compression step-down.
  ///
  /// Engineering default: 60. Prevents compression artifacts from degrading food recognition.
  final int minCompressionQuality;

  /// Canonical MIME type produced by the sanitization pipeline.
  final String outputMimeType;

  ImageProcessingConfig copyWith({
    int? maxDimensionPixels,
    int? targetMaxBytes,
    int? initialCompressionQuality,
    int? minCompressionQuality,
    String? outputMimeType,
  }) {
    return ImageProcessingConfig(
      maxDimensionPixels: maxDimensionPixels ?? this.maxDimensionPixels,
      targetMaxBytes: targetMaxBytes ?? this.targetMaxBytes,
      initialCompressionQuality:
          initialCompressionQuality ?? this.initialCompressionQuality,
      minCompressionQuality:
          minCompressionQuality ?? this.minCompressionQuality,
      outputMimeType: outputMimeType ?? this.outputMimeType,
    );
  }
}

/// Strongly typed exception for image acquisition and sanitization failures.
class ImageAcquisitionException implements Exception {
  const ImageAcquisitionException({
    required this.code,
    required this.message,
    this.underlyingError,
  });

  final ImageAcquisitionErrorCode code;
  final String message;
  final dynamic underlyingError;

  @override
  String toString() => 'ImageAcquisitionException($code): $message';
}

/// Specific error codes for image acquisition failures.
enum ImageAcquisitionErrorCode {
  permissionDenied,
  permissionPermanentlyDenied,
  unsupportedFormat,
  fileReadError,
  processingError,
  cancelled,
  platformError,
}

/// Typed representation of a locally acquired and sanitized image.
///
/// Holds a reference to an application-managed temporary file on disk rather than
/// storing raw uncompressed bytes in memory.
@immutable
class AcquiredImage {
  const AcquiredImage({
    required this.id,
    required this.source,
    required this.sanitizedFile,
    required this.width,
    required this.height,
    required this.fileSizeBytes,
    this.mimeType = 'image/jpeg',
    this.isExifStripped = true,
    required this.acquiredAt,
  });

  /// Unique identifier for this image session.
  final String id;

  /// Whether the image originated from the device camera or photo gallery.
  final ImageAcquisitionSource source;

  /// Application-managed temporary file containing the sanitized JPEG bytes.
  final File sanitizedFile;

  /// Absolute file path on the local filesystem.
  String get sanitizedPath => sanitizedFile.path;

  /// Standard MIME type.
  final String mimeType;

  /// Image width in pixels after normalization and resizing.
  final int width;

  /// Image height in pixels after normalization and resizing.
  final int height;

  /// Final sanitized file size on disk in bytes.
  final int fileSizeBytes;

  /// Confirmation that EXIF, GPS, and device metadata were stripped.
  final bool isExifStripped;

  /// Timestamp when the image was acquired and sanitized.
  final DateTime acquiredAt;

  /// Deletes the managed temporary file safely from disk.
  Future<bool> deleteManagedFile() async {
    try {
      if (sanitizedFile.existsSync()) {
        sanitizedFile.deleteSync();
        return true;
      }
      return false;
    } catch (_) {
      try {
        if (await sanitizedFile.exists()) {
          await sanitizedFile.delete();
          return true;
        }
        return false;
      } catch (_) {
        return false;
      }
    }
  }

  @override
  String toString() =>
      'AcquiredImage(id: $id, source: $source, ${width}x$height, ${fileSizeBytes}B, path: $sanitizedPath)';
}
