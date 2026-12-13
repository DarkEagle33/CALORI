import 'package:calori_mobile/core/config/app_environment_config.dart';
import 'package:calori_mobile/core/config/supabase_config.dart';
import 'package:calori_mobile/core/network/api_exceptions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SupabaseConfig Validation & Environment Tests', () {
    test('Validates successfully with valid HTTPS URL and public anon key', () {
      expect(
        () => SupabaseConfig.validate(
          url: 'https://xyzproject.supabase.co',
          anonKey: 'eyJhGciOi...public_anon_key',
          isReleaseMode: false,
          isDevelopmentMode: false,
        ),
        returnsNormally,
      );

      expect(
        () => SupabaseConfig.validate(
          url: 'https://xyzproject.supabase.co',
          anonKey: 'eyJhGciOi...public_anon_key',
          isReleaseMode: true,
          isDevelopmentMode: false,
        ),
        returnsNormally,
      );
    });

    test('Throws when SUPABASE_URL is missing or empty', () {
      expect(
        () => SupabaseConfig.validate(
          url: '',
          anonKey: 'some_anon_key',
          isReleaseMode: false,
          isDevelopmentMode: false,
        ),
        throwsA(isA<CaloriEnvironmentConfigurationException>().having(
          (e) => e.message,
          'message',
          contains('Missing SUPABASE_URL'),
        )),
      );
    });

    test('Throws when SUPABASE_URL is malformed or missing scheme/host', () {
      expect(
        () => SupabaseConfig.validate(
          url: 'not-a-valid-url',
          anonKey: 'some_anon_key',
          isReleaseMode: false,
          isDevelopmentMode: false,
        ),
        throwsA(isA<CaloriEnvironmentConfigurationException>().having(
          (e) => e.message,
          'message',
          contains('Invalid SUPABASE_URL'),
        )),
      );
    });

    test('Throws when SUPABASE_URL uses cleartext HTTP in release mode', () {
      expect(
        () => SupabaseConfig.validate(
          url: 'http://xyzproject.supabase.co',
          anonKey: 'some_anon_key',
          isReleaseMode: true,
          isDevelopmentMode: false,
        ),
        throwsA(isA<CaloriEnvironmentConfigurationException>().having(
          (e) => e.message,
          'message',
          contains('Insecure SUPABASE_URL in release mode'),
        )),
      );

      // In debug mode, HTTP is permitted (e.g. local Supabase Docker stack)
      expect(
        () => SupabaseConfig.validate(
          url: 'http://127.0.0.1:54321',
          anonKey: 'some_anon_key',
          isReleaseMode: false,
          isDevelopmentMode: false,
        ),
        returnsNormally,
      );
    });

    test('Throws when SUPABASE_ANON_KEY is missing or empty', () {
      expect(
        () => SupabaseConfig.validate(
          url: 'https://xyzproject.supabase.co',
          anonKey: '',
          isReleaseMode: false,
          isDevelopmentMode: false,
        ),
        throwsA(isA<CaloriEnvironmentConfigurationException>().having(
          (e) => e.message,
          'message',
          contains('Missing SUPABASE_ANON_KEY'),
        )),
      );
    });

    test('CRITICAL SECURITY: Throws when a service_role key is supplied', () {
      expect(
        () => SupabaseConfig.validate(
          url: 'https://xyzproject.supabase.co',
          anonKey: 'eyJhbGciOi...service_role_secret_key...',
          isReleaseMode: false,
          isDevelopmentMode: false,
        ),
        throwsA(isA<CaloriEnvironmentConfigurationException>().having(
          (e) => e.message,
          'message',
          contains('CRITICAL SECURITY VIOLATION: Supabase service role key detected'),
        )),
      );
    });

    test('Development Mode without credentials returns unconfigured SupabaseConfig without throwing', () {
      final config = SupabaseConfig.fromEnvironment(
        isDevelopmentMode: true,
        isReleaseMode: false,
      );

      expect(config.isConfigured, isFalse);
      expect(config.url, isEmpty);
      expect(config.anonKey, isEmpty);
    });

    test('Release mode fails closed when credentials are empty', () {
      expect(
        () => SupabaseConfig.fromEnvironment(
          isDevelopmentMode: false,
          isReleaseMode: true,
        ),
        throwsA(isA<CaloriEnvironmentConfigurationException>()),
      );
    });

    test('AppEnvironmentConfig integrates SupabaseConfig cleanly', () {
      const supabaseConfig = SupabaseConfig(
        url: 'https://xyz.supabase.co',
        anonKey: 'anon-123',
        authRedirectUrl: 'io.calori://auth-callback',
      );

      const envConfig = AppEnvironmentConfig(
        apiBaseUrl: 'http://127.0.0.1:8000',
        supabase: supabaseConfig,
      );

      expect(envConfig.supabase.isConfigured, isTrue);
      expect(envConfig.supabase.url, 'https://xyz.supabase.co');
      expect(envConfig.supabase.authRedirectUrl, 'io.calori://auth-callback');
    });

    test('SupabaseConfig provides approved default callback URI', () {
      expect(
        SupabaseConfig.defaultAuthRedirectUrl,
        'com.calori.app://auth-callback',
      );
    });

    test('SupabaseConfig handles optional authRedirectUrl cleanly', () {
      const configWithRedirect = SupabaseConfig(
        url: 'https://xyz.supabase.co',
        anonKey: 'anon-key',
        authRedirectUrl: 'custom.scheme://callback',
      );
      expect(configWithRedirect.authRedirectUrl, 'custom.scheme://callback');

      const configWithoutRedirect = SupabaseConfig(
        url: 'https://xyz.supabase.co',
        anonKey: 'anon-key',
      );
      expect(configWithoutRedirect.authRedirectUrl, isNull);
    });
  });
}
