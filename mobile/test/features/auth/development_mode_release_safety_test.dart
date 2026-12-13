import 'package:calori_mobile/core/config/app_config.dart';
import 'package:calori_mobile/core/config/supabase_client_manager.dart';
import 'package:calori_mobile/core/config/supabase_config.dart';
import 'package:calori_mobile/core/network/network_providers.dart';
import 'package:calori_mobile/features/auth/application/auth_controller.dart';
import 'package:calori_mobile/features/auth/domain/auth_models.dart';
import 'package:calori_mobile/features/auth/domain/auth_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Development Mode & Release Safety Verification Tests', () {
    test('Debug build with Development Mode enabled runs 100% offline without credentials', () async {
      // Unconfigured SupabaseConfig in dev mode
      const unconfigured = SupabaseConfig(url: '', anonKey: '');
      expect(unconfigured.isConfigured, isFalse);

      // SupabaseClientManager.initialize skips gracefully in Dev Mode
      final client = await SupabaseClientManager.initialize(
        config: unconfigured,
        isDevelopmentMode: true,
      );
      expect(client, isNull);

      final container = ProviderContainer(
        overrides: [
          caloriDevelopmentModeProvider.overrideWithValue(true),
        ],
      );
      addTearDown(container.dispose);

      final authRepo = container.read(authRepositoryProvider);
      expect(authRepo, isA<DevelopmentMockAuthRepository>());
      expect(authRepo.currentUser?.id, CaloriAppConfig.developmentUserId);
      expect(authRepo.currentUser?.isDevelopmentMockUser, isTrue);

      final target = container.read(repositoryTargetTypeProvider);
      expect(target, RepositoryTargetType.localMock);
    });

    test('Debug build with Development Mode disabled strictly blocks mock authentication', () {
      final container = ProviderContainer(
        overrides: [
          caloriDevelopmentModeProvider.overrideWithValue(false),
        ],
      );
      addTearDown(container.dispose);

      final authRepo = container.read(authRepositoryProvider);
      expect(authRepo, isNot(isA<DevelopmentMockAuthRepository>()));
      expect(authRepo, isA<UnconnectedSupabaseAuthRepository>());
      expect(authRepo.currentUser, isNull);

      final authState = container.read(authControllerProvider);
      expect(authState.isAuthenticated, isFalse);

      final target = container.read(repositoryTargetTypeProvider);
      expect(target, RepositoryTargetType.unauthenticatedBlock);
    });

    test('Release safety gate prevents Development Mode activation even if dart-define=true', () {
      expect(
        CaloriAppConfig.evaluateDevelopmentMode(
          isReleaseMode: true,
          developmentModeRequested: true,
        ),
        isFalse,
      );

      expect(
        CaloriAppConfig.evaluateDevelopmentMode(
          isReleaseMode: true,
          developmentModeRequested: false,
        ),
        isFalse,
      );
    });

    test('Release mode repository selection strictly enforces remoteApi or unauthenticatedBlock', () {
      // 1. Release + Authenticated -> remoteApi
      expect(
        resolveRepositoryTarget(
          isReleaseMode: true,
          isDevelopmentModeEnabled: false,
          isAuthenticated: true,
        ),
        RepositoryTargetType.remoteApi,
      );

      // 2. Release + Unauthenticated -> unauthenticatedBlock (never localMock)
      expect(
        resolveRepositoryTarget(
          isReleaseMode: true,
          isDevelopmentModeEnabled: false,
          isAuthenticated: false,
        ),
        RepositoryTargetType.unauthenticatedBlock,
      );

      // 3. Release + Misconfigured DevMode=true -> STILL unauthenticatedBlock or remoteApi (never localMock)
      expect(
        resolveRepositoryTarget(
          isReleaseMode: true,
          isDevelopmentModeEnabled: true,
          isAuthenticated: false,
        ),
        RepositoryTargetType.unauthenticatedBlock,
      );
      expect(
        resolveRepositoryTarget(
          isReleaseMode: true,
          isDevelopmentModeEnabled: true,
          isAuthenticated: true,
        ),
        RepositoryTargetType.remoteApi,
      );
    });

    test('UnconnectedSupabaseAuthRepository never returns fake production sessions', () async {
      final repo = UnconnectedSupabaseAuthRepository();

      expect(repo.currentUser, isNull);
      expect(await repo.getAccessToken(), isNull);
      expect(await repo.restoreSession(), isNull);

      final signUpRes = await repo.signUp(
        email: 'attacker@calori.app',
        password: 'Password123',
      );
      expect(signUpRes.isSuccess, isFalse);
      expect(signUpRes.failureReason, AuthFailureReason.supabaseNotConfigured);

      final signInRes = await repo.signIn(
        email: 'attacker@calori.app',
        password: 'Password123',
      );
      expect(signInRes.isSuccess, isFalse);
      expect(signInRes.failureReason, AuthFailureReason.supabaseNotConfigured);
    });

    test('AuthSessionUser distinctly identifies development mock users vs live users', () {
      const devUser = AuthSessionUser(
        id: 'dev-001',
        email: 'alex@calori.local',
        isDevelopmentMockUser: true,
      );
      const liveUser = AuthSessionUser(
        id: 'real-uuid-456',
        email: 'real@gmail.com',
        isDevelopmentMockUser: false,
      );

      expect(devUser.isDevelopmentMockUser, isTrue);
      expect(liveUser.isDevelopmentMockUser, isFalse);
      expect(devUser, isNot(equals(liveUser)));
    });
  });
}
