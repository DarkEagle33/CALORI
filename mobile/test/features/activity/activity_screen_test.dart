import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:calori_mobile/core/localization/app_localizations.dart';
import 'package:calori_mobile/core/theme/app_theme.dart';
import 'package:calori_mobile/core/theme/calori_theme_palette.dart';
import 'package:calori_mobile/features/activity/activity_screen.dart';
import 'package:calori_mobile/features/activity/application/activity_controller.dart';
import 'package:calori_mobile/features/activity/application/health_sync_controller.dart';
import 'package:calori_mobile/features/activity/domain/activity_models.dart';
import 'package:calori_mobile/features/activity/domain/activity_repository.dart';
import 'package:calori_mobile/features/activity/domain/health_data_source.dart';

class _StubHealthDataSource implements HealthDataSource {
  _StubHealthDataSource(this.snapshot);

  final DailyHealthSnapshot snapshot;

  @override
  String get sourceCode => snapshot.source;

  @override
  String get originPackage => snapshot.originPackage;

  @override
  String displayName({required bool isTr}) => 'Google Health Connect';

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<bool> requestPermissions() async => true;

  @override
  Future<HealthDataReadResult> readDay({
    required String dateKey,
    double? userWeightKg,
  }) async {
    return HealthDataReadResult.success(snapshot);
  }
}

void main() {
  Widget buildTestWidget({required ActivityRepository repository}) {
    return ProviderScope(
      overrides: [
        activityRepositoryProvider.overrideWithValue(repository),
      ],
      child: MaterialApp(
        theme: AppTheme.buildTheme(CaloriThemePalette.amberWarm),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const ActivityScreen(),
      ),
    );
  }

  group('ActivityScreen Widget & UI Tests', () {
    testWidgets('Renders empty state when no activities are logged for date', (tester) async {
      final repository = LocalDevelopmentActivityRepository(seedInitialData: false);

      await tester.pumpWidget(buildTestWidget(repository: repository));
      await tester.pumpAndSettle();

      expect(find.text('Daily Activity'), findsOneWidget);
      expect(find.text('Daily Movement Overview'), findsOneWidget);
      expect(find.text('0'), findsOneWidget);
      expect(find.text('minutes active'), findsOneWidget);
      expect(find.text('No activities logged for this date'), findsOneWidget);
      expect(find.text('Log Activity'), findsOneWidget);
    });

    testWidgets('Renders activity cards with duration and category breakdown', (tester) async {
      final repository = LocalDevelopmentActivityRepository(seedInitialData: false);
      final today = DateTime.now().toIso8601String().substring(0, 10);

      await repository.createActivity(
        DailyActivity(
          id: 'act-1',
          userId: 'u1',
          dateKey: today,
          category: ActivityCategory.walking,
          activityLabel: 'Sunset Stroll',
          durationMinutes: 35,
        ),
      );

      await repository.createActivity(
        DailyActivity(
          id: 'act-2',
          userId: 'u1',
          dateKey: today,
          category: ActivityCategory.cardio,
          sportCode: 'cycling_outdoor',
          activityLabel: 'Trail Biking',
          durationMinutes: 50,
          grossEnergyKcal: 400.0,
        ),
      );

      await tester.pumpWidget(buildTestWidget(repository: repository));
      await tester.pumpAndSettle();

      expect(find.text('85'), findsOneWidget); // 35 + 50
      expect(find.text('Sunset Stroll'), findsOneWidget);
      expect(find.text('35 min'), findsOneWidget);
      expect(find.text('Trail Biking'), findsOneWidget);
      expect(find.text('50 min'), findsOneWidget);
      expect(find.text('400 kcal'), findsOneWidget);
      expect(find.text('Activities (2)'), findsOneWidget);
    });

    testWidgets('Date navigation triggers date switch', (tester) async {
      final repository = LocalDevelopmentActivityRepository(seedInitialData: false);

      await tester.pumpWidget(buildTestWidget(repository: repository));
      await tester.pumpAndSettle();

      // Tap next day arrow
      final rightChevron = find.byIcon(Icons.chevron_right_rounded);
      expect(rightChevron, findsOneWidget);
      await tester.tap(rightChevron);
      await tester.pumpAndSettle();

      // The title no longer says "Today"
      expect(find.textContaining('Today'), findsNothing);
    });

    testWidgets('Renders Health Sync connect prompt and synced steps/calories when connected', (tester) async {
      final repository = LocalDevelopmentActivityRepository(seedInitialData: false);
      final today = DateTime.now().toIso8601String().substring(0, 10);
      final snapshot = DailyHealthSnapshot(
        dateKey: today,
        steps: 7840,
        distanceMeters: 5900,
        caloriesKcal: 312.0,
        estimatedWalkingMinutes: 78,
        source: 'health_connect',
        originPackage: 'com.google.android.apps.healthdata',
        isCalorieEstimated: false,
        lastSyncedIso: DateTime.now().toIso8601String(),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            activityRepositoryProvider.overrideWithValue(repository),
            healthDataSourceProvider.overrideWithValue(
              _StubHealthDataSource(snapshot),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.buildTheme(CaloriThemePalette.amberWarm),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const ActivityScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Initially disconnected -> connect button shown
      expect(find.byKey(const ValueKey('health_sync_connect_button')), findsOneWidget);

      // Tap Connect -> syncs snapshot and displays steps & calories
      await tester.tap(find.byKey(const ValueKey('health_sync_connect_button')));
      await tester.pumpAndSettle();

      expect(find.text('7,840'), findsOneWidget);
      expect(find.text('312 kcal'), findsOneWidget);
      expect(find.textContaining('5.9 km'), findsOneWidget);
    });
  });
}
