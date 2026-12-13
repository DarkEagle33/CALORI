import 'package:calori_mobile/app/app_shell_screen.dart';
import 'package:calori_mobile/app/calori_app.dart';
import 'package:calori_mobile/core/config/app_config.dart';
import 'package:calori_mobile/core/theme/calori_theme_palette.dart';
import 'package:calori_mobile/core/theme/theme_persistence.dart';
import 'package:calori_mobile/features/auth/application/auth_controller.dart';
import 'package:calori_mobile/features/auth/domain/auth_models.dart';
import 'package:calori_mobile/features/auth/domain/auth_repository.dart';
import 'package:calori_mobile/features/companion/application/companion_controller.dart';
import 'package:calori_mobile/features/companion/domain/companion_models.dart';
import 'package:calori_mobile/features/companion/presentation/kibo_character_avatar.dart';
import 'package:calori_mobile/features/companion/presentation/kibo_companion_banner.dart';
import 'package:calori_mobile/features/onboarding/application/onboarding_controller.dart';
import 'package:calori_mobile/features/onboarding/domain/onboarding_models.dart';
import 'package:calori_mobile/features/onboarding/domain/onboarding_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Helper overrides representing a returning authenticated user with completed onboarding.
List<Override> _returningUserOverrides() {
  const mockUser = AuthSessionUser(
    id: 'dev-mock-user-001',
    email: 'alex@calori.local',
    isDevelopmentMockUser: true,
  );
  const completedRecord = OnboardingRecord(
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

  return [
    authRepositoryProvider.overrideWithValue(
      DevelopmentMockAuthRepository(initialUser: mockUser),
    ),
    userOnboardingRepositoryProvider.overrideWithValue(
      LocalDevelopmentUserOnboardingRepository(initialRecord: completedRecord),
    ),
  ];
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets(
      'CaloriApp renders English and Turkish localizations in Light Mode',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: _returningUserOverrides(),
        child: const CaloriApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('CALORI'), findsOneWidget);
    expect(find.text('CALORI Foundation Ready'), findsOneWidget);

    // Switch locale to Turkish via Riverpod state provider
    final element = tester.element(find.byType(CaloriApp));
    final container = ProviderScope.containerOf(element);
    container.read(appLocaleProvider.notifier).state = const Locale('tr');
    await tester.pumpAndSettle();

    expect(find.text('CALORI Altyapısı Hazır'), findsOneWidget);
  });

  testWidgets(
      'Bottom navigation has 5 destinations, renders all 5 screens, and displays Kibo on every screen',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: _returningUserOverrides(),
        child: const CaloriApp(),
      ),
    );
    await tester.pumpAndSettle();

    final navBar = tester.widget<NavigationBar>(
      find.byKey(const Key('calori_bottom_navigation')),
    );
    expect(navBar.destinations.length, 5);

    // 1. Home screen
    expect(find.text('Daily Calorie Summary'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('kibo_companion_home')),
      findsOneWidget,
    );
    expect(find.byType(KiboCompanionBanner), findsOneWidget);
    expect(find.byType(KiboCharacterSlot), findsOneWidget);

    // 2. Nutrition screen
    await tester.tap(find.text('Nutrition'));
    await tester.pumpAndSettle();
    expect(find.text('Daily Meal Overview'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('kibo_companion_nutrition')),
      findsOneWidget,
    );
    expect(find.byType(KiboCompanionBanner), findsOneWidget);

    // 3. Workout screen
    await tester.tap(find.text('Workout'));
    await tester.pumpAndSettle();
    expect(find.text('Workout Overview'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('kibo_companion_workout')),
      findsOneWidget,
    );
    expect(find.byType(KiboCompanionBanner), findsOneWidget);

    // 4. Analytics screen
    await tester.tap(find.text('Analytics'));
    await tester.pumpAndSettle();
    expect(find.text('Weight Trend (7-Day Placeholder)'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('kibo_companion_analytics')),
      findsOneWidget,
    );
    expect(find.byType(KiboCompanionBanner), findsOneWidget);

    // 5. Profile screen
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Alex Mercer'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('kibo_companion_profile')),
      findsOneWidget,
    );
    expect(find.byType(KiboCompanionBanner), findsOneWidget);
  });

  testWidgets(
      'Switching across all four themes updates palette colors while preserving Kibo character colors and layout',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: _returningUserOverrides(),
        child: const CaloriApp(),
      ),
    );
    await tester.pumpAndSettle();

    final appElement = tester.element(find.byType(CaloriApp));
    final container = ProviderScope.containerOf(appElement);

    expect(
      container.read(selectedThemePaletteProvider),
      CaloriThemePalette.amberWarm,
    );

    for (final palette in CaloriThemePalette.values) {
      await container
          .read(selectedThemePaletteProvider.notifier)
          .selectPalette(palette);
      await tester.pumpAndSettle();

      final shellContext = tester.element(find.byType(AppShellScreen));
      final theme = Theme.of(shellContext);
      final tokens = theme.extension<CaloriThemeTokens>()!;
      final expectedSpec = CaloriPaletteSpec.of(palette);

      expect(theme.colorScheme.primary, expectedSpec.primary);
      expect(theme.scaffoldBackgroundColor, expectedSpec.scaffoldBackground);
      expect(tokens.palette, palette);

      // Kibo character colors must remain invariant across all 4 themes
      expect(tokens.kiboFurOrange, KiboCharacterColors.furOrange);
      expect(tokens.kiboOutfitGreen, KiboCharacterColors.outfitForestGreen);
      expect(tokens.kiboHeadbandGreen, KiboCharacterColors.headbandGreen);
      expect(tokens.kiboPawGold, KiboCharacterColors.pawGold);
    }
  });

  testWidgets(
      'ThemePersistenceRepository defaults to Amber Warm, saves selected theme to SharedPreferences, and restores on startup',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final repo = SharedPreferencesThemePersistenceRepository();
    expect(await repo.loadSavedPalette(), isNull);

    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('first_launch_scope'),
        overrides: _returningUserOverrides(),
        child: const CaloriApp(),
      ),
    );
    await tester.pumpAndSettle();

    var appElement = tester.element(find.byType(CaloriApp));
    var container = ProviderScope.containerOf(appElement);
    expect(
      container.read(selectedThemePaletteProvider),
      CaloriThemePalette.amberWarm,
    );

    await container
        .read(selectedThemePaletteProvider.notifier)
        .selectPalette(CaloriThemePalette.tealTurquoise);
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    expect(
      prefs.getString(SharedPreferencesThemePersistenceRepository.storageKey),
      CaloriThemePalette.tealTurquoise.storageKey,
    );
    expect(await repo.loadSavedPalette(), CaloriThemePalette.tealTurquoise);

    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('restarted_launch_scope'),
        overrides: _returningUserOverrides(),
        child: const CaloriApp(),
      ),
    );
    await tester.pumpAndSettle();

    appElement = tester.element(find.byType(CaloriApp));
    container = ProviderScope.containerOf(appElement);
    expect(
      container.read(selectedThemePaletteProvider),
      CaloriThemePalette.tealTurquoise,
    );
  });

  testWidgets(
      'Kibo companion supports all 6 animation states and AI Assistant opens from shell',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: _returningUserOverrides(),
        child: const CaloriApp(),
      ),
    );
    await tester.pumpAndSettle();

    final appElement = tester.element(find.byType(CaloriApp));
    final container = ProviderScope.containerOf(appElement);
    final companionController = container.read(kiboCompanionProvider.notifier);

    expect(KiboAnimationState.values.length, 6);
    for (final state in KiboAnimationState.values) {
      companionController.setAnimationState(state);
      await tester.pump();
      expect(container.read(kiboCompanionProvider).animationState, state);
    }

    await tester.tap(find.byKey(const Key('app_bar_ai_assistant_button')));
    await tester.pumpAndSettle();
    expect(find.text('CALORI AI Assistant'), findsOneWidget);
  });

  testWidgets(
      'Authentication screens validate email/password, toggle password visibility, and do not fake live Supabase auth',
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

    // Unauthenticated users start on WelcomeScreen with Kibo greeting
    expect(find.text('Welcome to CALORI'), findsOneWidget);
    expect(find.byType(KiboCharacterSlot), findsOneWidget);

    // Navigate Welcome -> Sign Up
    await tester.tap(find.byKey(const Key('welcome_signup_button')));
    await tester.pumpAndSettle();
    expect(find.text('Create Your CALORI Account'), findsWidgets);

    // Submit empty Sign Up form -> validation errors
    await tester.tap(find.byKey(const Key('signup_submit_button')));
    await tester.pumpAndSettle();
    expect(
      find.text('Please enter a valid email address.'),
      findsOneWidget,
    );
    expect(
      find.text(
        'Password must be at least 8 characters and include letters and numbers.',
      ),
      findsOneWidget,
    );

    // Toggle password visibility
    await tester.tap(
      find.byKey(const Key('signup_password_visibility_toggle')),
    );
    await tester.pump();

    // Enter valid email and password, but mismatched confirm password
    await tester.enterText(
      find.byKey(const Key('signup_email_field')),
      'newuser@example.com',
    );
    await tester.enterText(
      find.byKey(const Key('signup_password_field')),
      'Password123',
    );
    await tester.enterText(
      find.byKey(const Key('signup_confirm_password_field')),
      'Different123',
    );
    await tester.tap(find.byKey(const Key('signup_submit_button')));
    await tester.pumpAndSettle();
    expect(find.text('Passwords do not match.'), findsOneWidget);

    // Fix confirm password and submit -> UnconnectedSupabaseAuthRepository reports not connected
    await tester.enterText(
      find.byKey(const Key('signup_confirm_password_field')),
      'Password123',
    );
    await tester.tap(find.byKey(const Key('signup_submit_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('signup_error_banner')), findsOneWidget);

    // Navigate Sign Up -> Login -> Forgot Password
    await tester.tap(find.byKey(const Key('signup_to_login_button')));
    await tester.pumpAndSettle();
    expect(find.text('Welcome Back'), findsWidgets);

    await tester.tap(find.byKey(const Key('login_forgot_password_button')));
    await tester.pumpAndSettle();
    expect(find.text('Reset Password'), findsWidgets);

    await tester.tap(find.byKey(const Key('forgot_submit_button')));
    await tester.pumpAndSettle();
    expect(find.text('Please enter a valid email address.'), findsOneWidget);
  });

  testWidgets(
      'Onboarding 6-step flow validates metric ranges, preserves optional fields as null, supports summary editing, and completes to shell',
      (WidgetTester tester) async {
    final onboardingRepo = LocalDevelopmentUserOnboardingRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(
            DevelopmentMockAuthRepository(),
          ),
          userOnboardingRepositoryProvider.overrideWithValue(onboardingRepo),
        ],
        child: const CaloriApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Welcome -> Login -> Sign in via DevelopmentMockAuthRepository -> Onboarding Step 1
    await tester.tap(find.byKey(const Key('welcome_login_button')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('login_email_field')),
      'tester@calori.local',
    );
    await tester.enterText(
      find.byKey(const Key('login_password_field')),
      'SecurePass123',
    );
    await tester.tap(find.byKey(const Key('login_submit_button')));
    await tester.pumpAndSettle();

    // Step 1: Personal Info
    expect(
      find.text('Step 1 of 6 • Personal Information'),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('onboarding_kibo_personalInfo')),
      findsOneWidget,
    );

    // Test metric height validation (reject 80 cm)
    await tester.enterText(
      find.byKey(const Key('onboarding_name_field')),
      'Deniz Kaya',
    );
    await tester.enterText(
      find.byKey(const Key('onboarding_birth_year_field')),
      '1995',
    );
    await tester.enterText(
      find.byKey(const Key('onboarding_height_cm_field')),
      '80',
    );
    await tester.tap(find.byKey(const Key('onboarding_continue_button')));
    await tester.pumpAndSettle();
    expect(
      find.text('Enter a realistic height between 100 and 250 cm.'),
      findsOneWidget,
    );

    // Enter valid height (172 cm) and switch to leanMassBased (biological sex not required)
    await tester.enterText(
      find.byKey(const Key('onboarding_height_cm_field')),
      '172',
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const Key('onboarding_method_lean_mass')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboarding_method_lean_mass')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('onboarding_sex_female')), findsNothing);

    await tester.tap(find.byKey(const Key('onboarding_continue_button')));
    await tester.pumpAndSettle();

    // Step 2: Body Measurements
    expect(
      find.text('Step 2 of 6 • Body Measurements'),
      findsOneWidget,
    );

    // Test metric weight validation (reject 15 kg)
    await tester.enterText(
      find.byKey(const Key('onboarding_weight_kg_field')),
      '15',
    );
    await tester.tap(find.byKey(const Key('onboarding_continue_button')));
    await tester.pumpAndSettle();
    expect(
      find.text('Enter a realistic weight between 30 and 300 kg.'),
      findsOneWidget,
    );

    // Enter valid weight (68.5 kg) and leave optional waist/hip/neck/body-fat blank
    await tester.enterText(
      find.byKey(const Key('onboarding_weight_kg_field')),
      '68.5',
    );
    await tester.tap(find.byKey(const Key('onboarding_continue_button')));
    await tester.pumpAndSettle();

    // Step 3: Fitness Goals
    expect(find.text('Step 3 of 6 • Fitness Goals'), findsOneWidget);
    await tester.tap(
      find.byKey(const ValueKey('onboarding_goal_build_muscle')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboarding_continue_button')));
    await tester.pumpAndSettle();

    // Step 4: Activity Level
    expect(find.text('Step 4 of 6 • Activity Level'), findsOneWidget);
    await tester.tap(
      find.byKey(const ValueKey('onboarding_lifestyle_lightly_active')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboarding_continue_button')));
    await tester.pumpAndSettle();

    // Step 5: Goal Preferences (target weight & target date are optional for build_muscle)
    expect(find.text('Step 5 of 6 • Goal Preferences'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('onboarding_pace_gradual')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboarding_continue_button')));
    await tester.pumpAndSettle();

    // Step 6: Summary
    expect(find.text('Step 6 of 6 • Review & Confirm'), findsOneWidget);
    expect(find.textContaining('Deniz Kaya'), findsOneWidget);
    expect(find.textContaining('Not provided'), findsWidgets);

    // Summary Editing: tap Edit on Personal Info -> jumps back to Step 1
    await tester.tap(find.byKey(const Key('summary_edit_personal')));
    await tester.pumpAndSettle();
    expect(
      find.text('Step 1 of 6 • Personal Information'),
      findsOneWidget,
    );
    await tester.enterText(
      find.byKey(const Key('onboarding_name_field')),
      'Deniz K. Updated',
    );

    // Return to Summary
    final appElement = tester.element(find.byType(CaloriApp));
    final container = ProviderScope.containerOf(appElement);
    container
        .read(onboardingControllerProvider.notifier)
        .goToStep(OnboardingStep.summary);
    await tester.pumpAndSettle();
    expect(find.textContaining('Deniz K. Updated'), findsOneWidget);

    // Require explicit confirmation before completing onboarding
    await tester.tap(find.byKey(const Key('onboarding_complete_button')));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Please confirm the summary notice before completing onboarding.',
      ),
      findsOneWidget,
    );

    // Check confirmation checkbox and complete onboarding
    await tester.ensureVisible(
      find.byKey(const Key('onboarding_summary_confirm_checkbox')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('onboarding_summary_confirm_checkbox')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboarding_complete_button')));
    await tester.pumpAndSettle();

    // Verify saved record in repository (optional fields remain null, not assumed defaults)
    final savedRecord = await onboardingRepo.loadOnboardingRecord();
    expect(savedRecord, isNotNull);
    expect(savedRecord!.userProfile.displayName, 'Deniz K. Updated');
    expect(savedRecord.userProfile.biologicalSex, isNull);
    expect(savedRecord.bodyMeasurements.currentWeightKg, 68.5);
    expect(savedRecord.bodyMeasurements.waistCm, isNull);
    expect(savedRecord.fitnessGoalPreferences.targetWeightKg, isNull);

    // Verify navigation reached Main Application Shell
    expect(find.byType(AppShellScreen), findsOneWidget);
    expect(
      find.byKey(const Key('calori_bottom_navigation')),
      findsOneWidget,
    );
  });
}
