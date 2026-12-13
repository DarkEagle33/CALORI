import 'package:calori_mobile/features/onboarding/domain/onboarding_models.dart';
import 'package:calori_mobile/features/profile/domain/app_settings_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('Phase 4 Exact 18+ DOB Validator', () {
    final referenceDate = DateTime(2026, 11, 20);

    test('accepts user on exact 18th birthday and older', () {
      expect(
        OnboardingInputValidator.isValidDateOfBirth(
          DateTime(2008, 11, 20),
          referenceDate: referenceDate,
        ),
        isTrue,
      );
      expect(
        OnboardingInputValidator.isValidDateOfBirth(
          DateTime(1995, 5, 10),
          referenceDate: referenceDate,
        ),
        isTrue,
      );
    });

    test('rejects user 1 day before 18th birthday and future dates', () {
      expect(
        OnboardingInputValidator.isValidDateOfBirth(
          DateTime(2008, 11, 21),
          referenceDate: referenceDate,
        ),
        isFalse,
      );
      expect(
        OnboardingInputValidator.isValidDateOfBirth(
          DateTime(2027, 1, 1),
          referenceDate: referenceDate,
        ),
        isFalse,
      );
      expect(
        OnboardingInputValidator.isValidDateOfBirth(
          null,
          referenceDate: referenceDate,
        ),
        isFalse,
      );
    });
  });

  group('Phase 4 KVKK AI Vision Consent Persistence', () {
    test('persists consent state and timestamp per user scope', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final repoA = SharedPreferencesAppSettingsRepository(userId: 'user-a');
      final repoB = SharedPreferencesAppSettingsRepository(userId: 'user-b');

      final initialA = await repoA.loadAiProviderSettings();
      expect(initialA.aiVisionConsentGranted, isFalse);
      expect(initialA.aiVisionConsentAt, isNull);

      final grantedAt = DateTime.utc(2026, 11, 20, 10, 0, 0);
      await repoA.saveAiProviderSettings(
        initialA.copyWith(
          aiVisionConsentGranted: true,
          aiVisionConsentAt: grantedAt,
        ),
      );

      final loadedA = await repoA.loadAiProviderSettings();
      expect(loadedA.aiVisionConsentGranted, isTrue);
      expect(loadedA.aiVisionConsentAt, equals(grantedAt));

      // User B remains isolated and unconsented
      final loadedB = await repoB.loadAiProviderSettings();
      expect(loadedB.aiVisionConsentGranted, isFalse);
      expect(loadedB.aiVisionConsentAt, isNull);
    });
  });
}
