import 'package:flutter/foundation.dart';

import 'app_config.dart';
import 'supabase_config.dart';
import '../network/api_exceptions.dart';

/// Centralized API and environment configuration for CALORI.
///
/// Resolves the base URL dynamically based on build configuration and platform:
/// - Explicit `--dart-define=CALORI_API_BASE_URL=...` takes precedence.
/// - Android emulator defaults to `http://10.0.2.2:8000`.
/// - iOS simulator, desktop (Windows/macOS/Linux), and web default to `http://127.0.0.1:8000`.
@immutable
class AppEnvironmentConfig {
  const AppEnvironmentConfig({
    required this.apiBaseUrl,
    this.apiVersion = 'v1',
    this.connectTimeout = const Duration(seconds: 15),
    this.receiveTimeout = const Duration(seconds: 30),
    this.enableRequestLogging = !kReleaseMode,
    this.supabase = const SupabaseConfig(url: '', anonKey: ''),
  });

  /// The root origin URL of the CALORI backend (e.g. `http://10.0.2.2:8000`).
  final String apiBaseUrl;

  /// The active API version prefix (e.g. 'v1').
  final String apiVersion;

  /// Maximum duration to establish a connection.
  final Duration connectTimeout;

  /// Maximum duration to wait for an HTTP response payload.
  final Duration receiveTimeout;

  /// Whether HTTP requests/responses should be logged to the console in sanitized form.
  final bool enableRequestLogging;

  /// Supabase client configuration.
  final SupabaseConfig supabase;

  /// Full base path with version prefix (e.g. `http://10.0.2.2:8000/api/v1`).
  String get apiV1BaseUrl {
    final cleanBase = apiBaseUrl.endsWith('/')
        ? apiBaseUrl.substring(0, apiBaseUrl.length - 1)
        : apiBaseUrl;
    final cleanVersion = apiVersion.startsWith('/')
        ? apiVersion.substring(1)
        : apiVersion;
    return '$cleanBase/api/$cleanVersion';
  }

  /// Evaluates the default backend URL based on the runtime target platform and build mode.
  ///
  /// Release safety policy:
  /// - Debug builds default to the Android emulator loopback (`10.0.2.2:8000`) or desktop/simulator loopback (`127.0.0.1:8000`).
  /// - Release builds must provide an explicit, valid HTTPS URL via `--dart-define=CALORI_API_BASE_URL=https://...`.
  /// - Release builds fail closed (throw [CaloriEnvironmentConfigurationException]) if the URL is omitted,
  ///   uses insecure cleartext HTTP, or points to an invalid host.
  static String resolveDefaultBaseUrl({
    String? overrideUrl,
    bool? isReleaseMode,
    TargetPlatform? platform,
    bool? isWeb,
  }) {
    final definedUrl =
        overrideUrl ?? const String.fromEnvironment('CALORI_API_BASE_URL');
    final release = isReleaseMode ?? kReleaseMode;
    final web = isWeb ?? kIsWeb;
    final currentPlatform = platform ?? defaultTargetPlatform;

    if (definedUrl.isNotEmpty) {
      validateBaseUrl(definedUrl, isRelease: release);
      return definedUrl;
    }

    if (release) {
      throw const CaloriEnvironmentConfigurationException(
        'Release builds must provide a verified backend URL via '
        '--dart-define=CALORI_API_BASE_URL=https://<your-backend>. '
        'Refusing to default to an unverified domain or cleartext localhost.',
      );
    }

    if (!web && currentPlatform == TargetPlatform.android) {
      // Android emulator maps 10.0.2.2 to host machine's 127.0.0.1
      return 'http://10.0.2.2:8000';
    }

    // Windows desktop, macOS, iOS simulator, Linux, and Web
    return 'http://127.0.0.1:8000';
  }

  /// Validates that a base URL has a valid scheme and host, and requires HTTPS in release mode.
  static void validateBaseUrl(String url, {required bool isRelease}) {
    final uri = Uri.tryParse(url.trim());
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      throw CaloriEnvironmentConfigurationException(
        'Invalid CALORI_API_BASE_URL: "$url". Must be a valid URL with scheme and host.',
      );
    }
    if (isRelease && uri.scheme != 'https') {
      throw CaloriEnvironmentConfigurationException(
        'Insecure CALORI_API_BASE_URL in release mode: "$url". Release builds require HTTPS.',
      );
    }
    if (isRelease) {
      final host = uri.host.toLowerCase();
      if (host == 'localhost' ||
          host == '127.0.0.1' ||
          host == '::1' ||
          host == '0.0.0.0' ||
          host == '10.0.2.2') {
        throw CaloriEnvironmentConfigurationException(
          'Invalid CALORI_API_BASE_URL host in release mode: "$url". '
          'Loopback and emulator addresses are prohibited in release builds.',
        );
      }
    }
  }

  /// Default configuration instance for the current platform and build mode.
  factory AppEnvironmentConfig.current({
    bool? isDevelopmentMode,
    bool? isReleaseMode,
    String? overrideUrl,
    TargetPlatform? platform,
    bool? isWeb,
    SupabaseConfig? supabase,
  }) {
    final effectiveRelease = isReleaseMode ?? kReleaseMode;
    final effectiveDevMode =
        isDevelopmentMode ?? CaloriAppConfig.caloriDevelopmentMode;

    return AppEnvironmentConfig(
      apiBaseUrl: resolveDefaultBaseUrl(
        overrideUrl: overrideUrl,
        isReleaseMode: effectiveRelease,
        platform: platform,
        isWeb: isWeb,
      ),
      supabase: supabase ??
          SupabaseConfig.fromEnvironment(
            isDevelopmentMode: effectiveDevMode,
            isReleaseMode: effectiveRelease,
          ),
    );
  }

  AppEnvironmentConfig copyWith({
    String? apiBaseUrl,
    String? apiVersion,
    Duration? connectTimeout,
    Duration? receiveTimeout,
    bool? enableRequestLogging,
    SupabaseConfig? supabase,
  }) {
    return AppEnvironmentConfig(
      apiBaseUrl: apiBaseUrl ?? this.apiBaseUrl,
      apiVersion: apiVersion ?? this.apiVersion,
      connectTimeout: connectTimeout ?? this.connectTimeout,
      receiveTimeout: receiveTimeout ?? this.receiveTimeout,
      enableRequestLogging: enableRequestLogging ?? this.enableRequestLogging,
      supabase: supabase ?? this.supabase,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppEnvironmentConfig &&
          runtimeType == other.runtimeType &&
          apiBaseUrl == other.apiBaseUrl &&
          apiVersion == other.apiVersion &&
          connectTimeout == other.connectTimeout &&
          receiveTimeout == other.receiveTimeout &&
          enableRequestLogging == other.enableRequestLogging &&
          supabase == other.supabase;

  @override
  int get hashCode => Object.hash(
        apiBaseUrl,
        apiVersion,
        connectTimeout,
        receiveTimeout,
        enableRequestLogging,
        supabase,
      );

  @override
  String toString() =>
      'AppEnvironmentConfig(apiBaseUrl: $apiBaseUrl, apiVersion: $apiVersion, timeout: ${connectTimeout.inSeconds}s/${receiveTimeout.inSeconds}s, logging: $enableRequestLogging, supabase: $supabase)';
}
