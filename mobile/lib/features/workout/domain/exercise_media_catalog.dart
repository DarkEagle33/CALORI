import 'package:flutter/foundation.dart';

import 'workout_models.dart';

/// Public-domain (Unlicense) 2-frame start/peak real gym photography reference
/// from `yuhonas/free-exercise-db` for an exercise.
@immutable
class ExercisePhotoDemo {
  const ExercisePhotoDemo({
    required this.folderSlug,
  });

  static const String _baseUrl =
      'https://raw.githubusercontent.com/yuhonas/free-exercise-db/main/exercises';

  final String folderSlug;

  String get startPhotoUrl => '$_baseUrl/$folderSlug/0.jpg';
  String get peakPhotoUrl => '$_baseUrl/$folderSlug/1.jpg';
}

/// Maps CALORI exercises (by canonical ID or Turkish/English name keywords) to
/// verified 2-frame start/peak real athlete photography.
abstract final class ExerciseMediaCatalog {
  static const Map<String, String> _slugByExactId = <String, String>{
    'ex_barbell_bench_press': 'Barbell_Bench_Press_-_Medium_Grip',
    'ex_incline_db_press': 'Incline_Dumbbell_Press',
    'ex_incline_dumbbell_press': 'Incline_Dumbbell_Press',
    'ex_db_bench_press': 'Dumbbell_Bench_Press',
    'ex_cable_chest_fly': 'Cable_Crossover',
    'ex_chest_dips': 'Dips_-_Chest_Version',
    'ex_pec_deck_fly': 'Butterfly',
    'ex_push_up': 'Pushups',
    'ex_lat_pulldown': 'Wide-Grip_Lat_Pulldown',
    'ex_pull_up': 'Pullups',
    'ex_barbell_row': 'Bent_Over_Barbell_Row',
    'ex_seated_cable_row': 'Seated_Cable_Rows',
    'ex_one_arm_db_row': 'One-Arm_Dumbbell_Row',
    'ex_face_pull': 'Face_Pull',
    'ex_deadlift': 'Barbell_Deadlift',
    'ex_overhead_press': 'Standing_Military_Press',
    'ex_overhead_barbell_press': 'Standing_Military_Press',
    'ex_db_lateral_raise': 'Side_Lateral_Raise',
    'ex_cable_front_raise': 'Front_Cable_Raise',
    'ex_db_shoulder_press': 'Dumbbell_Shoulder_Press',
    'ex_rear_delt_fly': 'Seated_Bent-Over_Rear_Delt_Raise',
    'ex_arnold_press': 'Arnold_Dumbbell_Press',
    'ex_db_bicep_curl': 'Dumbbell_Alternate_Bicep_Curl',
    'ex_dumbbell_bicep_curl': 'Dumbbell_Alternate_Bicep_Curl',
    'ex_ez_bar_curl': 'EZ-Bar_Curl',
    'ex_hammer_curl': 'Alternate_Hammer_Curl',
    'ex_preacher_curl': 'Preacher_Curl',
    'ex_skull_crusher': 'EZ-Bar_Skullcrusher',
    'ex_cable_tricep_pushdown': 'Triceps_Pushdown_-_Rope_Attachment',
    'ex_overhead_tricep_ext': 'Standing_Dumbbell_Triceps_Extension',
    'ex_close_grip_bench': 'Close-Grip_Barbell_Bench_Press',
    'ex_barbell_back_squat': 'Barbell_Full_Squat',
    'ex_romanian_deadlift': 'Romanian_Deadlift',
    'ex_leg_press': 'Leg_Press',
    'ex_bulgarian_split_squat': 'Single_Leg_Squat',
    'ex_leg_extension': 'Leg_Extensions',
    'ex_lying_leg_curl': 'Lying_Leg_Curls',
    'ex_standing_calf_raise': 'Standing_Calf_Raises',
    'ex_walking_lunge': 'Dumbbell_Lunges',
    'ex_hip_thrust': 'Barbell_Hip_Thrust',
    'ex_machine_hip_thrust': 'Barbell_Hip_Thrust',
    'ex_plank': 'Plank',
    'ex_bodyweight_plank_knee_raise': 'Plank',
    'ex_hanging_leg_raise': 'Hanging_Leg_Raise',
    'ex_cable_crunch': 'Cable_Crunch',
    'ex_kettlebell_swing': 'One-Arm_Kettlebell_Swings',
    'ex_kettlebell_clean_press': 'One-Arm_Kettlebell_Clean_and_Jerk',
  };

