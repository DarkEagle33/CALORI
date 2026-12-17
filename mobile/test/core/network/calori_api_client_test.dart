import 'dart:async';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:calori_mobile/core/config/app_environment_config.dart';
import 'package:calori_mobile/core/network/api_exceptions.dart';
import 'package:calori_mobile/core/network/calori_api_client.dart';

/// Test HTTP Client implementing [http.Client] that records requests and returns stubbed responses.
class MockHttpClient extends http.BaseClient {
  MockHttpClient(this._handler);

  final FutureOr<http.StreamedResponse> Function(http.BaseRequest request) _handler;

  final List<http.BaseRequest> recordedRequests = [];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    recordedRequests.add(request);
    return _handler(request);
  }
}

void main() {
  group('CaloriApiClient Tests', () {
    const config = AppEnvironmentConfig(
      apiBaseUrl: 'http://127.0.0.1:8000',
      apiVersion: 'v1',
      receiveTimeout: Duration(milliseconds: 500),
      enableRequestLogging: true,
    );

    const testToken = 'jwt_secret_token_abc';

    test('Constructs full URL with base, version prefix, and query parameters', () async {
      http.BaseRequest? capturedRequest;
      final mockClient = MockHttpClient((req) async {
        capturedRequest = req;
        return http.StreamedResponse(
          Stream.value(utf8.encode('{"status": "ok"}')),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final apiClient = CaloriApiClient(
        config: config,
        httpClient: mockClient,
        tokenProvider: () async => testToken,
      );

      final result = await apiClient.get(
        '/nutrition/foods',
        queryParameters: {'query': 'oatmeal', 'limit': '10', 'empty': null},
      ) as Map<String, dynamic>?;

      expect(result?['status'], 'ok');
      expect(capturedRequest, isNotNull);
      final uri = capturedRequest!.url;
      expect(uri.scheme, 'http');
      expect(uri.host, '127.0.0.1');
      expect(uri.port, 8000);
      expect(uri.path, '/api/v1/nutrition/foods');
      expect(uri.queryParameters, {'query': 'oatmeal', 'limit': '10'});
      expect(uri.queryParameters.containsKey('empty'), isFalse);
    });

    test('Injects Bearer token when tokenProvider returns a token', () async {
      http.BaseRequest? capturedRequest;
      final mockClient = MockHttpClient((req) async {
        capturedRequest = req;
        return http.StreamedResponse(
          Stream.value(utf8.encode('{"user_id": "123"}')),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final apiClient = CaloriApiClient(
        config: config,
        httpClient: mockClient,
        tokenProvider: () async => 'jwt_secret_token_abc',
      );

      await apiClient.get('/profile/me');

      expect(capturedRequest, isNotNull);
      expect(
        capturedRequest!.headers['Authorization'],
        'Bearer jwt_secret_token_abc',
      );
    });

    test('Rejects protected requests locally when tokenProvider is null', () async {
      final mockClient = MockHttpClient((req) async {
        return http.StreamedResponse(const Stream.empty(), 200);
      });

      final apiClient = CaloriApiClient(
        config: config,
        httpClient: mockClient,
        tokenProvider: null,
      );

      expect(
        () => apiClient.get('/protected/resource', requiresAuth: true),
        throwsA(isA<CaloriAuthenticationException>()),
      );
      expect(mockClient.recordedRequests.isEmpty, isTrue);
    });

    test('Rejects protected requests locally when token is null or empty', () async {
      final mockClient = MockHttpClient((req) async {
        return http.StreamedResponse(const Stream.empty(), 200);
      });

      final apiClientNull = CaloriApiClient(
        config: config,
        httpClient: mockClient,
        tokenProvider: () async => null,
      );

      expect(
        () => apiClientNull.get('/protected/resource', requiresAuth: true),
        throwsA(isA<CaloriAuthenticationException>()),
      );

      final apiClientEmpty = CaloriApiClient(
        config: config,
        httpClient: mockClient,
        tokenProvider: () async => '   ',
      );

      expect(
        () => apiClientEmpty.get('/protected/resource', requiresAuth: true),
        throwsA(isA<CaloriAuthenticationException>()),
      );

      // Verify no network request was sent
      expect(mockClient.recordedRequests.isEmpty, isTrue);
    });

    test('Omits Authorization header when requiresAuth is false and proceeds without token', () async {
      http.BaseRequest? capturedRequest;
      final mockClient = MockHttpClient((req) async {
        capturedRequest = req;
        return http.StreamedResponse(
          Stream.value(utf8.encode('{"status": "public"}')),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final apiClient = CaloriApiClient(
        config: config,
        httpClient: mockClient,
        tokenProvider: null,
      );

      final result = await apiClient.get('/health', requiresAuth: false)
          as Map<String, dynamic>?;

      expect(result?['status'], 'public');
      expect(capturedRequest, isNotNull);
      expect(capturedRequest!.headers.containsKey('Authorization'), isFalse);
    });

    test('Handles POST, PUT, PATCH, and DELETE methods with payloads', () async {
      final mockClient = MockHttpClient((req) async {
        if (req.method == 'DELETE') {
          return http.StreamedResponse(const Stream.empty(), 204);
        }
        return http.StreamedResponse(
          Stream.value(utf8.encode('{"echo": true}')),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final apiClient = CaloriApiClient(
        config: config,
        httpClient: mockClient,
        tokenProvider: () async => testToken,
      );

      // POST
      final postRes = await apiClient.post(
        '/nutrition/entries',
        body: {'food_id': 'f1', 'grams': 100},
      ) as Map<String, dynamic>?;
      expect(postRes?['echo'], isTrue);

      // PUT
      final putRes = await apiClient.put(
        '/profile/me',
        body: {'display_name': 'Tester'},
      ) as Map<String, dynamic>?;
      expect(putRes?['echo'], isTrue);

      // PATCH
      final patchRes = await apiClient.patch(
        '/settings',
        body: {'language': 'tr'},
      ) as Map<String, dynamic>?;
      expect(patchRes?['echo'], isTrue);

      // DELETE (204 No Content returns null)
      final deleteRes = await apiClient.delete('/nutrition/entries/e1');
      expect(deleteRes, isNull);
    });

    test('Maps HTTP 400, 401, 403, 404, 409, 429, and 500 status codes to typed exceptions', () async {
      Future<void> testErrorStatus(int status, Type expectedType) async {
        final mockClient = MockHttpClient((req) async {
          return http.StreamedResponse(
            Stream.value(utf8.encode('{"detail": "Error $status occurred"}')),
            status,
            headers: {'content-type': 'application/json'},
          );
        });

        final client = CaloriApiClient(
          config: config,
          httpClient: mockClient,
          tokenProvider: () async => testToken,
        );
        try {
          await client.get('/test');
          fail('Should have thrown $expectedType for status $status');
        } catch (e) {
          expect(e.runtimeType, expectedType);
          expect(e, isA<CaloriHttpException>());
          expect((e as CaloriHttpException).statusCode, status);
        }
      }

      await testErrorStatus(400, CaloriBadRequestException);
      await testErrorStatus(401, CaloriUnauthorizedException);
      await testErrorStatus(403, CaloriForbiddenException);
      await testErrorStatus(404, CaloriNotFoundException);
      await testErrorStatus(409, CaloriConflictException);
      await testErrorStatus(429, CaloriRateLimitException);
      await testErrorStatus(500, CaloriServerException);
      await testErrorStatus(502, CaloriServerException);
    });

    test('Parses Pydantic v2 validation errors on 422 Unprocessable Entity', () async {
      const pydanticErrorJson = '''
      {
        "detail": [
          {
            "loc": ["body", "portion_grams"],
            "msg": "Input should be greater than 0",
            "type": "greater_than",
            "input": -5.0
          },
          {
            "loc": ["body", "category"],
            "msg": "Input should be 'breakfast', 'lunch', 'dinner' or 'snacks'",
            "type": "enum"
          }
        ]
      }
      ''';

      final mockClient = MockHttpClient((req) async {
        return http.StreamedResponse(
          Stream.value(utf8.encode(pydanticErrorJson)),
          422,
          headers: {'content-type': 'application/json'},
        );
      });

      final apiClient = CaloriApiClient(
        config: config,
        httpClient: mockClient,
        tokenProvider: () async => testToken,
      );

      try {
        await apiClient.post('/nutrition/entries', body: {});
        fail('Should have thrown CaloriValidationException');
      } on CaloriValidationException catch (e) {
        expect(e.statusCode, 422);
        expect(e.errors.length, 2);
        expect(e.errors[0].field, 'portion_grams');
        expect(e.errors[0].location, ['body', 'portion_grams']);
        expect(e.errors[0].message, 'Input should be greater than 0');
        expect(e.errors[0].type, 'greater_than');
        expect(e.errors[1].field, 'category');
      }
    });

    test('Translates client timeouts to CaloriTimeoutException', () async {
      final mockClient = MockHttpClient((req) async {
        await Future<void>.delayed(const Duration(milliseconds: 200));
        return http.StreamedResponse(const Stream.empty(), 200);
      });

      const fastTimeoutConfig = AppEnvironmentConfig(
        apiBaseUrl: 'http://127.0.0.1:8000',
        receiveTimeout: Duration(milliseconds: 50),
      );

      final apiClient = CaloriApiClient(
        config: fastTimeoutConfig,
        httpClient: mockClient,
        tokenProvider: () async => testToken,
      );

      expect(
        () => apiClient.get('/timeout-endpoint'),
        throwsA(isA<CaloriTimeoutException>()),
      );
    });

    test('Translates connection/socket failure to CaloriNetworkException', () async {
      final mockClient = MockHttpClient((req) async {
        throw http.ClientException('Connection refused');
      });

      final apiClient = CaloriApiClient(
        config: config,
        httpClient: mockClient,
        tokenProvider: () async => testToken,
      );

      expect(
        () => apiClient.get('/offline-endpoint'),
        throwsA(isA<CaloriNetworkException>()),
      );
    });

    test('Translates token provider exceptions to CaloriAuthenticationException', () async {
      final mockClient = MockHttpClient((req) async {
        return http.StreamedResponse(const Stream.empty(), 200);
      });

      final apiClient = CaloriApiClient(
        config: config,
        httpClient: mockClient,
        tokenProvider: () async => throw StateError('Secure storage corrupted'),
      );

      expect(
        () => apiClient.get('/profile/me'),
        throwsA(isA<CaloriAuthenticationException>()),
      );
    });

    test('AppEnvironmentConfig validates base URL format and HTTPS requirements', () {
      // Valid URLs pass validation
      expect(
        () => AppEnvironmentConfig.validateBaseUrl('http://127.0.0.1:8000', isRelease: false),
        returnsNormally,
      );
      expect(
        () => AppEnvironmentConfig.validateBaseUrl('https://api.myproject.com', isRelease: true),
        returnsNormally,
      );

      // Insecure HTTP disbarred in release mode
      expect(
        () => AppEnvironmentConfig.validateBaseUrl('http://api.myproject.com', isRelease: true),
        throwsA(isA<CaloriEnvironmentConfigurationException>()),
      );

      // Malformed URLs throw configuration exception
      expect(
        () => AppEnvironmentConfig.validateBaseUrl('not-a-valid-url', isRelease: false),
        throwsA(isA<CaloriEnvironmentConfigurationException>()),
      );
    });

    test('Retries transient 502/503 cold-start responses and succeeds once backend wakes', () async {
      var attempts = 0;
      final mockClient = MockHttpClient((req) async {
        attempts += 1;
        if (attempts < 3) {
          return http.StreamedResponse(
            Stream.value(utf8.encode('{"detail": "Service waking up"}')),
            503,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.StreamedResponse(
          Stream.value(utf8.encode('{"awake": true}')),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final apiClient = CaloriApiClient(
        config: config,
        httpClient: mockClient,
        tokenProvider: () async => testToken,
      );

      final result = await apiClient.get('/profile/me') as Map<String, dynamic>?;
      expect(result?['awake'], isTrue);
      expect(attempts, 3);
    });

    test('warmUpBackend pings root /health and throttles redundant pings', () async {
      final mockClient = MockHttpClient((req) async {
        return http.StreamedResponse(
          Stream.value(utf8.encode('{"status": "ok"}')),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final apiClient = CaloriApiClient(
        config: config,
        httpClient: mockClient,
        tokenProvider: null,
      );

      final ok1 = await apiClient.warmUpBackend();
      final ok2 = await apiClient.warmUpBackend();

      expect(ok1, isTrue);
      expect(ok2, isTrue);
      expect(mockClient.recordedRequests.length, 1);
      expect(mockClient.recordedRequests.first.url.path, '/health');
      expect(
        mockClient.recordedRequests.first.headers.containsKey('Authorization'),
        isFalse,
      );
    });
  });
}
