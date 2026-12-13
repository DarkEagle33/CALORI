import 'dart:convert';
import 'package:calori_mobile/core/config/app_environment_config.dart';
import 'package:calori_mobile/core/config/supabase_config.dart';
import 'package:calori_mobile/core/network/api_exceptions.dart';
import 'package:calori_mobile/core/network/network_providers.dart';
import 'package:calori_mobile/features/auth/application/auth_controller.dart';
import 'package:calori_mobile/features/auth/domain/auth_models.dart';
import 'package:calori_mobile/features/auth/domain/auth_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

class StubHttpClient extends http.BaseClient {
  StubHttpClient(this._handler);
  final Future<http.StreamedResponse> Function(http.BaseRequest request) _handler;
  final List<http.BaseRequest> dispatchedRequests = [];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    dispatchedRequests.add(request);
    return _handler(request);
  }
}

class FakeAuthRepoWithToken implements AuthRepository {
  FakeAuthRepoWithToken(this.token, {this.user});
  final String? token;
  final AuthSessionUser? user;

  @override
  AuthSessionUser? get currentUser => user;

  @override
  Stream<AuthSessionUser?> get authStateChanges => Stream.value(user);

  @override
  Future<String?> getAccessToken() async => token;

  @override
  Future<AuthSessionUser?> restoreSession() async => user;

  @override
  Future<AuthResult> signUp({required String email, required String password}) async {
    return AuthResult.failure(AuthFailureReason.unknown);
  }

  @override
  Future<AuthResult> signIn({required String email, required String password}) async {
    return AuthResult.failure(AuthFailureReason.unknown);
  }

  @override
  Future<void> signOut() async {}

  @override
  Future<AuthResult> resetPassword({required String email}) async {
    return AuthResult.failure(AuthFailureReason.unknown);
  }
}

void main() {
  group('Auth Token & CaloriApiClient Integration Tests', () {
    const supabaseConfig = SupabaseConfig(
      url: 'https://test-project.supabase.co',
      anonKey: 'supabase_public_anon_key_123',
    );

    const envConfig = AppEnvironmentConfig(
      apiBaseUrl: 'http://127.0.0.1:8000',
      supabase: supabaseConfig,
    );

    test('Valid Supabase session injects actual access token as Bearer header', () async {
      http.BaseRequest? capturedRequest;
      final stubHttp = StubHttpClient((req) async {
        capturedRequest = req;
        return http.StreamedResponse(
          Stream.value(utf8.encode('{"user_id": "real-user-123"}')),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final fakeRepo = FakeAuthRepoWithToken(
        'real_supabase_access_token_jwt',
        user: const AuthSessionUser(
          id: 'real-user-123',
          email: 'user@calori.app',
          isDevelopmentMockUser: false,
        ),
      );

      final container = ProviderContainer(
        overrides: [
          appEnvironmentConfigProvider.overrideWithValue(envConfig),
          authRepositoryProvider.overrideWithValue(fakeRepo),
          httpClientProvider.overrideWithValue(stubHttp),
        ],
      );
      addTearDown(container.dispose);

      final apiClient = container.read(caloriApiClientProvider);
      final response = await apiClient.get('/profile/me', requiresAuth: true)
          as Map<String, dynamic>?;

      expect(response?['user_id'], 'real-user-123');
      expect(capturedRequest, isNotNull);
      expect(
        capturedRequest!.headers['Authorization'],
        'Bearer real_supabase_access_token_jwt',
      );
    });

    test('Missing session blocks protected requests locally without network roundtrip', () async {
      final stubHttp = StubHttpClient((req) async {
        return http.StreamedResponse(const Stream.empty(), 200);
      });

      final fakeRepo = FakeAuthRepoWithToken(null, user: null);

      final container = ProviderContainer(
        overrides: [
          appEnvironmentConfigProvider.overrideWithValue(envConfig),
          authRepositoryProvider.overrideWithValue(fakeRepo),
          httpClientProvider.overrideWithValue(stubHttp),
        ],
      );
      addTearDown(container.dispose);

      final apiClient = container.read(caloriApiClientProvider);

      expect(
        () => apiClient.get('/profile/me', requiresAuth: true),
        throwsA(isA<CaloriAuthenticationException>().having(
          (e) => e.message,
          'message',
          contains('Missing active authentication session for protected request'),
        )),
      );

      // Verify no network request was dispatched
      expect(stubHttp.dispatchedRequests.isEmpty, isTrue);
    });

    test('Public requests succeed without session or Authorization header', () async {
      http.BaseRequest? capturedRequest;
      final stubHttp = StubHttpClient((req) async {
        capturedRequest = req;
        return http.StreamedResponse(
          Stream.value(utf8.encode('{"status": "healthy"}')),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final fakeRepo = FakeAuthRepoWithToken(null, user: null);

      final container = ProviderContainer(
        overrides: [
          appEnvironmentConfigProvider.overrideWithValue(envConfig),
          authRepositoryProvider.overrideWithValue(fakeRepo),
          httpClientProvider.overrideWithValue(stubHttp),
        ],
      );
      addTearDown(container.dispose);

      final apiClient = container.read(caloriApiClientProvider);
      final response = await apiClient.get('/health', requiresAuth: false)
          as Map<String, dynamic>?;

      expect(response?['status'], 'healthy');
      expect(capturedRequest, isNotNull);
      expect(capturedRequest!.headers.containsKey('Authorization'), isFalse);
    });

    test('CRITICAL SECURITY: Rejects Supabase anon key if mistakenly returned as bearer token', () async {
      final stubHttp = StubHttpClient((req) async {
        return http.StreamedResponse(const Stream.empty(), 200);
      });

      // Simulating a bug where repo returns the anonKey as user token
      final fakeRepo = FakeAuthRepoWithToken(supabaseConfig.anonKey);

      final container = ProviderContainer(
        overrides: [
          appEnvironmentConfigProvider.overrideWithValue(envConfig),
          authRepositoryProvider.overrideWithValue(fakeRepo),
          httpClientProvider.overrideWithValue(stubHttp),
        ],
      );
      addTearDown(container.dispose);

      final apiClient = container.read(caloriApiClientProvider);

      expect(
        () => apiClient.get('/nutrition/entries', requiresAuth: true),
        throwsA(isA<CaloriAuthenticationException>().having(
          (e) => e.message,
          'message',
          contains('Supabase anon key cannot be used as an authentication bearer token'),
        )),
      );

      expect(stubHttp.dispatchedRequests.isEmpty, isTrue);
    });
  });
}
