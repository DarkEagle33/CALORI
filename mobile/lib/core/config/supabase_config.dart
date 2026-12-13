import 'package:flutter/foundation.dart';

import '../network/api_exceptions.dart';

/// Centralized configuration for Supabase client setup.
///
/// Build-time variables:
/// - `SUPABASE_URL`: The Supabase project HTTPS URL.
/// - `SUPABASE_ANON_KEY`: The public anonymous / publishable key.
/// - `SUPABASE_AUTH_REDIRECT_URL`: Optional redirect URI for auth callbacks.
@immutable
class SupabaseConfig {
  /// Default callback URI for mobile deep linking during authentication (e.g. email confirmation).
  static const String defaultAuthRedirectUrl = 'com.calori.app://auth-callback';

  const SupabaseConfig({
    required this.url,
    required this.anonKey,
    this.authRedirectUrl,
  });

  /// Root URL of the Supabase project (e.g. `https://xyz.supabase.co`).
  final String url;

  /// Public anonymous / publishable key for client-side API requests.
  final String anonKey;

  /// Optional redirect URL for authentication flows (e.g. password resets, magic links).
  final String? authRedirectUrl;

  /// Whether Supabase configuration has been populated.
  bool get isConfigured => url.trim().isNotEmpty && anonKey.trim().isNotEmpty;

  /// Resolves Supabase configuration from environment variables.
  ///
  /// Release safety policy:
  /// - When [isDevelopmentMode] is true (allowed only in non-release builds),
  ///   missing credentials return an unconfigured [SupabaseConfig] so the app
  ///   can run 100% offline in local mock mode.
  /// - When [isDevelopmentMode] is false (or in release mode), missing or invalid
  ///   credentials throw [CaloriEnvironmentConfigurationException] immediately (fail-closed).
  /// - Service role keys are strictly prohibited and immediately rejected.
  factory SupabaseConfig.fromEnvironment({
    required bool isDevelopmentMode,
    required bool isReleaseMode,
  }) {
    const rawUrl = String.fromEnvironment('SUPABASE_URL');
    const rawAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
    const rawRedirectUrl = String.fromEnvironment('SUPABASE_AUTH_REDIRECT_URL');

    final trimmedUrl = rawUrl.trim();
    final trimmedKey = rawAnonKey.trim();
    final redirectUrl = rawRedirectUrl.trim().isEmpty ? null : rawRedirectUrl.trim();

    // If development mode is active and no credentials are provided, return empty
    if (isDevelopmentMode && !isReleaseMode && trimmedUrl.isEmpty && trimmedKey.isEmpty) {
      return const SupabaseConfig(url: '', anonKey: '');
    }

    // Otherwise, validate strictly
    validate(
      url: trimmedUrl,
      anonKey: trimmedKey,
      isReleaseMode: isReleaseMode,
      isDevelopmentMode: isDevelopmentMode,
    );

    return SupabaseConfig(
      url: trimmedUrl,
      anonKey: trimmedKey,
      authRedirectUrl: redirectUrl,
    );
  }

  /// Strictly validates Supabase configuration rules.
  static void validate({
    required String url,
    required String anonKey,
    required bool isReleaseMode,
    required bool isDevelopmentMode,
  }) {
    if (url.isEmpty) {
      throw const CaloriEnvironmentConfigurationException(
        'Missing SUPABASE_URL. Supply --dart-define=SUPABASE_URL=https://<project-ref>.supabase.co',
      );
    }

    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      throw CaloriEnvironmentConfigurationException(
        'Invalid SUPABASE_URL: "$url". Must be a valid URL with scheme and host.',
      );
    }

    if (isReleaseMode && uri.scheme != 'https') {
      throw CaloriEnvironmentConfigurationException(
        'Insecure SUPABASE_URL in release mode: "$url". Release builds require HTTPS.',
      );
    }

    if (anonKey.isEmpty) {
      throw const CaloriEnvironmentConfigurationException(
        'Missing SUPABASE_ANON_KEY. Supply --dart-define=SUPABASE_ANON_KEY=<public-anon-key>',
      );
    }

    // Critical security check: Never allow service role key on mobile client
    if (anonKey.toLowerCase().contains('service_role') ||
        anonKey.toLowerCase().contains('servicerole')) {
      throw const CaloriEnvironmentConfigurationException(
        'CRITICAL SECURITY VIOLATION: Supabase service role key detected. '
        'The mobile client must ONLY use the public anon/publishable key.',
      );
    }
  }

  SupabaseConfig copyWith({
    String? url,
    String? anonKey,
    String? authRedirectUrl,
  }) {
    return SupabaseConfig(
      url: url ?? this.url,
      anonKey: anonKey ?? this.anonKey,
      authRedirectUrl: authRedirectUrl ?? this.authRedirectUrl,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SupabaseConfig &&
          runtimeType == other.runtimeType &&
          url == other.url &&
          anonKey == other.anonKey &&
          authRedirectUrl == other.authRedirectUrl;

  @override
  int get hashCode => Object.hash(url, anonKey, authRedirectUrl);

  @override
  String toString() =>
      'SupabaseConfig(url: $url, isConfigured: $isConfigured, redirectUrl: $authRedirectUrl)';
}
