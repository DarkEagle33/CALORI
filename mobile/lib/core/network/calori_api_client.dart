import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../config/app_environment_config.dart';
import 'api_exceptions.dart';

/// Function signature for dynamically resolving an active authentication bearer token.
typedef AuthTokenProvider = Future<String?> Function();

/// Core HTTP client for interacting with the CALORI FastAPI backend.
///
/// Features:
/// - Uniform URL and path resolution against [AppEnvironmentConfig].
/// - Automatic `Authorization: Bearer <token>` injection via [AuthTokenProvider].
/// - Structured JSON serialization and deserialization.
/// - Standardized error translation into [CaloriApiException] hierarchy.
/// - Empty `204 No Content` response support.
/// - Sanitized request/response logging (tokens and passwords masked).
///
/// Timeout Semantics:
/// In Dart's `package:http.Client`, the request lifecycle is governed by a unified Future
/// timeout (`effectiveTimeout = timeout ?? config.receiveTimeout`) wrapping the complete
/// HTTP roundtrip. [AppEnvironmentConfig.connectTimeout] is informational and advisory;
/// socket-level connection establishment is not separately enforceable via `package:http`.
class CaloriApiClient {
  CaloriApiClient({
    required this.config,
    http.Client? httpClient,
    this.tokenProvider,
    this.userAiApiKeyProvider,
    this.maxColdStartRetries = 2,
    Duration? retryBaseDelay,
  })  : _httpClient = httpClient ?? http.Client(),
        _retryBaseDelay = retryBaseDelay ??
            (config.receiveTimeout < const Duration(seconds: 1)
                ? const Duration(milliseconds: 10)
                : const Duration(seconds: 2));

  final AppEnvironmentConfig config;
  final http.Client _httpClient;
  final AuthTokenProvider? tokenProvider;
  final AuthTokenProvider? userAiApiKeyProvider;

  /// Number of automatic retries for transient Render cold-start failures
  /// (HTTP 502/503/504, socket/connection errors, and idempotent GET timeouts).
  final int maxColdStartRetries;
  final Duration _retryBaseDelay;

  Future<bool>? _inFlightWarmUp;
  DateTime? _lastWarmUpSuccessAt;

  /// Silently pings the root `/health` endpoint to wake a sleeping backend
  /// (e.g. Render Free Tier spin-down) on app launch or resume.
  ///
  /// Deduplicates concurrent calls and skips redundant pings within 5 minutes
  /// of a successful response. Never throws.
  Future<bool> warmUpBackend({
    Duration timeout = const Duration(seconds: 65),
  }) {
    final lastOk = _lastWarmUpSuccessAt;
    if (lastOk != null &&
        DateTime.now().difference(lastOk) < const Duration(minutes: 5)) {
      return Future<bool>.value(true);
    }
    if (_inFlightWarmUp != null) {
      return _inFlightWarmUp!;
    }

    final future = _performWarmUp(timeout: timeout);
    _inFlightWarmUp = future;
    future.whenComplete(() {
      if (identical(_inFlightWarmUp, future)) {
        _inFlightWarmUp = null;
      }
    });
    return future;
  }

