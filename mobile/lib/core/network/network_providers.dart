import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../features/auth/application/auth_controller.dart';
import '../../features/profile/application/user_api_key_controller.dart';
import '../config/app_config.dart';
import '../config/app_environment_config.dart';
import 'api_exceptions.dart';
import 'calori_api_client.dart';

/// Target destination for repository data access.
enum RepositoryTargetType {
  /// Local in-memory mock repository (only permitted in debug builds with development mode explicitly active).
  localMock,

  /// Live remote REST API communicating with the CALORI FastAPI backend.
  remoteApi,

  /// Unauthenticated state where protected repository access is blocked and user must sign in.
  /// (Strict rule: unauthenticated users never fall back to local mock).
  unauthenticatedBlock,
}

/// Evaluates the repository selection rules according to the mandatory CALORI matrix:
///
/// | Build   | Development Mode | Authenticated | Target Repository |
/// |---------|------------------|---------------|-------------------|
/// | Debug   | Enabled          | Not required  | Local mock        |
/// | Debug   | Disabled         | Yes           | Remote API        |
/// | Debug   | Disabled         | No            | Unauthenticated   |
/// | Release | Always disabled  | Yes           | Remote API        |
/// | Release | Always disabled  | No            | Unauthenticated   |
RepositoryTargetType resolveRepositoryTarget({
  required bool isReleaseMode,
  required bool isDevelopmentModeEnabled,
  required bool isAuthenticated,
}) {
  // Gate: Development mode is strictly prohibited in release builds
  final effectiveDevMode = !isReleaseMode && isDevelopmentModeEnabled;

  if (effectiveDevMode) {
    return RepositoryTargetType.localMock;
  }

  if (isAuthenticated) {
    return RepositoryTargetType.remoteApi;
  }

  // Never fall back to mock repository when unauthenticated in production/disabled dev mode
  return RepositoryTargetType.unauthenticatedBlock;
}

/// Provider for application environment and network configuration.
final appEnvironmentConfigProvider = Provider<AppEnvironmentConfig>((ref) {
  return AppEnvironmentConfig.current();
});

/// Provider for the shared underlying [http.Client].
final httpClientProvider = Provider<http.Client>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return client;
});

/// Provider for dynamic auth token resolution.
final authTokenProvider = Provider<AuthTokenProvider>((ref) {
  final authRepository = ref.watch(authRepositoryProvider);
  final envConfig = ref.watch(appEnvironmentConfigProvider);

  return () async {
    final token = await authRepository.getAccessToken();
    if (token == null || token.isEmpty) {
      return null;
    }

    // Security check 1: Never use the Supabase anon/publishable key as a bearer token
    if (envConfig.supabase.isConfigured && token == envConfig.supabase.anonKey) {
      throw const CaloriAuthenticationException(
        'CRITICAL SECURITY VIOLATION: Supabase anon key cannot be used as an authentication bearer token.',
      );
    }

    // Security check 2: Never allow development mock token in release mode
    if (kReleaseMode && token.startsWith('dev-mock')) {
      throw const CaloriEnvironmentConfigurationException(
        'CRITICAL SECURITY VIOLATION: Development mock token cannot be used in release mode.',
      );
    }

    return token;
  };
});

/// Provider for [CaloriApiClient].
final caloriApiClientProvider = Provider<CaloriApiClient>((ref) {
  final config = ref.watch(appEnvironmentConfigProvider);
  final client = ref.watch(httpClientProvider);
  final tokenProvider = ref.watch(authTokenProvider);

  return CaloriApiClient(
    config: config,
    httpClient: client,
    tokenProvider: tokenProvider,
    userAiApiKeyProvider: UserApiKeyStorage.loadKey,
  );
});

/// Provider exposing the current repository target type for Riverpod repository switching.
final repositoryTargetTypeProvider = Provider<RepositoryTargetType>((ref) {
  final isDevMode = ref.watch(caloriDevelopmentModeProvider);
  final authState = ref.watch(authControllerProvider);

  return resolveRepositoryTarget(
    isReleaseMode: kReleaseMode,
    isDevelopmentModeEnabled: isDevMode,
    isAuthenticated: authState.isAuthenticated,
  );
});

/// Exception thrown when protected repository access is attempted without authentication.
class CaloriUnauthenticatedRepositoryAccessException extends CaloriApiException {
  const CaloriUnauthenticatedRepositoryAccessException([
    String repositoryName = 'protected repository',
  ]) : super(
          'Access to protected repository "$repositoryName" was blocked because the user is unauthenticated. Local mock fallback is prohibited when Development Mode is disabled or running in release builds.',
        );
}
