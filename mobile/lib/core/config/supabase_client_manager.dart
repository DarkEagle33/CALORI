import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'supabase_config.dart';
import '../network/api_exceptions.dart';

/// Dedicated initialization and lifecycle manager for the Supabase client.
///
/// Responsibilities:
/// - Guarantees exactly-once initialization of [Supabase].
/// - Safely handles hot-restarts without duplicate initialization errors.
/// - Allows offline Development Mode to run without requiring Supabase credentials.
/// - Fails closed in production/release if configuration is missing or initialization fails.
/// - Provides test hooks for injecting mock/fake clients without touching platform channels.
abstract final class SupabaseClientManager {
  static bool _initialized = false;
  static SupabaseClient? _client;

  /// Whether Supabase has been initialized with an active client.
  static bool get isInitialized => _initialized && _client != null;

  /// The active [SupabaseClient] instance, or null if uninitialized / running in offline Dev Mode.
  static SupabaseClient? get client => _client;

  /// Initializes Supabase with the provided [config].
  ///
  /// In Development Mode:
  /// - If [config.isConfigured] is false, skips initialization gracefully and returns null.
  /// - The app runs 100% offline using local mock repositories.
  ///
  /// In Production / Release:
  /// - If [config.isConfigured] is false, throws [CaloriEnvironmentConfigurationException].
  /// - If [Supabase.initialize] fails, catches and translates to a clear configuration exception.
  static Future<SupabaseClient?> initialize({
    required SupabaseConfig config,
    required bool isDevelopmentMode,
  }) async {
    // If already initialized in this runtime, return existing client
    if (_initialized && _client != null) {
      return _client;
    }

    if (!config.isConfigured) {
      if (isDevelopmentMode) {
        debugPrint('[SupabaseClientManager] Running in offline Development Mode; skipping Supabase initialization.');
        return null;
      }
      throw const CaloriEnvironmentConfigurationException(
        'Supabase is not configured. Missing SUPABASE_URL or SUPABASE_ANON_KEY.',
      );
    }

    try {
      final supabase = await Supabase.initialize(
        url: config.url,
        publishableKey: config.anonKey,
        authOptions: const FlutterAuthClientOptions(
          autoRefreshToken: true,
        ),
      );
      _client = supabase.client;
      _initialized = true;
      debugPrint('[SupabaseClientManager] Supabase successfully initialized.');
      return _client;
    } catch (e) {
      if (e is CaloriApiException) rethrow;
      throw CaloriEnvironmentConfigurationException(
        'Failed to initialize Supabase client: $e',
      );
    }
  }

  /// Injects a test/mock client for unit or widget testing.
  @visibleForTesting
  static void setMockClient(SupabaseClient? mockClient) {
    _client = mockClient;
    _initialized = mockClient != null;
  }

  /// Resets internal manager state for test teardown.
  @visibleForTesting
  static void reset() {
    _client = null;
    _initialized = false;
  }
}