  Future<bool> _performWarmUp({required Duration timeout}) async {
    final cleanBase = config.apiBaseUrl.endsWith('/')
        ? config.apiBaseUrl.substring(0, config.apiBaseUrl.length - 1)
        : config.apiBaseUrl;
    final healthUri = Uri.parse('$cleanBase/health');

    _logRequest('GET', healthUri);
    try {
      final response = await _httpClient
          .get(healthUri, headers: const {'Accept': 'application/json'})
          .timeout(timeout);
      _logResponse('GET', healthUri, response.statusCode, 0);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        _lastWarmUpSuccessAt = DateTime.now();
        return true;
      }
      return false;
    } catch (e) {
      _logError('GET', healthUri, 'Warm-up ping failed (non-fatal): $e');
      return false;
    }
  }

  /// Closes the underlying HTTP client.
  void close() {
    _httpClient.close();
  }

  /// Sends an HTTP GET request.
  Future<dynamic> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    Map<String, String>? headers,
    Duration? timeout,
    bool requiresAuth = true,
  }) {
    return _send(
      method: 'GET',
      path: path,
      queryParameters: queryParameters,
      headers: headers,
      timeout: timeout,
      requiresAuth: requiresAuth,
    );
  }

  /// Sends an HTTP POST request.
  Future<dynamic> post(
    String path, {
    dynamic body,
    Map<String, dynamic>? queryParameters,
    Map<String, String>? headers,
    Duration? timeout,
    bool requiresAuth = true,
  }) {
    return _send(
      method: 'POST',
      path: path,
      body: body,
      queryParameters: queryParameters,
      headers: headers,
      timeout: timeout,
      requiresAuth: requiresAuth,
    );
  }

  /// Sends an HTTP PUT request.
  Future<dynamic> put(
    String path, {
    dynamic body,
    Map<String, dynamic>? queryParameters,
    Map<String, String>? headers,
    Duration? timeout,
    bool requiresAuth = true,
  }) {
    return _send(
      method: 'PUT',
      path: path,
      body: body,
      queryParameters: queryParameters,
      headers: headers,
      timeout: timeout,
      requiresAuth: requiresAuth,
    );
  }

  /// Sends an HTTP PATCH request.
  Future<dynamic> patch(
    String path, {
    dynamic body,
    Map<String, dynamic>? queryParameters,
    Map<String, String>? headers,
    Duration? timeout,
    bool requiresAuth = true,
  }) {
    return _send(
      method: 'PATCH',
      path: path,
      body: body,
      queryParameters: queryParameters,
      headers: headers,
      timeout: timeout,
      requiresAuth: requiresAuth,
    );
  }

  /// Sends an HTTP DELETE request.
  Future<dynamic> delete(
    String path, {
    dynamic body,
    Map<String, dynamic>? queryParameters,
    Map<String, String>? headers,
    Duration? timeout,
    bool requiresAuth = true,
  }) {
    return _send(
      method: 'DELETE',
      path: path,
      body: body,
      queryParameters: queryParameters,
      headers: headers,
      timeout: timeout,
      requiresAuth: requiresAuth,
    );
  }

  /// Sends an HTTP multipart/form-data POST request (e.g. meal photo upload).
  Future<dynamic> postMultipart(
    String path, {
    required String fileField,
    required List<int> fileBytes,
    required String filename,
    String? contentType,
    Map<String, String>? fields,
    Map<String, dynamic>? queryParameters,
    Map<String, String>? headers,
    Duration? timeout,
    bool requiresAuth = true,
  }) async {
    final uri = resolveUri(path, queryParameters);
    final effectiveHeaders = <String, String>{
      'Accept': 'application/json',
      ...?headers,
    };

    if (requiresAuth && !effectiveHeaders.containsKey('Authorization')) {
      if (tokenProvider == null) {
        throw CaloriAuthenticationException(
          'Missing authentication token provider for protected request.',
          uri: uri,
        );
      }
      try {
        final token = await tokenProvider!();
        if (token != null && token.trim().isNotEmpty) {
          effectiveHeaders['Authorization'] = 'Bearer ${token.trim()}';
        } else {
          throw CaloriAuthenticationException(
            'Missing active authentication session for protected request.',
            uri: uri,
          );
        }
      } catch (e) {
        _logError('POST', uri, 'Failed to resolve authentication bearer token: $e');
        if (e is CaloriApiException) rethrow;
        throw CaloriAuthenticationException(
          'Failed to resolve authentication bearer token: $e',
          cause: e,
          uri: uri,
        );
      }
    }

    final request = http.MultipartRequest('POST', uri)
      ..headers.addAll(effectiveHeaders);
    if (fields != null) {
      request.fields.addAll(fields);
    }
    request.files.add(
      http.MultipartFile.fromBytes(
        fileField,
        fileBytes,
        filename: filename,
        contentType: contentType != null ? MediaType.parse(contentType) : null,
      ),
    );

    final stopwatch = Stopwatch()..start();
    _logRequest('POST', uri);

    try {
      final effectiveTimeout = timeout ?? config.receiveTimeout;
      final streamed = await _httpClient.send(request).timeout(effectiveTimeout);
      final response = await http.Response.fromStream(streamed).timeout(effectiveTimeout);

      stopwatch.stop();
      _logResponse('POST', uri, response.statusCode, stopwatch.elapsedMilliseconds);

      return _handleResponse(response, uri, 'POST');
    } on TimeoutException catch (e) {
      _logError('POST', uri, 'Multipart request timed out: $e');
      throw CaloriTimeoutException(
        'Request timed out after ${timeout ?? config.receiveTimeout}',
        cause: e,
        uri: uri,
        duration: timeout ?? config.receiveTimeout,
      );
    } on SocketException catch (e) {
      _logError('POST', uri, 'Network socket failure: $e');
      throw CaloriNetworkException(
        'Cannot connect to backend server: ${e.message}',
        cause: e,
        uri: uri,
      );
    } on http.ClientException catch (e) {
      _logError('POST', uri, 'HTTP client failure: $e');
      throw CaloriNetworkException(
        'Network error: ${e.message}',
        cause: e,
        uri: uri,
      );
    } catch (e) {
      if (e is CaloriApiException) rethrow;
      _logError('POST', uri, 'Unexpected multipart transport failure: $e');
      throw CaloriNetworkException(
        'Unexpected transport error: $e',
        cause: e,
        uri: uri,
      );
    }
  }

  /// Resolves the absolute [Uri] for a given [path] and [queryParameters].
  @visibleForTesting
  Uri resolveUri(String path, [Map<String, dynamic>? queryParameters]) {
    final cleanParams = <String, String>{};
    if (queryParameters != null) {
      queryParameters.forEach((key, value) {
        if (value != null) {
          cleanParams[key] = value.toString();
        }
      });
    }

    if (path.startsWith('http://') || path.startsWith('https://')) {
      final parsed = Uri.parse(path);
      return cleanParams.isEmpty
          ? parsed
          : parsed.replace(queryParameters: {
              ...parsed.queryParameters,
              ...cleanParams,
            });
    }

    final baseUrlStr = config.apiV1BaseUrl;
    final baseUri = Uri.parse(baseUrlStr);

    var normalizedPath = path.startsWith('/') ? path.substring(1) : path;
    if (normalizedPath.startsWith('api/${config.apiVersion}/')) {
      normalizedPath =
          normalizedPath.substring('api/${config.apiVersion}/'.length);
    } else if (normalizedPath == 'api/${config.apiVersion}') {
      normalizedPath = '';
    }
    final fullPath = '${baseUri.path}/$normalizedPath'.replaceAll('//', '/');

    return baseUri.replace(
      path: fullPath,
      queryParameters: cleanParams.isEmpty ? null : cleanParams,
    );
  }

  Future<dynamic> _send({
    required String method,
    required String path,
    dynamic body,
    Map<String, dynamic>? queryParameters,
    Map<String, String>? headers,
    Duration? timeout,
    bool requiresAuth = true,
  }) async {
    final uri = resolveUri(path, queryParameters);
    final effectiveHeaders = <String, String>{
      'Accept': 'application/json',
      ...?headers,
    };

    // Inject Bearer token if not explicitly provided and authentication is required
    if (requiresAuth && !effectiveHeaders.containsKey('Authorization')) {
      if (tokenProvider == null) {
        throw CaloriAuthenticationException(
          'Missing authentication token provider for protected request.',
          uri: uri,
        );
      }
      try {
        final token = await tokenProvider!();
        if (token != null && token.trim().isNotEmpty) {
          effectiveHeaders['Authorization'] = 'Bearer ${token.trim()}';
        } else {
          throw CaloriAuthenticationException(
            'Missing active authentication session for protected request.',
            uri: uri,
          );
        }
      } catch (e) {
        _logError(method, uri, 'Failed to resolve authentication bearer token: $e');
        if (e is CaloriApiException) rethrow;
        throw CaloriAuthenticationException(
          'Failed to resolve authentication bearer token: $e',
          cause: e,
          uri: uri,
        );
      }
    }

    // Inject optional user-supplied BYOK Gemini API key header (never logged).
    if (userAiApiKeyProvider != null &&
        !effectiveHeaders.containsKey('X-User-Gemini-Api-Key')) {
      try {
        final userKey = await userAiApiKeyProvider!();
        if (userKey != null && userKey.trim().isNotEmpty) {
          effectiveHeaders['X-User-Gemini-Api-Key'] = userKey.trim();
        }
      } catch (_) {
        // Non-fatal: continue with backend default key.
      }
    }

    String? encodedBody;
    if (body != null) {
      if (!effectiveHeaders.containsKey('Content-Type')) {
        effectiveHeaders['Content-Type'] = 'application/json; charset=utf-8';
      }
      encodedBody = body is String ? body : jsonEncode(body);
    }

    final upperMethod = method.toUpperCase();
    final isIdempotent =
        upperMethod == 'GET' || upperMethod == 'PUT' || upperMethod == 'DELETE';
    final effectiveTimeout = timeout ?? config.receiveTimeout;

    for (var attempt = 0; attempt <= maxColdStartRetries; attempt++) {
      final stopwatch = Stopwatch()..start();
      _logRequest(method, uri);

      try {
        http.Response response;

        switch (upperMethod) {
          case 'GET':
            response = await _httpClient
                .get(uri, headers: effectiveHeaders)
                .timeout(effectiveTimeout);
            break;
          case 'POST':
            response = await _httpClient
                .post(uri, headers: effectiveHeaders, body: encodedBody)
                .timeout(effectiveTimeout);
            break;
          case 'PUT':
            response = await _httpClient
                .put(uri, headers: effectiveHeaders, body: encodedBody)
                .timeout(effectiveTimeout);
            break;
          case 'PATCH':
            response = await _httpClient
                .patch(uri, headers: effectiveHeaders, body: encodedBody)
                .timeout(effectiveTimeout);
            break;
          case 'DELETE':
            response = await _httpClient
                .delete(uri, headers: effectiveHeaders, body: encodedBody)
                .timeout(effectiveTimeout);
            break;
          default:
            throw UnsupportedError('HTTP method $method is not supported.');
        }

        stopwatch.stop();
        _logResponse(
          method,
          uri,
          response.statusCode,
          stopwatch.elapsedMilliseconds,
        );

        // Retry on 502/503/504 (typical Render cold-start gateway responses)
        final isTransientGateway = response.statusCode == 502 ||
            response.statusCode == 503 ||
            response.statusCode == 504;
        if (isTransientGateway && attempt < maxColdStartRetries) {
          final delay = _retryBaseDelay * (attempt + 1);
          _logError(
            method,
            uri,
            'Transient HTTP ${response.statusCode} (backend waking up); retrying in ${delay.inMilliseconds}ms (attempt ${attempt + 1}/$maxColdStartRetries)',
          );
          await Future<void>.delayed(delay);
          continue;
        }

        if (response.statusCode >= 200 && response.statusCode < 300) {
          _lastWarmUpSuccessAt = DateTime.now();
        }
        return _handleResponse(response, uri, method);
      } on TimeoutException catch (e) {
        if (isIdempotent && attempt < maxColdStartRetries) {
          final delay = _retryBaseDelay * (attempt + 1);
          _logError(
            method,
            uri,
            'Request timed out (backend waking up); retrying in ${delay.inMilliseconds}ms (attempt ${attempt + 1}/$maxColdStartRetries)',
          );
          await Future<void>.delayed(delay);
          continue;
        }
        _logError(method, uri, 'Request timed out: $e');
        throw CaloriTimeoutException(
          'Request timed out after $effectiveTimeout',
          cause: e,
          uri: uri,
          duration: effectiveTimeout,
        );
      } on SocketException catch (e) {
        if (attempt < maxColdStartRetries) {
          final delay = _retryBaseDelay * (attempt + 1);
          _logError(
            method,
            uri,
            'Network socket failure (retrying in ${delay.inMilliseconds}ms): $e',
          );
          await Future<void>.delayed(delay);
          continue;
        }
        _logError(method, uri, 'Network socket failure: $e');
        throw CaloriNetworkException(
          'Cannot connect to backend server: ${e.message}',
          cause: e,
          uri: uri,
        );
      } on http.ClientException catch (e) {
        if (attempt < maxColdStartRetries) {
          final delay = _retryBaseDelay * (attempt + 1);
          _logError(
            method,
            uri,
            'HTTP client failure (retrying in ${delay.inMilliseconds}ms): $e',
          );
          await Future<void>.delayed(delay);
          continue;
        }
        _logError(method, uri, 'HTTP client failure: $e');
        throw CaloriNetworkException(
          'Network error: ${e.message}',
          cause: e,
          uri: uri,
        );
      } catch (e) {
        if (e is CaloriApiException) {
          rethrow;
        }
        _logError(method, uri, 'Unexpected network failure: $e');
        throw CaloriNetworkException(
          'Unexpected transport error: $e',
          cause: e,
          uri: uri,
        );
      }
    }

    throw CaloriNetworkException(
      'Backend request failed after $maxColdStartRetries retries.',
      uri: uri,
    );
  }

  dynamic _handleResponse(http.Response response, Uri uri, String method) {
    final statusCode = response.statusCode;

    // HTTP 204 No Content
    if (statusCode == 204 || response.body.trim().isEmpty) {
      if (statusCode >= 200 && statusCode < 300) {
        return null;
      }
    }

    dynamic parsedBody;
    final rawBody = response.body.trim();
    if (rawBody.isNotEmpty) {
      try {
        parsedBody = jsonDecode(rawBody);
      } catch (_) {
        parsedBody = rawBody;
      }
    }

    if (statusCode >= 200 && statusCode < 300) {
      return parsedBody;
    }

    throw CaloriHttpException.fromResponse(
      statusCode: statusCode,
      body: parsedBody,
      uri: uri,
      method: method,
    );
  }

  void _logRequest(String method, Uri uri) {
    if (!config.enableRequestLogging) return;
    // Omit headers, auth tokens, passwords, and request body payloads to prevent
    // any exposure of sensitive credentials or personal nutrition/health data.
    debugPrint('[CaloriApiClient] -> $method $uri');
  }

  void _logResponse(String method, Uri uri, int statusCode, int durationMs) {
    if (!config.enableRequestLogging) return;
    debugPrint('[CaloriApiClient] <- $method $uri | Status: $statusCode (${durationMs}ms)');
  }

  void _logError(String method, Uri uri, String error) {
    if (!config.enableRequestLogging) return;
    debugPrint('[CaloriApiClient] !! $method $uri | Error: $error');
  }
}
