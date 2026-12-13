import 'package:calori_mobile/app/app_shell_screen.dart';
import 'package:calori_mobile/app/calori_app.dart';
import 'package:calori_mobile/core/config/app_config.dart';
import 'package:calori_mobile/core/theme/calori_theme_palette.dart';
import 'package:calori_mobile/core/theme/theme_persistence.dart';
import 'package:calori_mobile/features/auth/application/auth_controller.dart';
import 'package:calori_mobile/features/auth/domain/auth_repository.dart';
import 'package:calori_mobile/features/auth/presentation/welcome_screen.dart';
import 'package:calori_mobile/features/onboarding/application/onboarding_controller.dart';
import 'package:calori_mobile/features/onboarding/presentation/onboarding_flow_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test(
    'Release safety gate enforces all 4 build and dart-define configurations and never enables Development Mode in Release builds',
    () {
      // 1. Debug build, no dart-define (defaultValue: true) -> Development Mode enabled
      expect(
        CaloriAppConfig.evaluateDevelopmentMode(
          isReleaseMode: false,
          developmentModeRequested: true,
        ),
        isTrue,
      );

      // 2. Debug build, CALORI_DEVELOPMENT_MODE=false -> Development Mode disabled
      expect(
        CaloriAppConfig.evaluateDevelopmentMode(
          isReleaseMode: false,
          developmentModeRequested: false,
        ),
        isFalse,
      );

      // 3. Release build, no dart-define (defaultValue: true) -> Development Mode disabled
      expect(
        CaloriAppConfig.evaluateDevelopmentMode(
          isReleaseMode: true,
          developmentModeRequested: true,
        ),
        isFalse,
      );

      // 4. Release build, CALORI_DEVELOPMENT_MODE=true explicitly supplied -> Development Mode STILL disabled
      expect(
        CaloriAppConfig.evaluateDevelopmentMode(
          isReleaseMode: true,
          developmentModeRequested: true,
        ),
        isFalse,
      );

      // Also verify Release build with CALORI_DEVELOPMENT_MODE=false -> Development Mode disabled
      expect(
        CaloriAppConfig.evaluateDevelopmentMode(
          isReleaseMode: true,
          developmentModeRequested: false,
        ),
        isFalse,
      );

      // Verify compile-time constant matches !kReleaseMode && bool.fromEnvironment('CALORI_DEVELOPMENT_MODE', defaultValue: true)
      const expectedCompileTimeValue =
          ! bool.fromEnvironment('dart.vm.product') &&
              bool.fromEnvironment('CALORI_DEVELOPMENT_MODE', defaultValue: true);
      expect(CaloriAppConfig.caloriDevelopmentMode, expectedCompileTimeValue);
    },
  );

  testWidgets(
    'Development mode opens AppShellScreen directly with stable dev user ID, skips repeated onboarding, and preserves Nutrition, Workout, Analytics, Kibo, and theme persistence',
    (WidgetTester tester) async {
      // Launch CaloriApp with Development Mode enabled (Configuration 1: Debug build, defaultValue: true)
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            caloriDevelopmentModeProvider.overrideWithValue(
              CaloriAppConfig.evaluateDevelopmentMode(
                isReleaseMode: false,
                developmentModeRequested: true,
              ),
            ),
          ],
          child: const CaloriApp(),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Directly enters AppShellScreen, skipping WelcomeScreen and OnboardingFlowScreen
      expect(find.byType(AppShellScreen), findsOneWidget);
      expect(find.byType(WelcomeScreen), findsNothing);
      expect(find.byType(OnboardingFlowScreen), findsNothing);

      final element = tester.element(find.byType(CaloriApp));
      final container = ProviderScope.containerOf(element);

      // 2. Uses DevelopmentMockAuthRepository and stable user ID ('dev-mock-user-001')
      final authRepo = container.read(authRepositoryProvider);
      expect(authRepo, isA<DevelopmentMockAuthRepository>());
      final initialUser = container.read(authControllerProvider).currentUser;
      expect(initialUser, isNotNull);
      expect(initialUser!.id, CaloriAppConfig.developmentUserId);
      expect(initialUser.id, 'dev-mock-user-001');
      expect(initialUser.isDevelopmentMockUser, isTrue);

      // 3. Onboarding is already marked complete and not repeatedly requested
      final onboardingState = container.read(onboardingControllerProvider);
      expect(onboardingState.isOnboardingComplete, isTrue);

      // 4. Navigate across Nutrition, Workout, Analytics, and Profile; verify user instance is not recreated
      await tester.tap(find.text('Nutrition'));
      await tester.pumpAndSettle();
      expect(find.text('Daily Meal Overview'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('kibo_companion_nutrition')),
        findsOneWidget,
      );

      await tester.tap(find.text('Workout'));
      await tester.pumpAndSettle();
      expect(find.text('Workout Overview'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('kibo_companion_workout')),
        findsOneWidget,
      );

      await tester.tap(find.text('Analytics'));
      await tester.pumpAndSettle();
      expect(
        find.text('Weight Trend (7-Day Placeholder)'),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('kibo_companion_analytics')),
        findsOneWidget,
      );

      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Alex Mercer'), findsOneWidget);

      final userAfterNavigation =
          container.read(authControllerProvider).currentUser;
      expect(identical(initialUser, userAfterNavigation), isTrue);

      // 5. Theme preference persistence continues to work
      await container
          .read(selectedThemePaletteProvider.notifier)
          .selectPalette(CaloriThemePalette.deepBlue);
      await tester.pumpAndSettle();
      expect(
        container.read(selectedThemePaletteProvider),
        CaloriThemePalette.deepBlue,
      );
    },
  );

  testWidgets(
    'Production mode (CALORI_DEVELOPMENT_MODE=false) retains the existing authentication and onboarding flow',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            caloriDevelopmentModeProvider.overrideWithValue(false),
          ],
          child: const CaloriApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Must start on WelcomeScreen and NOT bypass authentication
      expect(find.byType(WelcomeScreen), findsOneWidget);
      expect(find.byType(AppShellScreen), findsNothing);
      expect(find.text('Welcome to CALORI'), findsOneWidget);

      final element = tester.element(find.byType(CaloriApp));
      final container = ProviderScope.containerOf(element);

      expect(
        container.read(authRepositoryProvider),
        isA<UnconnectedSupabaseAuthRepository>(),
      );
      expect(container.read(authControllerProvider).isAuthenticated, isFalse);
      expect(
        container.read(onboardingControllerProvider).isOnboardingComplete,
        isFalse,
      );
    },
  );

  testWidgets(
    'Release build safety: even when CALORI_DEVELOPMENT_MODE=true is supplied, release mode forces WelcomeScreen and UnconnectedSupabaseAuthRepository',
    (WidgetTester tester) async {
      final releaseWithDevModeTrue = CaloriAppConfig.evaluateDevelopmentMode(
        isReleaseMode: true,
        developmentModeRequested: true,
      );
      expect(releaseWithDevModeTrue, isFalse);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            caloriDevelopmentModeProvider
                .overrideWithValue(releaseWithDevModeTrue),
          ],
          child: const CaloriApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(WelcomeScreen), findsOneWidget);
      expect(find.byType(AppShellScreen), findsNothing);

      final element = tester.element(find.byType(CaloriApp));
      final container = ProviderScope.containerOf(element);

      expect(
        container.read(authRepositoryProvider),
        isA<UnconnectedSupabaseAuthRepository>(),
      );
      expect(container.read(authControllerProvider).isAuthenticated, isFalse);
      expect(
        container.read(onboardingControllerProvider).isOnboardingComplete,
        isFalse,
      );
    },
  );
}