  /// Resolves the best matching 2-frame real photo demo for [exercise].
  static ExercisePhotoDemo? resolveForExercise(Exercise exercise) {
    final exact = _slugByExactId[exercise.id.toLowerCase()];
    if (exact != null) {
      return ExercisePhotoDemo(folderSlug: exact);
    }

    final text = '${exercise.nameEn} ${exercise.nameTr}'.toLowerCase();

    if (text.contains('skull') || text.contains('alna triceps')) {
      return const ExercisePhotoDemo(folderSlug: 'EZ-Bar_Skullcrusher');
    }
    if (text.contains('incline') && text.contains('press')) {
      return const ExercisePhotoDemo(folderSlug: 'Incline_Dumbbell_Press');
    }
    if (text.contains('close-grip') || text.contains('dar tutuş')) {
      return const ExercisePhotoDemo(
        folderSlug: 'Close-Grip_Barbell_Bench_Press',
      );
    }
    if (text.contains('bench press')) {
      return ExercisePhotoDemo(
        folderSlug: text.contains('dumbbell') || text.contains('dambıl')
            ? 'Dumbbell_Bench_Press'
            : 'Barbell_Bench_Press_-_Medium_Grip',
      );
    }
    if (text.contains('pec deck') || text.contains('kelebek')) {
      return const ExercisePhotoDemo(folderSlug: 'Butterfly');
    }
    if (text.contains('cable') && text.contains('fly')) {
      return const ExercisePhotoDemo(folderSlug: 'Cable_Crossover');
    }
    if (text.contains('dip')) {
      return const ExercisePhotoDemo(folderSlug: 'Dips_-_Chest_Version');
    }
    if (text.contains('push-up') || text.contains('şınav')) {
      return const ExercisePhotoDemo(folderSlug: 'Pushups');
    }
    if (text.contains('lat pulldown')) {
      return const ExercisePhotoDemo(folderSlug: 'Wide-Grip_Lat_Pulldown');
    }
    if (text.contains('pull-up') || text.contains('barfiks')) {
      return const ExercisePhotoDemo(folderSlug: 'Pullups');
    }
    if (text.contains('face pull')) {
      return const ExercisePhotoDemo(folderSlug: 'Face_Pull');
    }
    if (text.contains('seated') && text.contains('row')) {
      return const ExercisePhotoDemo(folderSlug: 'Seated_Cable_Rows');
    }
    if (text.contains('one-arm') || text.contains('tek kol')) {
      return const ExercisePhotoDemo(folderSlug: 'One-Arm_Dumbbell_Row');
    }
    if (text.contains('row')) {
      return const ExercisePhotoDemo(folderSlug: 'Bent_Over_Barbell_Row');
    }
    if (text.contains('romanian') || text.contains('rdl')) {
      return const ExercisePhotoDemo(folderSlug: 'Romanian_Deadlift');
    }
    if (text.contains('deadlift')) {
      return const ExercisePhotoDemo(folderSlug: 'Barbell_Deadlift');
    }
    if (text.contains('front raise') || text.contains('ön omuz')) {
      return const ExercisePhotoDemo(folderSlug: 'Front_Cable_Raise');
    }
    if (text.contains('lateral raise') || text.contains('yan omuz')) {
      return const ExercisePhotoDemo(folderSlug: 'Side_Lateral_Raise');
    }
    if (text.contains('rear delt') || text.contains('arka omuz')) {
      return const ExercisePhotoDemo(
        folderSlug: 'Seated_Bent-Over_Rear_Delt_Raise',
      );
    }
    if (text.contains('arnold')) {
      return const ExercisePhotoDemo(folderSlug: 'Arnold_Dumbbell_Press');
    }
    if (text.contains('shoulder press') || text.contains('overhead press') || text.contains('omuz pres')) {
      return ExercisePhotoDemo(
        folderSlug: text.contains('dumbbell') || text.contains('dambıl')
            ? 'Dumbbell_Shoulder_Press'
            : 'Standing_Military_Press',
      );
    }
    if (text.contains('hammer')) {
      return const ExercisePhotoDemo(folderSlug: 'Alternate_Hammer_Curl');
    }
    if (text.contains('preacher')) {
      return const ExercisePhotoDemo(folderSlug: 'Preacher_Curl');
    }
    if (text.contains('ez-bar') || text.contains('z-bar')) {
      return const ExercisePhotoDemo(folderSlug: 'EZ-Bar_Curl');
    }
    if (text.contains('bicep') || text.contains('curl')) {
      return const ExercisePhotoDemo(
        folderSlug: 'Dumbbell_Alternate_Bicep_Curl',
      );
    }
    if (text.contains('pushdown')) {
      return const ExercisePhotoDemo(
        folderSlug: 'Triceps_Pushdown_-_Rope_Attachment',
      );
    }
    if (text.contains('tricep')) {
      return const ExercisePhotoDemo(
        folderSlug: 'Standing_Dumbbell_Triceps_Extension',
      );
    }
    if (text.contains('bulgarian') || text.contains('split squat')) {
      return const ExercisePhotoDemo(folderSlug: 'Single_Leg_Squat');
    }
    if (text.contains('squat')) {
      return const ExercisePhotoDemo(folderSlug: 'Barbell_Full_Squat');
    }
    if (text.contains('leg press')) {
      return const ExercisePhotoDemo(folderSlug: 'Leg_Press');
    }
    if (text.contains('leg extension')) {
      return const ExercisePhotoDemo(folderSlug: 'Leg_Extensions');
    }
    if (text.contains('leg curl')) {
      return const ExercisePhotoDemo(folderSlug: 'Lying_Leg_Curls');
    }
    if (text.contains('calf') || text.contains('baldır')) {
      return const ExercisePhotoDemo(folderSlug: 'Standing_Calf_Raises');
    }
    if (text.contains('lunge')) {
      return const ExercisePhotoDemo(folderSlug: 'Dumbbell_Lunges');
    }
    if (text.contains('hip thrust') || text.contains('glute')) {
      return const ExercisePhotoDemo(folderSlug: 'Barbell_Hip_Thrust');
    }
    if (text.contains('leg raise') || text.contains('bacak kaldırma')) {
      return const ExercisePhotoDemo(folderSlug: 'Hanging_Leg_Raise');
    }
    if (text.contains('crunch') || text.contains('mekik')) {
      return const ExercisePhotoDemo(folderSlug: 'Cable_Crunch');
    }
    if (text.contains('plank')) {
      return const ExercisePhotoDemo(folderSlug: 'Plank');
    }
    if (text.contains('kettlebell')) {
      return const ExercisePhotoDemo(folderSlug: 'One-Arm_Kettlebell_Swings');
    }

    return null;
  }
}
