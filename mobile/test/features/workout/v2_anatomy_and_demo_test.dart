import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:calori_mobile/core/localization/app_localizations.dart';
import 'package:calori_mobile/features/workout/domain/exercise_media_catalog.dart';
import 'package:calori_mobile/features/workout/domain/workout_models.dart';
import 'package:calori_mobile/features/workout/domain/workout_repository.dart';
import 'package:calori_mobile/features/workout/presentation/anatomical_muscle_map.dart';

void main() {
  group('Expanded Exercise Catalog & Path 1 Media Mapping', () {
    test('expanded catalog contains 30+ diversified exercises with real photo demos', () {
      const exercises = LocalDevelopmentWorkoutRepository.devExerciseCatalog;
      expect(exercises.length, greaterThanOrEqualTo(35));

      final coveredGroups = <MuscleGroup>{};
      for (final ex in exercises) {
        coveredGroups.addAll(ex.muscleGroups);
        final demo = ExerciseMediaCatalog.resolveForExercise(ex);
        expect(
          demo,
          isNotNull,
          reason: 'Expected real 2-frame photo demo for ${ex.id} (${ex.nameEn})',
        );
        expect(demo!.startPhotoUrl, endsWith('/0.jpg'));
        expect(demo.peakPhotoUrl, endsWith('/1.jpg'));
      }

      expect(
        coveredGroups,
        containsAll(<MuscleGroup>[
          MuscleGroup.chest,
          MuscleGroup.back,
          MuscleGroup.shoulders,
          MuscleGroup.biceps,
          MuscleGroup.triceps,
          MuscleGroup.legs,
          MuscleGroup.glutes,
          MuscleGroup.core,
          MuscleGroup.fullBody,
        ]),
      );
    });
  });

  group('V2 3D AnatomicalMuscleMap Widget', () {
    testWidgets('renders Front/Back 3D anatomy and V2 anatomical subgroup chips', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          locale: Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(
              child: AnatomicalMuscleMap(
                primaryMuscles: [MuscleGroup.triceps],
                secondaryMuscles: [MuscleGroup.chest],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('anatomical_muscle_map_widget')),
        findsOneWidget,
      );
      expect(find.text('ÖN GÖRÜNÜM'), findsOneWidget);
      expect(find.text('ARKA GÖRÜNÜM'), findsOneWidget);
      expect(find.text('Triceps Uzun & Yan Baş'), findsOneWidget);
      expect(find.text('Üst & Alt Göğüs'), findsOneWidget);
    });
  });
}
