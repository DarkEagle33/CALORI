import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:calori_mobile/core/config/app_environment_config.dart';
import 'package:calori_mobile/core/config/supabase_config.dart';
import 'package:calori_mobile/core/network/api_exceptions.dart';

void main() {
  group('AppEnvironmentConfig Base URL Resolution', () {
    test('defaults to 10.0.2.2:8000 on Android in debug mode when no URL is defined', () {
      final url = AppEnvironmentConfig.resolveDefaultBaseUrl(
        overrideUrl: '',
        isReleaseMode: false,
        platform: TargetPlatform.android,
        isWeb: false,
      );

      expect(url, equals('http://10.0.2.2:8000'));
    });

    test('defaults to 127.0.0.1:8000 on iOS in debug mode when no URL is defined', () {
      final url = AppEnvironmentConfig.resolveDefaultBaseUrl(
        overrideUrl: '',
        isReleaseMode: false,
        platform: TargetPlatform.iOS,
        isWeb: false,
      );

      expect(url, equals('http://127.0.0.1:8000'));
    });

    test('defaults to 127.0.0.1:8000 on Desktop (Windows/macOS/Linux) in debug mode', () {
      for (final platform in [TargetPlatform.windows, TargetPlatform.macOS, TargetPlatform.linux]) {
        final url = AppEnvironmentConfig.resolveDefaultBaseUrl(
          overrideUrl: '',
          isReleaseMode: false,
          platform: platform,
          isWeb: false,
        );

        expect(url, equals('http://127.0.0.1:8000'));
      }
    });

    test('accepts explicit LAN IP override for physical device development in debug mode', () {
      final url = AppEnvironmentConfig.resolveDefaultBaseUrl(
        overrideUrl: 'http://192.168.1.150:8000',
        isReleaseMode: false,
        platform: TargetPlatform.android,
      );

      expect(url, equals('http://192.168.1.150:8000'));
    });

    test('fails closed in release mode if CALORI_API_BASE_URL is empty', () {
      expect(
        () => AppEnvironmentConfig.resolveDefaultBaseUrl(
          overrideUrl: '',
          isReleaseMode: true,
          platform: TargetPlatform.android,
        ),
        throwsA(isA<CaloriEnvironmentConfigurationException>().having(
          (e) => e.message,
          'message',
          contains('Release builds must provide a verified backend URL'),
        )),
      );
    });

    test('fails closed in release mode if URL uses cleartext HTTP', () {
      expect(
        () => AppEnvironmentConfig.resolveDefaultBaseUrl(
          overrideUrl: 'http://api.calori.app',
          isReleaseMode: true,
          platform: TargetPlatform.android,
        ),
        throwsA(isA<CaloriEnvironmentConfigurationException>().having(
          (e) => e.message,
          'message',
          contains('Release builds require HTTPS'),
        )),
      );
    });

    test('fails closed in release mode if URL points to cleartext localhost', () {
      expect(
        () => AppEnvironmentConfig.resolveDefaultBaseUrl(
          overrideUrl: 'http://127.0.0.1:8000',
          isReleaseMode: true,
          platform: TargetPlatform.iOS,
        ),
        throwsA(isA<CaloriEnvironmentConfigurationException>().having(
          (e) => e.message,
          'message',
          contains('Release builds require HTTPS'),
        )),
      );
    });

    test('fails closed in release mode even if localhost or 10.0.2.2 uses HTTPS', () {
      for (final forbidden in const [
        'https://localhost:8000',
        'https://127.0.0.1:8000',
        'https://10.0.2.2:8000',
      ]) {
        expect(
          () => AppEnvironmentConfig.resolveDefaultBaseUrl(
            overrideUrl: forbidden,
            isReleaseMode: true,
            platform: TargetPlatform.android,
          ),
          throwsA(isA<CaloriEnvironmentConfigurationException>().having(
            (e) => e.message,
            'message',
            contains('Loopback and emulator addresses are prohibited'),
          )),
        );
      }
    });

    test('fails closed if URL has invalid syntax or missing host', () {
      expect(
        () => AppEnvironmentConfig.resolveDefaultBaseUrl(
          overrideUrl: 'not-a-valid-url',
          isReleaseMode: false,
        ),
        throwsA(isA<CaloriEnvironmentConfigurationException>().having(
          (e) => e.message,
          'message',
          contains('Must be a valid URL with scheme and host'),
        )),
      );
    });

    test('succeeds in release mode when valid HTTPS URL is supplied', () {
      final url = AppEnvironmentConfig.resolveDefaultBaseUrl(
        overrideUrl: 'https://api.calori.app',
        isReleaseMode: true,
        platform: TargetPlatform.android,
      );

      expect(url, equals('https://api.calori.app'));
    });
  });

  group('AppEnvironmentConfig apiV1BaseUrl formatting', () {
    test('formats apiV1BaseUrl correctly without trailing slash on host', () {
      const config = AppEnvironmentConfig(
        apiBaseUrl: 'https://api.calori.app',
        apiVersion: 'v1',
      );

      expect(config.apiV1BaseUrl, equals('https://api.calori.app/api/v1'));
    });

    test('formats apiV1BaseUrl correctly with trailing slash on host', () {
      const config = AppEnvironmentConfig(
        apiBaseUrl: 'https://api.calori.app/',
        apiVersion: 'v1',
      );

      expect(config.apiV1BaseUrl, equals('https://api.calori.app/api/v1'));
    });

    test('formats apiV1BaseUrl with leading slash in version', () {
      const config = AppEnvironmentConfig(
        apiBaseUrl: 'https://api.calori.app',
        apiVersion: '/v1',
      );

      expect(config.apiV1BaseUrl, equals('https://api.calori.app/api/v1'));
    });
  });

  group('AppEnvironmentConfig factory and copyWith', () {
    test('creates current instance with provided overrides', () {
      final config = AppEnvironmentConfig.current(
        overrideUrl: 'https://staging.calori.app',
        isReleaseMode: true,
        supabase: const SupabaseConfig(
          url: 'https://test-project.supabase.co',
          anonKey: 'test-anon-key',
        ),
      );

      expect(config.apiBaseUrl, equals('https://staging.calori.app'));
      expect(config.apiV1BaseUrl, equals('https://staging.calori.app/api/v1'));
      expect(config.supabase.url, equals('https://test-project.supabase.co'));
    });

    test('copyWith updates specified fields', () {
      const original = AppEnvironmentConfig(apiBaseUrl: 'http://localhost:8000');
      final updated = original.copyWith(
        apiBaseUrl: 'https://api.calori.app',
        connectTimeout: const Duration(seconds: 10),
      );

      expect(updated.apiBaseUrl, equals('https://api.calori.app'));
      expect(updated.connectTimeout, equals(const Duration(seconds: 10)));
      expect(updated.receiveTimeout, equals(original.receiveTimeout));
    });
  });
}
