import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:calori_mobile/core/localization/app_localizations.dart';
import 'package:calori_mobile/features/nutrition/application/hydration_settings_controller.dart';
import 'package:calori_mobile/features/nutrition/application/nutrition_controller.dart';
import 'package:calori_mobile/features/nutrition/domain/nutrition_repository.dart';
import 'package:calori_mobile/features/nutrition/presentation/hydration_tracker_sheet.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('HydrationSettingsState', () {
    test('calculates weight-based target and active-day boost accurately', () {
      const settings = HydrationSettingsState(
        isCustomTargetEnabled: false,
        activeDayBoostEnabled: true,
        activeDayBoostMl: 500,
      );

      // 80 kg * 35 ml = 2800 ml
      expect(
        settings.resolveEffectiveTargetMl(
          weightKg: 80.0,
          hasActiveWorkoutOrActivity: false,
        ),
        2800,
      );

      // With active workout/activity -> +500 ml = 3300 ml
      expect(
        settings.resolveEffectiveTargetMl(
          weightKg: 80.0,
          hasActiveWorkoutOrActivity: true,
        ),
        3300,
      );
    });

    test('computes consecutive hydration streak days correctly', () {
      const settings = HydrationSettingsState(
        completedDateKeys: ['2026-04-04', '2026-04-05', '2026-04-06'],
      );
      expect(settings.currentStreakDays('2026-04-06'), 3);
      expect(settings.currentStreakDays('2026-04-07'), 3);
      expect(settings.currentStreakDays('2026-04-08'), 0);
    });
  });

  group('HydrationTrackerSheet widget', () {
    testWidgets(
      'renders circular ring, logs preset & custom amounts, supports undo and target customization',
      (tester) async {
        final repo = LocalDevelopmentNutritionRepository(seedInitialData: false);
        final container = ProviderContainer(
          overrides: [
            nutritionRepositoryProvider.overrideWithValue(repo),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              locale: const Locale('tr'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: const Scaffold(
                body: HydrationTrackerSheet(
                  weightKg: 70.0,
                  hasActiveWorkoutOrActivity: false,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('hydration_sheet_ring_gauge')),
          findsOneWidget,
        );
        expect(find.text('0.00 L'), findsOneWidget);

        // Tap Small Bottle (+500 ml).
        await tester.tap(
          find.byKey(const ValueKey('hydration_preset_small_bottle')),
        );
        await tester.pumpAndSettle();
        expect(find.text('0.50 L'), findsOneWidget);

        // Enter custom 300 ml and add.
        await tester.enterText(
          find.byKey(const ValueKey('hydration_custom_ml_input')),
          '300',
        );
        await tester.tap(
          find.byKey(const ValueKey('hydration_custom_ml_add_button')),
        );
        await tester.pumpAndSettle();
        expect(find.text('0.80 L'), findsOneWidget);

        // Undo last entry (300 ml) -> back to 0.50 L.
        await tester.tap(find.byKey(const ValueKey('hydration_undo_button')));
        await tester.pumpAndSettle();
        expect(find.text('0.50 L'), findsOneWidget);

        // Switch to Goal & Reminders tab and enable custom target.
        await tester.tap(find.byKey(const ValueKey('hydration_tab_settings')));
        await tester.pumpAndSettle();
        expect(find.text('Özel Günlük Su Hedefi'), findsOneWidget);
        expect(find.text('Akıllı Su Hatırlatıcıları'), findsOneWidget);
      },
    );
  });
}
