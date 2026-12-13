import 'onboarding_models.dart';

/// Repository abstraction for reading and persisting user onboarding data.
///
/// Kept strictly separate from UI presentation and ready for future backend/Supabase
/// profile persistence.
abstract interface class UserOnboardingRepository {
  OnboardingRecord? get currentRecord;
  Future<OnboardingRecord?> loadOnboardingRecord();
  Future<void> saveOnboardingRecord(OnboardingRecord record);
  Future<bool> isOnboardingCompleted();
  Future<void> clearOnboardingRecord();
}

/// Explicitly identified local development implementation of [UserOnboardingRepository].
///
/// Does not write to Supabase or an unverified remote backend.
class LocalDevelopmentUserOnboardingRepository
    implements UserOnboardingRepository {
  LocalDevelopmentUserOnboardingRepository({OnboardingRecord? initialRecord})
      : _record = initialRecord;

  OnboardingRecord? _record;

  @override
  OnboardingRecord? get currentRecord => _record;

  @override
  Future<OnboardingRecord?> loadOnboardingRecord() async => _record;

  @override
  Future<void> saveOnboardingRecord(OnboardingRecord record) async {
    _record = record;
  }

  @override
  Future<bool> isOnboardingCompleted() async => _record?.isCompleted ?? false;

  @override
  Future<void> clearOnboardingRecord() async {
    _record = null;
  }
}
