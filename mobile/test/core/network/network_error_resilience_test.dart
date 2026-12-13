import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:calori_mobile/core/config/app_environment_config.dart';
import 'package:calori_mobile/core/network/api_exceptions.dart';
import 'package:calori_mobile/core/network/calori_api_client.dart';
import 'package:calori_mobile/features/activity/domain/remote_activity_repository.dart';
import 'package:calori_mobile/features/nutrition/domain/remote_nutrition_repository.dart';
import 'package:calori_mobile/features/workout/domain/remote_workout_repository.dart';

void main() {
  const testConfig = AppEnvironmentConfig(
    apiBaseUrl: 'http://127.0.0.1:8000',
    receiveTimeout: Duration(milliseconds: 100),
    connectTimeout: Duration(milliseconds: 50),
    enableRequestLogging: false,
  );

  group('Network Transport Resilience & Exception Mapping', () {
    test('SocketException with connection refused maps to CaloriNetworkException', () async {
      final mockClient = MockClient((request) async {
        throw const SocketException(
          'OS Error: Connection refused, errno = 111',
          osError: OSError('Connection refused', 111),
          address: null,
          port: 8000,
        );
      });

      final client = CaloriApiClient(
        config: testConfig,
        httpClient: mockClient,
        tokenProvider: () async => 'test-token',
      );

      expect(
        () => client.get('/test'),
        throwsA(isA<CaloriNetworkException>().having(
          (e) => e.message,
          'message',
          contains('Cannot connect to backend server'),
        )),
      );
    });

    test('DNS failure (Failed host lookup) maps to CaloriNetworkException', () async {
      final mockClient = MockClient((request) async {
        throw const SocketException(
          'Failed host lookup: "api.calori.invalid"',
        );
      });

      final client = CaloriApiClient(
        config: testConfig,
        httpClient: mockClient,
        tokenProvider: () async => 'test-token',
      );

      expect(
        () => client.get('/test'),
        throwsA(isA<CaloriNetworkException>().having(
          (e) => e.message,
          'message',
          contains('Cannot connect to backend server: Failed host lookup'),
        )),
      );
    });

    test('TimeoutException maps to CaloriTimeoutException with configured duration', () async {
      final mockClient = MockClient((request) async {
        await Future.delayed(const Duration(milliseconds: 200));
        return http.Response('{}', 200);
      });

      final client = CaloriApiClient(
        config: testConfig,
        httpClient: mockClient,
        tokenProvider: () async => 'test-token',
      );

      expect(
        () => client.get(
          '/slow-endpoint',
          timeout: const Duration(milliseconds: 30),
        ),
        throwsA(isA<CaloriTimeoutException>().having(
          (e) => e.duration,
          'duration',
          equals(const Duration(milliseconds: 30)),
        )),
      );
    });

    test('ClientException (connection closed prematurely) maps to CaloriNetworkException', () async {
      final mockClient = MockClient((request) async {
        throw http.ClientException('Connection closed before full header was received');
      });

      final client = CaloriApiClient(
        config: testConfig,
        httpClient: mockClient,
        tokenProvider: () async => 'test-token',
      );

      expect(
        () => client.get('/broken-stream'),
        throwsA(isA<CaloriNetworkException>().having(
          (e) => e.message,
          'message',
          contains('Network error: Connection closed before full header was received'),
        )),
      );
    });
  });

  group('HTTP Status Code Resilience & Error Body Parsing', () {
    test('HTTP 500 Internal Server Error throws CaloriServerException', () async {
      final mockClient = MockClient((request) async {
        return http.Response(
          '{"detail": "Database connection pool exhausted"}',
          500,
          headers: {'content-type': 'application/json'},
        );
      });

      final client = CaloriApiClient(
        config: testConfig,
        httpClient: mockClient,
        tokenProvider: () async => 'test-token',
      );

      expect(
        () => client.get('/failing-endpoint'),
        throwsA(isA<CaloriServerException>()
            .having((e) => e.statusCode, 'statusCode', 500)
            .having((e) => e.message, 'message', 'Database connection pool exhausted')),
      );
    });

    test('HTTP 502 / 503 Gateway / Unavailable throws CaloriServerException', () async {
      for (final code in [502, 503, 504]) {
        final mockClient = MockClient((request) async {
          return http.Response('Bad Gateway or Proxy Timeout', code);
        });

        final client = CaloriApiClient(
          config: testConfig,
          httpClient: mockClient,
          tokenProvider: () async => 'test-token',
        );

        expect(
          () => client.get('/proxy-error'),
          throwsA(isA<CaloriServerException>().having((e) => e.statusCode, 'statusCode', code)),
        );
      }
    });

    test('HTTP 401 Unauthorized propagates CaloriUnauthorizedException', () async {
      final mockClient = MockClient((request) async {
        return http.Response(
          '{"detail": "Could not validate credentials", "code": "token_expired"}',
          401,
          headers: {'content-type': 'application/json'},
        );
      });

      final client = CaloriApiClient(
        config: testConfig,
        httpClient: mockClient,
        tokenProvider: () async => 'expired-token',
      );

      expect(
        () => client.get('/auth-check'),
        throwsA(isA<CaloriUnauthorizedException>()
            .having((e) => e.statusCode, 'statusCode', 401)
            .having((e) => e.errorCode, 'errorCode', 'token_expired')),
      );
    });

    test('HTTP 403 Forbidden propagates CaloriForbiddenException', () async {
      final mockClient = MockClient((request) async {
        return http.Response('{"detail": "Permission denied"}', 403);
      });

      final client = CaloriApiClient(
        config: testConfig,
        httpClient: mockClient,
        tokenProvider: () async => 'valid-token',
      );

      expect(
        () => client.get('/admin-only'),
        throwsA(isA<CaloriForbiddenException>().having((e) => e.statusCode, 'statusCode', 403)),
      );
    });
  });

  group('Idempotency & Mutation Safety (Zero Unsafe Automated Retries)', () {
    test('POST requests are executed exactly once and do not perform blind retries on failure', () async {
      int postCallCount = 0;
      final mockClient = MockClient((request) async {
        if (request.method == 'POST') {
          postCallCount++;
          throw const SocketException('Connection dropped during POST upload');
        }
        return http.Response('{}', 200);
      });

      final client = CaloriApiClient(
        config: testConfig,
        httpClient: mockClient,
        tokenProvider: () async => 'test-token',
      );

      await expectLater(
        () => client.post('/workouts/sessions', body: {'title': 'Leg Day'}),
        throwsA(isA<CaloriNetworkException>()),
      );

      // Verify that the mutating call was attempted strictly once to prevent duplicate creation
      expect(postCallCount, equals(1));
    });
  });

  group('Repository Anti-Mock / Error Propagation Verification', () {
    test('RemoteWorkoutRepository never falls back to mock data on network error', () async {
      final mockClient = MockClient((request) async {
        throw const SocketException('Backend unreachable');
      });

      final client = CaloriApiClient(
        config: testConfig,
        httpClient: mockClient,
        tokenProvider: () async => 'test-token',
      );

      final repo = RemoteWorkoutRepository(client);

      // Fetching history must fail loudly with CaloriNetworkException, NOT return empty or mock list
      expect(
        () => repo.getCompletedSessions(),
        throwsA(isA<CaloriNetworkException>()),
      );
    });

    test('RemoteNutritionRepository never falls back to mock data on network error', () async {
      final mockClient = MockClient((request) async {
        throw const SocketException('Backend unreachable');
      });

      final client = CaloriApiClient(
        config: testConfig,
        httpClient: mockClient,
        tokenProvider: () async => 'test-token',
      );

      final repo = RemoteNutritionRepository(client);

      // Daily summary fetch must throw CaloriNetworkException
      expect(
        () => repo.getDailySummary('2026-04-10'),
        throwsA(isA<CaloriNetworkException>()),
      );
    });

    test('RemoteDailyActivityRepository never falls back to mock data on network error', () async {
      final mockClient = MockClient((request) async {
        throw const SocketException('Backend unreachable');
      });

      final client = CaloriApiClient(
        config: testConfig,
        httpClient: mockClient,
        tokenProvider: () async => 'test-token',
      );

      final repo = RemoteDailyActivityRepository(client);

      expect(
        () => repo.getActivities(),
        throwsA(isA<CaloriNetworkException>()),
      );
    });
  });
}
