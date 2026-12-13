import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/domain/auth_models.dart';
import '../../features/onboarding/domain/onboarding_models.dart';

/// Application-wide configuration flags and development-only defaults.
///
/// `CALORI_DEVELOPMENT_MODE` is strictly restricted to non-release builds
/// (`!kReleaseMode && _developmentModeRequested`). Even if
/// `--dart-define=CALORI_DEVELOPMENT_MODE=true` is explicitly supplied, a
/// release build (`kReleaseMode == true`) will NEVER enable development mode.
abstract final class CaloriAppConfig {
  static const bool _developmentModeRequested =
      bool.fromEnvironment(
    'CALORI_DEVELOPMENT_MODE',
    defaultValue: true,
  );

  static const bool caloriDevelopmentMode =
      !kReleaseMode && _developmentModeRequested;

  /// Pure evaluation of the release-safety gate for verification and testing
  /// across all four build/define configurations.
  static bool evaluateDevelopmentMode({
    required bool isReleaseMode,
    required bool developmentModeRequested,
  }) {
    return !isReleaseMode && developmentModeRequested;
  }

  /// Stable development user identifier used across local development sessions.
  static const String developmentUserId = 'dev-mock-user-001';

  /// Stable development mock user session (no passwords or fake production credentials).
  static const AuthSessionUser defaultDevelopmentUser = AuthSessionUser(
    id: developmentUserId,
    email: 'alex@calori.local',
    isDevelopmentMockUser: true,
  );

  /// Pre-completed development onboarding record so local development restarts
  /// do not repeatedly prompt for the 6-step onboarding flow.
  static const OnboardingRecord defaultDevelopmentOnboardingRecord =
      OnboardingRecord(
    userProfile: UserProfile(
      displayName: 'Alex Mercer',
      birthYear: 1996,
      heightCm: 178.0,
      energyEstimationMethod: EnergyEstimationMethod.weightBased,
      biologicalSex: BiologicalSex.male,
    ),
    bodyMeasurements: BodyMeasurements(
      currentWeightKg: 74.2,
    ),
    fitnessGoalPreferences: FitnessGoalPreferences(
      primaryGoal: FitnessGoalType.loseWeight,
      preferredPace: GoalPace.steady,
      targetWeightKg: 70.0,
    ),
    activityLevel: ActivityLevel.moderatelyActive,
    confirmedPersonalizationNotice: true,
    isCompleted: true,
  );
}

/// Riverpod provider exposing whether `CALORI_DEVELOPMENT_MODE` is enabled.
///
/// When `true`:
/// - [authRepositoryProvider] initializes [DevelopmentMockAuthRepository] with
///   [CaloriAppConfig.defaultDevelopmentUser].
/// - [userOnboardingRepositoryProvider] initializes with
///   [CaloriAppConfig.defaultDevelopmentOnboardingRecord].
///
/// When `false` (Production mode):
/// - Normal authentication and onboarding requirements are strictly enforced.
final caloriDevelopmentModeProvider = Provider<bool>(
  (ref) => CaloriAppConfig.caloriDevelopmentMode,
);
