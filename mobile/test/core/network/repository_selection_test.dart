import 'package:flutter_test/flutter_test.dart';
import 'package:calori_mobile/core/network/network_providers.dart';

void main() {
  group('Repository Selection Matrix & Development Mode Safety Tests', () {
    test('Row 1: Debug Build + Dev Mode Enabled -> Returns Local Mock regardless of auth', () {
      final targetUnauth = resolveRepositoryTarget(
        isReleaseMode: false,
        isDevelopmentModeEnabled: true,
        isAuthenticated: false,
      );
      expect(targetUnauth, RepositoryTargetType.localMock);

      final targetAuth = resolveRepositoryTarget(
        isReleaseMode: false,
        isDevelopmentModeEnabled: true,
        isAuthenticated: true,
      );
      expect(targetAuth, RepositoryTargetType.localMock);
    });

    test('Row 2: Debug Build + Dev Mode Disabled + Authenticated -> Returns Remote API', () {
      final target = resolveRepositoryTarget(
        isReleaseMode: false,
        isDevelopmentModeEnabled: false,
        isAuthenticated: true,
      );
      expect(target, RepositoryTargetType.remoteApi);
    });

    test('Row 3: Debug Build + Dev Mode Disabled + Unauthenticated -> BLOCKS; NEVER falls back to Mock', () {
      final target = resolveRepositoryTarget(
        isReleaseMode: false,
        isDevelopmentModeEnabled: false,
        isAuthenticated: false,
      );
      expect(target, RepositoryTargetType.unauthenticatedBlock);
      expect(target, isNot(RepositoryTargetType.localMock));
    });

    test('Row 4: Release Build + Authenticated -> Returns Remote API regardless of Dev Mode flag', () {
      // Dev mode flag is forced to false in release builds, but test defensive matrix
      final targetWithDevTrue = resolveRepositoryTarget(
        isReleaseMode: true,
        isDevelopmentModeEnabled: true, // Should be ignored in release!
        isAuthenticated: true,
      );
      expect(targetWithDevTrue, RepositoryTargetType.remoteApi);

      final targetWithDevFalse = resolveRepositoryTarget(
        isReleaseMode: true,
        isDevelopmentModeEnabled: false,
        isAuthenticated: true,
      );
      expect(targetWithDevFalse, RepositoryTargetType.remoteApi);
    });

    test('Row 5: Release Build + Unauthenticated -> BLOCKS; NEVER falls back to Mock', () {
      final target = resolveRepositoryTarget(
        isReleaseMode: true,
        isDevelopmentModeEnabled: false,
        isAuthenticated: false,
      );
      expect(target, RepositoryTargetType.unauthenticatedBlock);
      expect(target, isNot(RepositoryTargetType.localMock));

      // Even if dev flag was mistakenly set true, in release it MUST block
      final targetDefensive = resolveRepositoryTarget(
        isReleaseMode: true,
        isDevelopmentModeEnabled: true,
        isAuthenticated: false,
      );
      expect(targetDefensive, RepositoryTargetType.unauthenticatedBlock);
      expect(targetDefensive, isNot(RepositoryTargetType.localMock));
    });

    test('CaloriUnauthenticatedRepositoryAccessException provides clear actionable message', () {
      final exception = CaloriUnauthenticatedRepositoryAccessException('NutritionRepository');
      expect(
        exception.toString(),
        contains('Access to protected repository "NutritionRepository" was blocked because the user is unauthenticated'),
      );
      expect(
        exception.toString(),
        contains('Local mock fallback is prohibited when Development Mode is disabled or running in release builds'),
      );
    });
  });
}
