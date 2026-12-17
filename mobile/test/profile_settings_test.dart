import 'package:calori_mobile/app/app_shell_screen.dart';
import 'package:calori_mobile/app/calori_app.dart';
import 'package:calori_mobile/core/theme/calori_theme_palette.dart';
import 'package:calori_mobile/core/theme/theme_persistence.dart';
import 'package:calori_mobile/features/analytics/application/analytics_controller.dart';
import 'package:calori_mobile/features/auth/application/auth_controller.dart';
import 'package:calori_mobile/features/auth/presentation/welcome_screen.dart';
import 'package:calori_mobile/features/companion/application/companion_controller.dart';
import 'package:calori_mobile/features/companion/domain/companion_models.dart';
import 'package:calori_mobile/features/onboarding/application/onboarding_controller.dart';
import 'package:calori_mobile/features/onboarding/domain/onboarding_models.dart';
import 'package:calori_mobile/features/profile/application/profile_settings_controller.dart';
import 'package:calori_mobile/features/profile/domain/app_settings_repository.dart';
import 'package:calori_mobile/features/profile/domain/profile_settings_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('UnitConverter, ProfileCompletion & Domain Settings Unit Tests', () {
    test(
      'UnitConverter converts between metric and imperial at boundaries without mutating canonical values',
      () {
        const canonicalWeightKg = 74.2;
        const canonicalHeightCm = 178.0;
        const canonicalWaistCm = 81.3;

        expect(UnitConverter.kgToLb(canonicalWeightKg), closeTo(163.6, 0.1));
        expect(
          UnitConverter.lbToKg(UnitConverter.kgToLb(canonicalWeightKg)),
          closeTo(canonicalWeightKg, 0.1),
        );

        expect(
          UnitConverter.cmToInches(canonicalWaistCm),
          closeTo(32.0, 0.1),
        );
        expect(
          UnitConverter.inchesToCm(32.0),
          closeTo(canonicalWaistCm, 0.1),
        );

        final ftIn = UnitConverter.cmToFeetAndInches(canonicalHeightCm);
        expect(ftIn.feet, 5);
        expect(ftIn.inches, closeTo(10.1, 0.1));

        expect(
          UnitConverter.formatWeight(
            canonicalWeightKg,
            MeasurementUnitSystem.metric,
          ),
          '74.2 kg',
        );
        expect(
          UnitConverter.formatWeight(
            canonicalWeightKg,
            MeasurementUnitSystem.imperial,
          ),
          '163.6 lb',
        );

        // Parsing imperial input converts back to canonical metric kg/cm
        expect(
          UnitConverter.parseWeightInputToCanonicalKg(
            '163.6',
            MeasurementUnitSystem.imperial,
          ),
          closeTo(74.2, 0.1),
        );
        expect(
          UnitConverter.parseLengthInputToCanonicalCm(
            '32.0',
            MeasurementUnitSystem.imperial,
          ),
          closeTo(81.3, 0.1),
        );
      },
    );

    test(
      'KiboPreferences affect future Kibo behavior (personality framing, frequency, and proactive reaction toggle)',
      () {
        final controller = KiboCompanionController();

        // Default: friendly + proactive enabled
        controller.triggerContextualReaction(
          KiboContextualReaction.mealConfirmed,
        );
        expect(
          controller.state.contextualReaction,
          KiboContextualReaction.mealConfirmed,
        );
        expect(controller.state.animationState, KiboAnimationState.happy);

        // Disable proactive reactions -> future domain events do not overwrite Kibo state
        controller.setAnimationState(KiboAnimationState.idle);
        controller.updatePreferences(
          const KiboPreferences(
            interactionFrequency: KiboInteractionFrequency.balanced,
            personality: KiboCommunicationPersonality.analytical,
            proactiveReactionsEnabled: false,
          ),
        );
        expect(
          controller.state.expression,
          KiboFacialExpression.curious,
        );

        controller.triggerContextualReaction(
          KiboContextualReaction.workoutStarted,
        );
        // Should remain idle because proactive reactions are disabled
        expect(controller.state.animationState, KiboAnimationState.idle);

        // Minimal frequency with proactive enabled suppresses minor transient events
        controller.updatePreferences(
          const KiboPreferences(
            interactionFrequency: KiboInteractionFrequency.minimal,
            personality: KiboCommunicationPersonality.supportive,
            proactiveReactionsEnabled: true,
          ),
        );
        controller.triggerContextualReaction(
          KiboContextualReaction.workoutRestingBetweenSets,
        );
        expect(controller.state.animationState, KiboAnimationState.idle);

        // Major milestone still updates animation state
        controller.triggerContextualReaction(
          KiboContextualReaction.personalRecordAchieved,
        );
        expect(controller.state.animationState, KiboAnimationState.happy);
      },
    );

    test(
      'AppSettingsRepository persists and restores language, unit system, notifications, Kibo preferences, and AI provider slot',
      () async {
        final repo = SharedPreferencesAppSettingsRepository();

        await repo.saveLanguage(SupportedAppLanguage.turkish);
        await repo.saveUnitSystem(MeasurementUnitSystem.imperial);
        await repo.saveNotificationPreferences(
          const NotificationPreferences(
            mealRemindersEnabled: false,
            waterRemindersEnabled: true,
            workoutRemindersEnabled: false,
            progressSummariesEnabled: true,
            kiboNotificationsEnabled: false,
          ),
        );
        await repo.saveKiboPreferences(
          const KiboPreferences(
            interactionFrequency: KiboInteractionFrequency.active,
            personality: KiboCommunicationPersonality.energetic,
            proactiveReactionsEnabled: false,
          ),
        );
        await repo.saveAiProviderSettings(
          const AiProviderSettingsState(
            selectedProvider: AiProviderType.customApi,
            customEndpointHint: 'https://proxy.calori.local/v1',
          ),
        );

        expect(await repo.loadLanguage(), SupportedAppLanguage.turkish);
        expect(await repo.loadUnitSystem(), MeasurementUnitSystem.imperial);

        final loadedNotifs = await repo.loadNotificationPreferences();
        expect(loadedNotifs.mealRemindersEnabled, isFalse);
        expect(loadedNotifs.waterRemindersEnabled, isTrue);
        expect(loadedNotifs.workoutRemindersEnabled, isFalse);
        expect(loadedNotifs.kiboNotificationsEnabled, isFalse);

        final loadedKibo = await repo.loadKiboPreferences();
        expect(
          loadedKibo.interactionFrequency,
          KiboInteractionFrequency.active,
        );
        expect(
          loadedKibo.personality,
          KiboCommunicationPersonality.energetic,
        );
        expect(loadedKibo.proactiveReactionsEnabled, isFalse);

        final loadedAi = await repo.loadAiProviderSettings();
        expect(loadedAi.selectedProvider, AiProviderType.customApi);
        expect(loadedAi.isConnected, isFalse);
        expect(
          loadedAi.connectionStatus,
          AiProviderConnectionStatus.disconnectedNotConfigured,
        );
        expect(loadedAi.customEndpointHint, 'https://proxy.calori.local/v1');
      },
    );
  });

  group('ProfileScreen Widget, Editing, Synchronization & Settings Tests', () {
    testWidgets(
      'Profile editing, Goals editing, Analytics propagation without target overwrite, and Body Measurements weight sync without duplicates',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          const ProviderScope(
            child: CaloriApp(),
          ),
        );
        await tester.pumpAndSettle();

        // Navigate to Profile tab
        await tester.tap(find.text('Profile'));
        await tester.pumpAndSettle();

        final element = tester.element(find.byType(CaloriApp));
        final container = ProviderScope.containerOf(element);

        // Verify initial Profile Dashboard displays Alex Mercer, email, completion bar, and synced weight (74.2 kg)
        expect(find.textContaining('Alex Mercer'), findsOneWidget);
        expect(find.text('alex@calori.local'), findsWidgets);
        expect(
          find.byKey(const Key('profile_completion_progress_bar')),
          findsOneWidget,
        );
        expect(find.text('74.2 kg'), findsWidgets);

        // 1. Edit Personal Info via PersonalInfoEditSheet
        await tester.tap(
          find.byKey(const Key('profile_edit_personal_info_button')),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('profile_edit_name_field')),
          'Alex M. Sterling',
        );
        await tester.enterText(
          find.byKey(const Key('profile_edit_birth_year_field')),
          '1994',
        );
        await tester.enterText(
          find.byKey(const Key('profile_edit_height_field')),
          '180.0',
        );
        await tester.tap(
          find.byKey(const Key('profile_personal_info_save_button')),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('Alex M. Sterling'), findsOneWidget);
        expect(find.text('180.0 cm'), findsWidgets);

        // 2. Edit Goals via GoalsEditSheet -> propagates to Analytics without changing confirmed calorie target
        final initialCalorieTarget = container
            .read(analyticsControllerProvider)
            .nutritionSummary
            .confirmedCalorieTargetKcal;

        await tester.ensureVisible(
          find.byKey(const Key('profile_edit_goals_button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('profile_edit_goals_button')));
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey('profile_goal_gain_weight')),
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('profile_goal_target_weight_field')),
          '78.0',
        );
        await tester.tap(
          find.byKey(const ValueKey('profile_pace_focused')),
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const Key('profile_goals_save_button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('profile_goals_save_button')));
        await tester.pumpAndSettle();

        // Verify shared onboarding state & AnalyticsController updated automatically
        final updatedAnalytics = container.read(analyticsControllerProvider);
        expect(
          updatedAnalytics.weightHistory.optionalPrimaryGoal,
          FitnessGoalType.gainWeight,
        );
        expect(updatedAnalytics.weightHistory.optionalTargetWeightKg, 78.0);
        // Calorie target was NOT automatically overwritten when profile goals changed
        expect(
          updatedAnalytics.nutritionSummary.confirmedCalorieTargetKcal,
          initialCalorieTarget,
        );

        // 3. Edit Body Measurements -> updates weight in AnalyticsRepository in-place without duplicates, and preserves/clears optional fields
        final countBeforeWeightSync = container
            .read(analyticsControllerProvider)
            .weightHistory
            .measurements
            .length;

        await tester.ensureVisible(
          find.byKey(const Key('profile_edit_measurements_button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('profile_edit_measurements_button')),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('profile_measurements_weight_field')),
          '73.8',
        );
        await tester.enterText(
          find.byKey(const Key('profile_measurements_waist_field')),
          '80.0',
        );
        await tester.tap(
          find.byKey(const Key('profile_measurements_save_button')),
        );
        await tester.pumpAndSettle();

        final afterSyncMeasurements = container
            .read(analyticsControllerProvider)
            .weightHistory
            .measurements;
        // No duplicate weight record was created for '2026-04-06'
        expect(afterSyncMeasurements.length, countBeforeWeightSync);
        expect(afterSyncMeasurements.last.weightKg, 73.8);
        expect(
          container
              .read(onboardingControllerProvider)
              .completedRecord!
              .bodyMeasurements
              .waistCm,
          80.0,
        );
        expect(
          container
              .read(onboardingControllerProvider)
              .completedRecord!
              .bodyMeasurements
              .hipCm,
          isNull,
        );

        // Clear optional measurements back to null
        await tester.tap(
          find.byKey(const Key('profile_edit_measurements_button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('profile_measurements_clear_optional_button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('profile_measurements_save_button')),
        );
        await tester.pumpAndSettle();

        expect(
          container
              .read(onboardingControllerProvider)
              .completedRecord!
              .bodyMeasurements
              .waistCm,
          isNull,
        );
      },
    );

    testWidgets(
      'Switching unit preferences (Metric <-> Imperial), Language (EN <-> TR), Theme Palettes, Notifications, Kibo Preferences, AI Provider, and Sign Out',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          const ProviderScope(
            child: CaloriApp(),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Profile'));
        await tester.pumpAndSettle();

        final element = tester.element(find.byType(CaloriApp));
        final container = ProviderScope.containerOf(element);

        final profileScrollable = find.byType(Scrollable).first;

        // 1. Switch to Imperial units -> display changes to lb & ft/in while canonical metric values remain 74.2 kg and 178.0 cm
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('profile_unit_imperial')),
          200,
          scrollable: profileScrollable,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('profile_unit_imperial')));
        await tester.pumpAndSettle();

        final canonicalRecord =
            container.read(onboardingControllerProvider).completedRecord!;
        expect(canonicalRecord.bodyMeasurements.currentWeightKg, 74.2);
        expect(canonicalRecord.userProfile.heightCm, 178.0);
        expect(
          container.read(profileSettingsControllerProvider).unitSystem,
          MeasurementUnitSystem.imperial,
        );

        // 2. Switch Language to Turkish -> immediately updates UI to Turkish
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('profile_language_tr')),
          -150,
          scrollable: profileScrollable,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('profile_language_tr')));
        await tester.pumpAndSettle();

        expect(find.text('Uygulama Dili'), findsOneWidget);

        // Switch back to English for English string assertions below
        await tester.tap(find.byKey(const ValueKey('profile_language_en')));
        await tester.pumpAndSettle();

        // 3. Notification preference toggles
        await tester.scrollUntilVisible(
          find.byKey(const Key('profile_notif_meals_switch')),
          200,
          scrollable: profileScrollable,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('profile_notif_meals_switch')));
        await tester.pumpAndSettle();
        expect(
          container
              .read(profileSettingsControllerProvider)
              .notificationPreferences
              .mealRemindersEnabled,
          isFalse,
        );

        // 4. Kibo companion preferences
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('profile_kibo_personality_analytical')),
          200,
          scrollable: profileScrollable,
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('profile_kibo_personality_analytical')),
        );
        await tester.pumpAndSettle();
        expect(
          container.read(kiboCompanionProvider).preferences.personality,
          KiboCommunicationPersonality.analytical,
        );

        // 5. AI Provider & Personal BYOK API Key sheet (located in top Bento grid)
        await tester.scrollUntilVisible(
          find.byKey(const Key('profile_ai_provider_config_button')),
          -200,
          scrollable: profileScrollable,
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('profile_ai_provider_config_button')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('ai_provider_user_api_key_field')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const ValueKey('ai_provider_option_openai')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('ai_provider_save_button')));
        await tester.pumpAndSettle();

        expect(
          container
              .read(profileSettingsControllerProvider)
              .aiProviderSettings
              .selectedProvider,
          AiProviderType.openAi,
        );
        expect(
          container
              .read(profileSettingsControllerProvider)
              .aiProviderSettings
              .isConnected,
          isFalse,
        );

        // Switch across all 4 themes
        for (final palette in CaloriThemePalette.values) {
          await container
              .read(selectedThemePaletteProvider.notifier)
              .selectPalette(palette);
          await tester.pumpAndSettle();
          expect(container.read(selectedThemePaletteProvider), palette);
        }

        // 6. Sign Out -> clears currentUser and routes to WelcomeScreen
        await tester.scrollUntilVisible(
          find.byKey(const Key('profile_sign_out_button')),
          200,
          scrollable: profileScrollable,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('profile_sign_out_button')));
        await tester.pumpAndSettle();

        expect(container.read(authControllerProvider).isAuthenticated, isFalse);
        expect(find.byType(WelcomeScreen), findsOneWidget);
        expect(find.byType(AppShellScreen), findsNothing);
      },
    );
  });
}
