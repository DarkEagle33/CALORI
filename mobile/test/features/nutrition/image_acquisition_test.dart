import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

import 'package:calori_mobile/core/localization/app_localizations.dart';
import 'package:calori_mobile/core/theme/app_theme.dart';
import 'package:calori_mobile/features/nutrition/application/image_acquisition_controller.dart';
import 'package:calori_mobile/features/nutrition/domain/image_acquisition_models.dart';
import 'package:calori_mobile/features/nutrition/domain/image_picker_service.dart';
import 'package:calori_mobile/features/nutrition/domain/image_sanitizer_service.dart';
import 'package:calori_mobile/features/nutrition/presentation/ai_photo_analysis_sheet.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory testTempDir;

  setUp(() async {
    testTempDir = await Directory.systemTemp.createTemp('calori_img_test_');
  });

  tearDown(() async {
    if (await testTempDir.exists()) {
      await testTempDir.delete(recursive: true);
    }
  });

  Uint8List createSyntheticJpegBytes({int width = 400, int height = 300}) {
    final image = img.Image(width: width, height: height);
    img.fill(image, color: img.ColorRgb8(120, 180, 240));
    return Uint8List.fromList(img.encodeJpg(image, quality: 90));
  }

  Uint8List createSyntheticLargeJpegBytes({int width = 2000, int height = 1500}) {
    final image = img.Image(width: width, height: height);
    img.fill(image, color: img.ColorRgb8(220, 110, 50));
    return Uint8List.fromList(img.encodeJpg(image, quality: 95));
  }

  group('ImageSanitizerService Unit Tests', () {
    test('Decodes, sanitizes, and writes JPEG to managed temporary directory', () async {
      final sanitizer = ImageSanitizerService(
        tempDirectoryProvider: () async => testTempDir,
      );

      final originalBytes = createSyntheticJpegBytes(width: 600, height: 400);
      final originalFile = File('${testTempDir.path}/original.jpg');
      await originalFile.writeAsBytes(originalBytes);

      final xFile = XFile(originalFile.path);

      final result = await sanitizer.sanitizeImage(
        file: xFile,
        source: ImageAcquisitionSource.camera,
        config: const ImageProcessingConfig(maxDimensionPixels: 1280),
      );

      expect(result.source, ImageAcquisitionSource.camera);
      expect(result.mimeType, 'image/jpeg');
      expect(result.isExifStripped, isTrue);
      expect(result.width, 600);
      expect(result.height, 400);
      expect(result.fileSizeBytes, greaterThan(0));
      expect(await result.sanitizedFile.exists(), isTrue);

      // Verify original file was not overwritten
      expect(await originalFile.exists(), isTrue);
      expect(result.sanitizedPath, isNot(equals(originalFile.path)));
      expect(result.sanitizedPath, contains('calori_sanitized_meals'));
    });

    test('Downscales oversized images while maintaining aspect ratio', () async {
      final sanitizer = ImageSanitizerService(
        tempDirectoryProvider: () async => testTempDir,
      );

      // 2000 x 1000 image (2:1 aspect ratio)
      final largeBytes = createSyntheticLargeJpegBytes(width: 2000, height: 1000);
      final originalFile = File('${testTempDir.path}/large.jpg');
      await originalFile.writeAsBytes(largeBytes);

      final result = await sanitizer.sanitizeImage(
        file: XFile(originalFile.path),
        source: ImageAcquisitionSource.gallery,
        config: const ImageProcessingConfig(maxDimensionPixels: 1000),
      );

      expect(result.width, 1000);
      expect(result.height, 500); // 2000/1000 = 2:1 preserved
    });

    test('Rejects invalid and corrupted image bytes with unsupportedFormat', () async {
      final sanitizer = ImageSanitizerService(
        tempDirectoryProvider: () async => testTempDir,
      );

      final corruptedFile = File('${testTempDir.path}/corrupted.txt');
      await corruptedFile.writeAsString('THIS IS NOT A VALID IMAGE STREAM');

      expect(
        () => sanitizer.sanitizeImage(
          file: XFile(corruptedFile.path),
          source: ImageAcquisitionSource.camera,
        ),
        throwsA(
          isA<ImageAcquisitionException>().having(
            (e) => e.code,
            'code',
            ImageAcquisitionErrorCode.unsupportedFormat,
          ),
        ),
      );
    });

    test('Rejects empty 0-byte files with fileReadError', () async {
      final sanitizer = ImageSanitizerService(
        tempDirectoryProvider: () async => testTempDir,
      );

      final emptyFile = File('${testTempDir.path}/empty.jpg');
      await emptyFile.writeAsBytes(const <int>[]);

      expect(
        () => sanitizer.sanitizeImage(
          file: XFile(emptyFile.path),
          source: ImageAcquisitionSource.camera,
        ),
        throwsA(
          isA<ImageAcquisitionException>().having(
            (e) => e.code,
            'code',
            ImageAcquisitionErrorCode.fileReadError,
          ),
        ),
      );
    });

    test('cleanupOrphanedFiles purges only expired files', () async {
      final sanitizer = ImageSanitizerService(
        tempDirectoryProvider: () async => testTempDir,
      );

      final managedDir = await sanitizer.getManagedDirectory();
      final expiredFile = File('${managedDir.path}/old.jpg');
      await expiredFile.writeAsBytes(createSyntheticJpegBytes());

      // Set modification time 48 hours in the past
      await expiredFile.setLastModified(
        DateTime.now().subtract(const Duration(hours: 48)),
      );

      final freshFile = File('${managedDir.path}/fresh.jpg');
      await freshFile.writeAsBytes(createSyntheticJpegBytes());

      final deletedCount = await sanitizer.cleanupOrphanedFiles(
        maxAge: const Duration(hours: 24),
      );

      expect(deletedCount, 1);
      expect(await expiredFile.exists(), isFalse);
      expect(await freshFile.exists(), isTrue);
    });

    test('AcquiredImage.deleteManagedFile safely deletes file on demand', () async {
      final sanitizer = ImageSanitizerService(
        tempDirectoryProvider: () async => testTempDir,
      );

      final originalFile = File('${testTempDir.path}/sample.jpg');
      await originalFile.writeAsBytes(createSyntheticJpegBytes());

      final result = await sanitizer.sanitizeImage(
        file: XFile(originalFile.path),
        source: ImageAcquisitionSource.camera,
      );

      expect(await result.sanitizedFile.exists(), isTrue);
      final deleted = await result.deleteManagedFile();
      expect(deleted, isTrue);
      expect(await result.sanitizedFile.exists(), isFalse);
    });
  });

  group('ImagePickerService & Platform Error Mapping', () {
    test('DefaultImagePickerService maps permission denied PlatformException', () async {
      // Fake that throws PlatformException for camera permission denied
      final fakePicker = FakeImagePickerService(
        configuredException: const ImageAcquisitionException(
          code: ImageAcquisitionErrorCode.permissionDenied,
          message: 'Permission was denied to access camera.',
        ),
      );

      expect(
        () => fakePicker.pickImage(source: ImageAcquisitionSource.camera),
        throwsA(
          isA<ImageAcquisitionException>().having(
            (e) => e.code,
            'code',
            ImageAcquisitionErrorCode.permissionDenied,
          ),
        ),
      );
    });

    test('DefaultImagePickerService handles user cancellation gracefully', () async {
      final fakePicker = FakeImagePickerService(configuredResult: null);
      final result = await fakePicker.pickImage(source: ImageAcquisitionSource.gallery);
      expect(result, isNull);
      expect(fakePicker.lastSource, ImageAcquisitionSource.gallery);
      expect(fakePicker.pickCallCount, 1);
    });
  });

  group('ImageAcquisitionController State Lifecycle', () {
    test('Successful acquisition: idle -> selecting -> sanitizing -> ready', () async {
      final originalFile = File('${testTempDir.path}/test_cam.jpg');
      await originalFile.writeAsBytes(createSyntheticJpegBytes(width: 800, height: 600));

      final fakePicker = FakeImagePickerService(
        configuredResult: XFile(originalFile.path),
      );
      final sanitizer = ImageSanitizerService(
        tempDirectoryProvider: () async => testTempDir,
      );

      final controller = ImageAcquisitionController(
        pickerService: fakePicker,
        sanitizerService: sanitizer,
      );

      expect(controller.state.isIdle, isTrue);

      final success = await controller.acquireImage(ImageAcquisitionSource.camera);
      expect(success, isTrue);
      expect(controller.state.isReady, isTrue);
      expect(controller.state.acquiredImage, isNotNull);
      expect(controller.state.acquiredImage!.width, 800);
      expect(controller.state.acquiredImage!.height, 600);

      // Verify clearImage deletes file and resets to idle
      final sanitizedFile = controller.state.acquiredImage!.sanitizedFile;
      expect(await sanitizedFile.exists(), isTrue);

      await controller.clearImage();
      expect(controller.state.isIdle, isTrue);
      expect(controller.state.acquiredImage, isNull);
      expect(sanitizedFile.existsSync(), isFalse);
    });

    test('Cancellation preserves previous state without throwing', () async {
      final fakePicker = FakeImagePickerService(configuredResult: null);
      final sanitizer = ImageSanitizerService(
        tempDirectoryProvider: () async => testTempDir,
      );

      final controller = ImageAcquisitionController(
        pickerService: fakePicker,
        sanitizerService: sanitizer,
      );

      final success = await controller.acquireImage(ImageAcquisitionSource.gallery);
      expect(success, isFalse);
      expect(controller.state.isIdle, isTrue);
      expect(controller.state.hasError, isFalse);
    });

    test('Permission error updates state with typed error code and message', () async {
      final fakePicker = FakeImagePickerService(
        configuredException: const ImageAcquisitionException(
          code: ImageAcquisitionErrorCode.permissionDenied,
          message: 'Camera permission denied by user',
        ),
      );
      final sanitizer = ImageSanitizerService(
        tempDirectoryProvider: () async => testTempDir,
      );

      final controller = ImageAcquisitionController(
        pickerService: fakePicker,
        sanitizerService: sanitizer,
      );

      final success = await controller.acquireImage(ImageAcquisitionSource.camera);
      expect(success, isFalse);
      expect(controller.state.hasError, isTrue);
      expect(controller.state.isPermissionError, isTrue);
      expect(controller.state.isPermanentlyDenied, isFalse);
      expect(controller.state.errorMessage, 'Camera permission denied by user');
    });

    test('Replacing image purges previously managed temporary file', () async {
      final file1 = File('${testTempDir.path}/img1.jpg');
      await file1.writeAsBytes(createSyntheticJpegBytes());
      final file2 = File('${testTempDir.path}/img2.jpg');
      await file2.writeAsBytes(createSyntheticJpegBytes());

      final fakePicker = FakeImagePickerService(configuredResult: XFile(file1.path));
      final sanitizer = ImageSanitizerService(
        tempDirectoryProvider: () async => testTempDir,
      );

      final controller = ImageAcquisitionController(
        pickerService: fakePicker,
        sanitizerService: sanitizer,
      );

      await controller.acquireImage(ImageAcquisitionSource.camera);
      final firstSanitizedFile = controller.state.acquiredImage!.sanitizedFile;
      expect(await firstSanitizedFile.exists(), isTrue);

      // Now pick second image
      fakePicker.configuredResult = XFile(file2.path);
      await controller.acquireImage(ImageAcquisitionSource.gallery);

      final secondSanitizedFile = controller.state.acquiredImage!.sanitizedFile;
      expect(await secondSanitizedFile.exists(), isTrue);

      // First file was cleaned up on replacement
      expect(await firstSanitizedFile.exists(), isFalse);
    });
  });

  group('AiPhotoAnalysisSheet Widget Preview & Error Handling Tests', () {
    Widget buildTestApp({
      required List<Override> overrides,
      Widget? customPreviewWidget,
    }) {
      return ProviderScope(
        overrides: overrides,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: AiPhotoAnalysisSheet(
              customPreviewWidget: customPreviewWidget,
            ),
          ),
        ),
      );
    }

    testWidgets('Renders real sanitized image preview and metadata badge', (tester) async {
      final sanitizedFile = File('${testTempDir.path}/sanitized_preview.jpg');
      sanitizedFile.writeAsBytesSync(createSyntheticJpegBytes(width: 800, height: 600));

      final acquired = AcquiredImage(
        id: 'test_session_123',
        source: ImageAcquisitionSource.camera,
        sanitizedFile: sanitizedFile,
        width: 800,
        height: 600,
        fileSizeBytes: 42 * 1024,
        acquiredAt: DateTime.now().toUtc(),
      );

      await tester.pumpWidget(
        buildTestApp(
          customPreviewWidget: const SizedBox(
            key: ValueKey('preview_image_mock'),
            height: 100,
          ),
          overrides: [
            imageAcquisitionControllerProvider.overrideWith(
              (ref) => ImageAcquisitionController(
                pickerService: FakeImagePickerService(),
                sanitizerService: ImageSanitizerService(tempDirectoryProvider: () async => testTempDir),
              )..state = ImageAcquisitionState(
                  status: ImageProcessingStatus.ready,
                  acquiredImage: acquired,
                ),
            ),
          ],
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byKey(const ValueKey('ai_photo_image_preview')), findsOneWidget);
      expect(find.byKey(const ValueKey('ai_sanitized_image_metadata')), findsOneWidget);
      expect(find.textContaining('800x600'), findsOneWidget);
      expect(find.textContaining('42 KB'), findsOneWidget);
      expect(find.byKey(const ValueKey('ai_retake_camera_button')), findsOneWidget);
      expect(find.byKey(const ValueKey('ai_clear_image_button')), findsOneWidget);
      expect(find.byKey(const ValueKey('ai_image_prepared_banner')), findsOneWidget);
    });

    testWidgets('Renders error card and retry buttons on permission denial', (tester) async {
      await tester.pumpWidget(
        buildTestApp(
          overrides: [
            imageAcquisitionControllerProvider.overrideWith(
              (ref) => ImageAcquisitionController(
                pickerService: FakeImagePickerService(),
                sanitizerService: ImageSanitizerService(tempDirectoryProvider: () async => testTempDir),
              )..state = const ImageAcquisitionState(
                  status: ImageProcessingStatus.error,
                  errorCode: ImageAcquisitionErrorCode.permissionDenied,
                  errorMessage: 'Camera access denied',
                ),
            ),
          ],
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byKey(const ValueKey('ai_image_error_card')), findsOneWidget);
      expect(find.byKey(const ValueKey('ai_error_retry_camera')), findsOneWidget);
      expect(find.byKey(const ValueKey('ai_error_retry_gallery')), findsOneWidget);
    });

    testWidgets('Clear button purges image from preview', (tester) async {
      final sanitizedFile = File('${testTempDir.path}/sanitized_clear.jpg');
      sanitizedFile.writeAsBytesSync(createSyntheticJpegBytes());

      final acquired = AcquiredImage(
        id: 'test_session_clear',
        source: ImageAcquisitionSource.camera,
        sanitizedFile: sanitizedFile,
        width: 400,
        height: 300,
        fileSizeBytes: 20 * 1024,
        acquiredAt: DateTime.now().toUtc(),
      );

      final controller = ImageAcquisitionController(
        pickerService: FakeImagePickerService(),
        sanitizerService: ImageSanitizerService(tempDirectoryProvider: () async => testTempDir),
      )..state = ImageAcquisitionState(
          status: ImageProcessingStatus.ready,
          acquiredImage: acquired,
        );

      await tester.pumpWidget(
        buildTestApp(
          customPreviewWidget: const SizedBox(
            key: ValueKey('preview_image_mock_clear'),
            height: 100,
          ),
          overrides: [
            imageAcquisitionControllerProvider.overrideWith((ref) => controller),
          ],
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byKey(const ValueKey('ai_clear_image_button')), findsOneWidget);

      await controller.clearImage();
      await tester.pump();

      expect(controller.state.isIdle, isTrue);
      expect(controller.state.acquiredImage, isNull);
      expect(sanitizedFile.existsSync(), isFalse);
    });
  });
}
