import 'package:flutter/foundation.dart';

import 'workout_models.dart';

/// Turkish-aware, case-insensitive alphabetical comparator (A–Z).
int compareTurkishExerciseNames(String a, String b) {
  const alphabetOrder = '0123456789abcçdefgğhıijklmnoöpqrsştuüvwxyz';
  String normalize(String input) {
    final buffer = StringBuffer();
    for (final rune in input.trim().runes) {
      final ch = String.fromCharCode(rune);
      switch (ch) {
        case 'I':
          buffer.write('ı');
        case 'İ':
          buffer.write('i');
        case 'Ç':
          buffer.write('ç');
        case 'Ğ':
          buffer.write('ğ');
        case 'Ö':
          buffer.write('ö');
        case 'Ş':
          buffer.write('ş');
        case 'Ü':
          buffer.write('ü');
        default:
          buffer.write(ch.toLowerCase());
      }
    }
    return buffer.toString();
  }

  final na = normalize(a);
  final nb = normalize(b);
  final minLen = na.length < nb.length ? na.length : nb.length;
  for (var i = 0; i < minLen; i++) {
    if (na[i] == nb[i]) continue;
    final idxA = alphabetOrder.indexOf(na[i]);
    final idxB = alphabetOrder.indexOf(nb[i]);
    if (idxA != -1 && idxB != -1) {
      return idxA.compareTo(idxB);
    }
    return na.codeUnitAt(i).compareTo(nb.codeUnitAt(i));
  }
  return na.length.compareTo(nb.length);
}

/// Detailed anatomical & form execution guide for an exercise.
@immutable
class ExerciseFormGuide {
  const ExerciseFormGuide({
    required this.exerciseId,
    required this.primaryMuscles,
    required this.secondaryMuscles,
    required this.stepsTr,
    required this.stepsEn,
    required this.mistakesTr,
    required this.mistakesEn,
    required this.tempoHintTr,
    required this.tempoHintEn,
  });

  final String exerciseId;
  final List<MuscleGroup> primaryMuscles;
  final List<MuscleGroup> secondaryMuscles;
  final List<String> stepsTr;
  final List<String> stepsEn;
  final List<String> mistakesTr;
  final List<String> mistakesEn;
  final String tempoHintTr;
  final String tempoHintEn;

  List<String> localizedSteps(String lang) => lang == 'tr' ? stepsTr : stepsEn;
  List<String> localizedMistakes(String lang) =>
      lang == 'tr' ? mistakesTr : mistakesEn;
  String localizedTempo(String lang) => lang == 'tr' ? tempoHintTr : tempoHintEn;
}

/// Comprehensive 45+ Turkish & English gym exercise catalog and form guide registry.
abstract final class ExerciseGuideCatalog {
  static const List<Exercise> richExerciseCatalog = [
    // ==================== GÖĞÜS (CHEST) ====================
    Exercise(
      id: 'ex_barbell_bench_press',
      nameEn: 'Barbell Bench Press',
      nameTr: 'Barbell Bench Press (Düz Sehpa)',
      muscleGroups: [MuscleGroup.chest, MuscleGroup.shoulders, MuscleGroup.triceps],
      equipment: ExerciseEquipment.barbell,
      category: ExerciseCategory.compound,
      instructionsEn:
          'Retract shoulder blades, lower bar to mid/lower chest with 45° elbows, and press cleanly to lockout.',
      instructionsTr:
          'Kürek kemiklerini sehpaya sabitle, barı dirsekler 45° açıda olacak şekilde göğüs alt hizasına indir ve kontrollü it.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_incline_db_press',
      nameEn: 'Incline Dumbbell Bench Press',
      nameTr: 'Eğimli Dambıl Bench Press (Üst Göğüs)',
      muscleGroups: [MuscleGroup.chest, MuscleGroup.shoulders, MuscleGroup.triceps],
      equipment: ExerciseEquipment.dumbbell,
      category: ExerciseCategory.compound,
      instructionsEn:
          'Set bench to 30°. Lower dumbbells slowly toward upper chest and press upward in a slight arc.',
      instructionsTr:
          'Sehpayı 30° ayarla. Dambılları üst göğüs yanına kontrollü indirip hafif yay çizerek yukarı it.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_incline_barbell_press',
      nameEn: 'Incline Barbell Bench Press',
      nameTr: 'Eğimli Barbell Bench Press',
      muscleGroups: [MuscleGroup.chest, MuscleGroup.shoulders, MuscleGroup.triceps],
      equipment: ExerciseEquipment.barbell,
      category: ExerciseCategory.compound,
      instructionsEn:
          'Set bench to 30°. Lower bar to upper chest just below collarbone and press upward.',
      instructionsTr:
          'Sehpayı 30° ayarla. Barı köprücük kemiğinin hemen altına kontrollü indirip yukarı it.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_flat_db_press',
      nameEn: 'Flat Dumbbell Bench Press',
      nameTr: 'Düz Sehpa Dambıl Press',
      muscleGroups: [MuscleGroup.chest, MuscleGroup.shoulders, MuscleGroup.triceps],
      equipment: ExerciseEquipment.dumbbell,
      category: ExerciseCategory.compound,
      instructionsEn:
          'Lie flat with feet planted, lower dumbbells to chest level for full stretch, then press together.',
      instructionsTr:
          'Ayakları yere sağlam bas, dambılları göğüs hizasına indirip esnemeyi hisset ve yukarı it.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_cable_chest_fly',
      nameEn: 'Cable Chest Fly',
      nameTr: 'Kablo Göğüs Sıkıştırma (Cable Fly)',
      muscleGroups: [MuscleGroup.chest, MuscleGroup.shoulders],
      equipment: ExerciseEquipment.cable,
      category: ExerciseCategory.isolation,
      instructionsEn:
          'Step forward with slight elbow bend, bring handles together in front of chest and squeeze.',
      instructionsTr:
          'Bir adım öne çık, dirsekleri hafif bükülü tutarak tutamakları göğüs önünde birleştir ve sık.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_pec_deck_fly',
      nameEn: 'Pec Deck Machine Fly',
      nameTr: 'Pec Deck (Kelebek Göğüs Makinesi)',
      muscleGroups: [MuscleGroup.chest, MuscleGroup.shoulders],
      equipment: ExerciseEquipment.machine,
      category: ExerciseCategory.isolation,
      instructionsEn:
          'Keep chest proud and shoulders back, sweep arms inward until hands meet and pause 1 second.',
      instructionsTr:
          'Göğsü dik, omuzları geride tut; kolları önde birleştirip 1 saniye göğsü sık.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_chest_dips',
      nameEn: 'Chest Dips',
      nameTr: 'Göğüs Dips (Paralel Bar)',
      muscleGroups: [MuscleGroup.chest, MuscleGroup.triceps, MuscleGroup.shoulders],
      equipment: ExerciseEquipment.bodyweight,
      category: ExerciseCategory.compound,
      instructionsEn:
          'Lean torso slightly forward, lower until upper arms reach parallel, then drive back up.',
      instructionsTr:
          'Gövdeyi hafif öne eğ, üst kollar yere paralel olana kadar in ve güçlü şekilde yukarı it.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_push_up',
      nameEn: 'Push-Up',
      nameTr: 'Şınav (Push-Up)',
      muscleGroups: [MuscleGroup.chest, MuscleGroup.triceps, MuscleGroup.core],
      equipment: ExerciseEquipment.bodyweight,
      category: ExerciseCategory.bodyweight,
      instructionsEn:
          'Keep body in a straight plank line, lower chest close to floor, and press back up.',
      instructionsTr:
          'Vücudu tek çizgi halinde sıkı tut, göğsü yere yaklaştırıp kontrollü şekilde yukarı it.',
      isDevelopmentMockData: false,
    ),

    // ==================== SIRT (BACK) ====================
    Exercise(
      id: 'ex_lat_pulldown',
      nameEn: 'Lat Pulldown',
      nameTr: 'Lat Pulldown (Geniş Tutuş Sırt Çekiş)',
      muscleGroups: [MuscleGroup.back, MuscleGroup.biceps],
      equipment: ExerciseEquipment.cable,
      category: ExerciseCategory.compound,
      instructionsEn:
          'Grip bar slightly wider than shoulders, pull elbows down toward ribs to upper chest.',
      instructionsTr:
          'Barı omuz genişliğinden biraz açık tut, dirsekleri kaburgalara doğru çekerek barı üst göğse indir.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_barbell_row',
      nameEn: 'Barbell Bent-Over Row',
      nameTr: 'Barbell Row (Eğilerek Halter Çekiş)',
      muscleGroups: [MuscleGroup.back, MuscleGroup.biceps, MuscleGroup.core],
      equipment: ExerciseEquipment.barbell,
      category: ExerciseCategory.compound,
      instructionsEn:
          'Hinge at hips to ~45° with flat back, pull barbell to lower ribs and squeeze shoulder blades.',
      instructionsTr:
          'Sırt düz olacak şekilde 45° öne eğil, barı alt kaburga/göbek hizasına çekip kürek kemiklerini sık.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_seated_cable_row',
      nameEn: 'Seated Cable Row',
      nameTr: 'Oturarak Kablo Çekiş (Seated Cable Row)',
      muscleGroups: [MuscleGroup.back, MuscleGroup.biceps],
      equipment: ExerciseEquipment.cable,
      category: ExerciseCategory.compound,
      instructionsEn:
          'Keep torso upright, pull handle toward lower ribs while squeezing lats and mid-back.',
      instructionsTr:
          'Gövdeyi dik tut, sırt kaslarını sıkarak tutamağı alt kaburgalara doğru çek ve kontrollü bırak.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_pull_up',
      nameEn: 'Pull-Up',
      nameTr: 'Barfiks (Pull-Up)',
      muscleGroups: [MuscleGroup.back, MuscleGroup.biceps, MuscleGroup.core],
      equipment: ExerciseEquipment.bodyweight,
      category: ExerciseCategory.compound,
      instructionsEn:
          'Hang from bar with overhand grip, pull chest toward bar by driving elbows down.',
      instructionsTr:
          'Üstten tutuşla bara asıl, dirsekleri aşağı çekerek çeneni barın üzerine çıkar ve yavaşça in.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_one_arm_db_row',
      nameEn: 'Single-Arm Dumbbell Row',
      nameTr: 'Tek Kol Dambıl Row',
      muscleGroups: [MuscleGroup.back, MuscleGroup.biceps],
      equipment: ExerciseEquipment.dumbbell,
      category: ExerciseCategory.compound,
      instructionsEn:
          'Support one hand on bench, pull dumbbell toward hip while keeping back neutral.',
      instructionsTr:
          'Bir elinle sehpaya destek al, sırtı düz tutarak dambılı kalça hizasına doğru çek.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_deadlift',
      nameEn: 'Conventional Barbell Deadlift',
      nameTr: 'Deadlift (Halter Yerden Kaldırma)',
      muscleGroups: [MuscleGroup.back, MuscleGroup.glutes, MuscleGroup.legs, MuscleGroup.core],
      equipment: ExerciseEquipment.barbell,
      category: ExerciseCategory.compound,
      instructionsEn:
          'Bar over mid-foot, brace core hard, push floor away with legs and lock hips at top.',
      instructionsTr:
          'Barı ayak ortasına hizala, karnı sıkıca kilitle, bacaklarla yeri iterek barı vücuda yakın kaldır.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_tbar_row',
      nameEn: 'T-Bar Row',
      nameTr: 'T-Bar Row (Sırt Kalınlık Çekiş)',
      muscleGroups: [MuscleGroup.back, MuscleGroup.biceps],
      equipment: ExerciseEquipment.machine,
      category: ExerciseCategory.compound,
      instructionsEn:
          'Keep chest supported or torso hinged, row handle toward lower chest and pause.',
      instructionsTr:
          'Gövdeyi sabit tut, tutamağı alt göğse çekip sırt ortasını 1 saniye sık.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_straight_arm_pulldown',
      nameEn: 'Straight-Arm Cable Pulldown',
      nameTr: 'Düz Kol Kablo Pulldown (Kanat İzolasyon)',
      muscleGroups: [MuscleGroup.back, MuscleGroup.core],
      equipment: ExerciseEquipment.cable,
      category: ExerciseCategory.isolation,
      instructionsEn:
          'With nearly straight arms, sweep bar down to thighs using lats without swinging torso.',
      instructionsTr:
          'Kolları hafif bükülü sabitle, gövdeyi sallamadan sadece kanat kaslarıyla barı uyluklara indir.',
      isDevelopmentMockData: false,
    ),

    // ==================== OMUZ (SHOULDERS) ====================
    Exercise(
      id: 'ex_overhead_barbell_press',
      nameEn: 'Overhead Barbell Press (OHP)',
      nameTr: 'Ayakta Halter Omuz Pres (OHP)',
      muscleGroups: [MuscleGroup.shoulders, MuscleGroup.triceps, MuscleGroup.core],
      equipment: ExerciseEquipment.barbell,
      category: ExerciseCategory.compound,
      instructionsEn:
          'Brace core and glutes, press barbell vertically overhead to full lockout without leaning back.',
      instructionsTr:
          'Karın ve kalçayı sık, beli geriye bükmeden halteri baş üstüne dikey eksende it.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_seated_db_shoulder_press',
      nameEn: 'Seated Dumbbell Shoulder Press',
      nameTr: 'Oturarak Dambıl Omuz Pres',
      muscleGroups: [MuscleGroup.shoulders, MuscleGroup.triceps],
      equipment: ExerciseEquipment.dumbbell,
      category: ExerciseCategory.compound,
      instructionsEn:
          'Sit with back supported, press dumbbells overhead smoothly without banging them together.',
      instructionsTr:
          'Sırtını sehpaya yasla, dambılları kulak hizasından baş üstüne kontrollü şekilde it.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_db_lateral_raise',
      nameEn: 'Dumbbell Lateral Raise',
      nameTr: 'Yana Omuz Açış (Lateral Raise)',
      muscleGroups: [MuscleGroup.shoulders],
      equipment: ExerciseEquipment.dumbbell,
      category: ExerciseCategory.isolation,
      instructionsEn:
          'Raise dumbbells out to sides to shoulder height leading with elbows, then lower slowly.',
      instructionsTr:
          'Dirsekleri hafif bükülü tutup dambılları omuz hizasına kadar yana kaldır ve yavaşça indir.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_cable_lateral_raise',
      nameEn: 'Cable Lateral Raise',
      nameTr: 'Kablo Yana Omuz Açış',
      muscleGroups: [MuscleGroup.shoulders],
      equipment: ExerciseEquipment.cable,
      category: ExerciseCategory.isolation,
      instructionsEn:
          'Stand sideways to low pulley and sweep arm up to shoulder height with constant tension.',
      instructionsTr:
          'Alt makaraya yan dön, kolu sabit gerilimle omuz hizasına kadar yana kaldır.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_face_pull',
      nameEn: 'Cable Face Pull',
      nameTr: 'Face Pull (Arka Omuz & Postür)',
      muscleGroups: [MuscleGroup.shoulders, MuscleGroup.back],
      equipment: ExerciseEquipment.cable,
      category: ExerciseCategory.isolation,
      instructionsEn:
          'Pull rope toward forehead while externally rotating hands and squeezing rear delts.',
      instructionsTr:
          'İpi alın/yüz hizasına doğru çek, son noktada elleri dışa açıp arka omuzu sık.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_rear_delt_fly',
      nameEn: 'Reverse Pec Deck / Rear Delt Fly',
      nameTr: 'Ters Kelebek (Arka Omuz Açış)',
      muscleGroups: [MuscleGroup.shoulders, MuscleGroup.back],
      equipment: ExerciseEquipment.machine,
      category: ExerciseCategory.isolation,
      instructionsEn:
          'Keep chest on pad and sweep arms back in a wide arc focusing on rear deltoids.',
      instructionsTr:
          'Göğsü pede yasla, kolları geniş yay çizerek geriye aç ve arka omuzu hisset.',
      isDevelopmentMockData: false,
    ),

    // ==================== BICEPS ====================
    Exercise(
      id: 'ex_dumbbell_bicep_curl',
      nameEn: 'Alternating Dumbbell Bicep Curl',
      nameTr: 'Dambıl Biceps Curl',
      muscleGroups: [MuscleGroup.biceps],
      equipment: ExerciseEquipment.dumbbell,
      category: ExerciseCategory.isolation,
      instructionsEn:
          'Keep elbows pinned by your sides, supinate wrists as you curl upward, and lower slowly.',
      instructionsTr:
          'Dirsekleri gövde yanında sabitle, bilekleri dışa çevirerek kaldır ve kontrollü indir.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_ez_bar_curl',
      nameEn: 'EZ-Bar Bicep Curl',
      nameTr: 'Z-Bar (EZ Bar) Biceps Curl',
      muscleGroups: [MuscleGroup.biceps],
      equipment: ExerciseEquipment.barbell,
      category: ExerciseCategory.isolation,
      instructionsEn:
          'Hold EZ-bar on angled grip, curl to shoulder height without swinging torso.',
      instructionsTr:
          'Z-barı bilekleri rahatlatan açılı kısımdan tut, gövdeyi sallamadan omuza doğru kaldır.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_hammer_curl',
      nameEn: 'Dumbbell Hammer Curl',
      nameTr: 'Hammer Curl (Çekiç Tutuş Biceps)',
      muscleGroups: [MuscleGroup.biceps],
      equipment: ExerciseEquipment.dumbbell,
      category: ExerciseCategory.isolation,
      instructionsEn:
          'Keep palms facing each other (neutral grip), curl smoothly to target brachialis and forearms.',
      instructionsTr:
          'Avuç içleri birbirine bakacak şekilde dambılları kontrollü kaldır, ön kol ve dış bicepsi çalıştır.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_incline_db_curl',
      nameEn: 'Incline Dumbbell Curl',
      nameTr: 'Eğimli Sehpa Dambıl Curl',
      muscleGroups: [MuscleGroup.biceps],
      equipment: ExerciseEquipment.dumbbell,
      category: ExerciseCategory.isolation,
      instructionsEn:
          'Sit on 45° incline bench, let arms hang behind torso for deep stretch, then curl up.',
      instructionsTr:
          '45° eğimli sehpaya yaslan, kolları geride serbest bırakıp tam esnemeden yukarı kıvır.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_preacher_curl',
      nameEn: 'Preacher Curl',
      nameTr: 'Scott / Preacher Curl',
      muscleGroups: [MuscleGroup.biceps],
      equipment: ExerciseEquipment.machine,
      category: ExerciseCategory.isolation,
      instructionsEn:
          'Rest upper arms firmly on pad, lower smoothly without snapping elbows, then curl up.',
      instructionsTr:
          'Üst kolları pede tam oturt, dirsekleri kilitlemeden indirip bicepsi sıkarak kaldır.',
      isDevelopmentMockData: false,
    ),

    // ==================== TRICEPS ====================
    Exercise(
      id: 'ex_cable_tricep_pushdown',
      nameEn: 'Cable Rope Tricep Pushdown',
      nameTr: 'Kablo İp Triceps İtiş (Rope Pushdown)',
      muscleGroups: [MuscleGroup.triceps],
      equipment: ExerciseEquipment.cable,
      category: ExerciseCategory.isolation,
      instructionsEn:
          'Keep upper arms locked at sides, extend forearms down and flare rope apart at bottom.',
      instructionsTr:
          'Üst kolları gövdeye sabitle, ipi aşağı iterken en alt noktada iki yana açıp tricepsi sık.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_skull_crusher',
      nameEn: 'EZ-Bar Skull Crusher',
      nameTr: 'Alna Triceps (Skull Crusher)',
      muscleGroups: [MuscleGroup.triceps],
      equipment: ExerciseEquipment.barbell,
      category: ExerciseCategory.isolation,
      instructionsEn:
          'Lower EZ-bar behind forehead keeping elbows narrow, then extend smoothly back up.',
      instructionsTr:
          'Dirsekleri dar tutarak Z-barı alnın hemen arkasına kontrollü indir ve yukarı kilitle.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_overhead_cable_tricep',
      nameEn: 'Overhead Cable Tricep Extension',
      nameTr: 'Baş Üstü Kablo Triceps Uzatma',
      muscleGroups: [MuscleGroup.triceps],
      equipment: ExerciseEquipment.cable,
      category: ExerciseCategory.isolation,
      instructionsEn:
          'Face away from pulley, extend rope overhead focusing on full long-head tricep stretch.',
      instructionsTr:
          'Makaraya sırtını dön, dirsekleri baş yanında sabit tutarak ipi ileri-yukarı uzat.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_close_grip_bench',
      nameEn: 'Close-Grip Barbell Bench Press',
      nameTr: 'Dar Tutuş Bench Press (Triceps)',
      muscleGroups: [MuscleGroup.triceps, MuscleGroup.chest, MuscleGroup.shoulders],
      equipment: ExerciseEquipment.barbell,
      category: ExerciseCategory.compound,
      instructionsEn:
          'Grip shoulder-width, keep elbows tucked close to torso as you lower and press.',
      instructionsTr:
          'Barı omuz genişliğinde tut, dirsekleri gövdeye yakın indirip tricepsi vurgulayarak it.',
      isDevelopmentMockData: false,
    ),

    // ==================== BACAK (LEGS) ====================
    Exercise(
      id: 'ex_barbell_back_squat',
      nameEn: 'Barbell Back Squat',
      nameTr: 'Halter Arka Squat (Back Squat)',
      muscleGroups: [MuscleGroup.legs, MuscleGroup.glutes, MuscleGroup.core],
      equipment: ExerciseEquipment.barbell,
      category: ExerciseCategory.compound,
      instructionsEn:
          'Rest bar on upper traps, brace core, descend below parallel tracking knees over toes, drive up.',
      instructionsTr:
          'Barı üst trapezlere oturt, karnı sık, dizleri ayak ucu hizasında tutarak paralel altına in ve kalk.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_leg_press',
      nameEn: '45° Leg Press',
      nameTr: 'Leg Press (Bacak İtiş Makinesi)',
      muscleGroups: [MuscleGroup.legs, MuscleGroup.glutes],
      equipment: ExerciseEquipment.machine,
      category: ExerciseCategory.compound,
      instructionsEn:
          'Place feet shoulder-width on sled, lower controlled without lifting lower back, press up.',
      instructionsTr:
          'Ayakları platforma omuz genişliğinde yerleştir, belini koltuktan kaldırmadan indir ve it.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_romanian_deadlift',
      nameEn: 'Romanian Deadlift (RDL)',
      nameTr: 'Romanian Deadlift (Arka Bacak RDL)',
      muscleGroups: [MuscleGroup.legs, MuscleGroup.glutes, MuscleGroup.back],
      equipment: ExerciseEquipment.barbell,
      category: ExerciseCategory.compound,
      instructionsEn:
          'Keep slight knee bend, push hips straight back keeping bar close to shins, then drive hips forward.',
      instructionsTr:
          'Dizleri hafif kırık sabitle, kalçayı geriye iterek barı bacaklara yakın indir ve arka bacakla kalk.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_bulgarian_split_squat',
      nameEn: 'Bulgarian Split Squat',
      nameTr: 'Bulgarian Split Squat (Tek Bacak)',
      muscleGroups: [MuscleGroup.legs, MuscleGroup.glutes],
      equipment: ExerciseEquipment.dumbbell,
      category: ExerciseCategory.compound,
      instructionsEn:
          'Rest rear foot on bench, lower front thigh to parallel with slight forward lean, drive through heel.',
      instructionsTr:
          'Arka ayağı sehpaya koy, ön bacak yere paralel olana kadar in ve ön topuktan güç alarak kalk.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_leg_extension',
      nameEn: 'Seated Leg Extension',
      nameTr: 'Leg Extension (Ön Bacak Makinesi)',
      muscleGroups: [MuscleGroup.legs],
      equipment: ExerciseEquipment.machine,
      category: ExerciseCategory.isolation,
      instructionsEn:
          'Extend knees fully to squeeze quadriceps for 1 second, then lower slowly.',
      instructionsTr:
          'Bacakları tam açıp üst noktada ön bacağı (quadriceps) 1 saniye sık, sonra yavaşça indir.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_lying_leg_curl',
      nameEn: 'Seated / Lying Leg Curl',
      nameTr: 'Leg Curl (Arka Bacak Makinesi)',
      muscleGroups: [MuscleGroup.legs],
      equipment: ExerciseEquipment.machine,
      category: ExerciseCategory.isolation,
      instructionsEn:
          'Keep hips pressed down, curl pad smoothly squeezing hamstrings, return under control.',
      instructionsTr:
          'Kalçayı pedden kaldırmadan arka bacağı sıkarak çek ve kontrollü biçimde başlangıca dön.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_standing_calf_raise',
      nameEn: 'Standing Calf Raise',
      nameTr: 'Ayakta Kalf (Baldır) Kaldırma',
      muscleGroups: [MuscleGroup.legs],
      equipment: ExerciseEquipment.machine,
      category: ExerciseCategory.isolation,
      instructionsEn:
          'Drop heels fully at bottom for a 1-second stretch, then rise high onto toes and squeeze.',
      instructionsTr:
          'Alt noktada topukları tam indirip 1 saniye esnet, ardından parmak ucuna tam yükselip sık.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_goblet_squat',
      nameEn: 'Dumbbell Goblet Squat',
      nameTr: 'Goblet Squat (Dambıl Ön Squat)',
      muscleGroups: [MuscleGroup.legs, MuscleGroup.glutes, MuscleGroup.core],
      equipment: ExerciseEquipment.dumbbell,
      category: ExerciseCategory.compound,
      instructionsEn:
          'Hold dumbbell vertically at chest, keep torso upright and squat deep between knees.',
      instructionsTr:
          'Dambılı göğüs önünde dikey tut, gövdeyi dik koruyarak derin squat yap ve kalk.',
      isDevelopmentMockData: false,
    ),

    // ==================== KALÇA (GLUTES) ====================
    Exercise(
      id: 'ex_machine_hip_thrust',
      nameEn: 'Barbell / Machine Hip Thrust',
      nameTr: 'Hip Thrust (Kalça İtiş)',
      muscleGroups: [MuscleGroup.glutes, MuscleGroup.legs],
      equipment: ExerciseEquipment.machine,
      category: ExerciseCategory.compound,
      instructionsEn:
          'Drive through heels to extend hips fully, tuck chin slightly and pause 1s at top.',
      instructionsTr:
          'Topuklardan güç alarak kalçayı tam aç, üst noktada beli zorlamadan kalçayı 1 saniye sık.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_walking_lunges',
      nameEn: 'Dumbbell Walking Lunges',
      nameTr: 'Dambıl Lunge (Adımlı Hamle)',
      muscleGroups: [MuscleGroup.glutes, MuscleGroup.legs],
      equipment: ExerciseEquipment.dumbbell,
      category: ExerciseCategory.compound,
      instructionsEn:
          'Take controlled forward strides lowering back knee near floor, push through front heel.',
      instructionsTr:
          'Kontrollü adımlarla arka dizi yere yaklaştır, ön topuktan güç alarak sonraki adıma geç.',
      isDevelopmentMockData: false,
    ),

    // ==================== KARIN / CORE ====================
    Exercise(
      id: 'ex_bodyweight_plank_knee_raise',
      nameEn: 'Plank & Controlled Knee Tuck',
      nameTr: 'Plank ve Kontrollü Diz Çekiş',
      muscleGroups: [MuscleGroup.core],
      equipment: ExerciseEquipment.bodyweight,
      category: ExerciseCategory.coreStability,
      instructionsEn:
          'Maintain a rigid hollow-body plank, brace abs tightly without letting hips sag.',
      instructionsTr:
          'Kalçayı düşürmeden düz plank pozisyonunda karnı sıkıca kilitle ve kontrollü nefes al.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_cable_crunch',
      nameEn: 'Kneeling Cable Crunch',
      nameTr: 'Diz Üstü Kablo Mekik (Cable Crunch)',
      muscleGroups: [MuscleGroup.core],
      equipment: ExerciseEquipment.cable,
      category: ExerciseCategory.isolation,
      instructionsEn:
          'Hold rope beside ears, flex spine downward bringing ribs toward pelvis without moving hips.',
      instructionsTr:
          'İpi kulak yanında sabitle, kalçayı oynatmadan omurgayı bükerek kaburgaları leğen kemiğine yaklaştır.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_hanging_leg_raise',
      nameEn: 'Hanging Leg / Knee Raise',
      nameTr: 'Barda Asılı Bacak Kaldırma (Alt Karın)',
      muscleGroups: [MuscleGroup.core],
      equipment: ExerciseEquipment.bodyweight,
      category: ExerciseCategory.coreStability,
      instructionsEn:
          'Avoid swinging, curl pelvis upward as you raise knees or legs to target lower abs.',
      instructionsTr:
          'Sallanmayı durdur, bacakları kaldırırken leğen kemiğini yukarı kıvırarak alt karnı sık.',
      isDevelopmentMockData: false,
    ),

    // ==================== TÜM VÜCUT (FULL BODY) ====================
    Exercise(
      id: 'ex_kettlebell_clean_press',
      nameEn: 'Kettlebell Clean & Press',
      nameTr: 'Kettlebell Clean & Press (Tüm Vücut)',
      muscleGroups: [
        MuscleGroup.fullBody,
        MuscleGroup.shoulders,
        MuscleGroup.legs,
        MuscleGroup.core,
      ],
      equipment: ExerciseEquipment.kettlebell,
      category: ExerciseCategory.compound,
      instructionsEn:
          'Hinge at hips to clean kettlebell to rack position, then press overhead into solid lockout.',
      instructionsTr:
          'Kalça menteşesi ile kettlebelli göğüs hizasına al, ardından baş üstüne dengeli şekilde it.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_kettlebell_swing',
      nameEn: 'Kettlebell Swing',
      nameTr: 'Kettlebell Swing (Patlayıcı Kalça & Kardiyo)',
      muscleGroups: [MuscleGroup.fullBody, MuscleGroup.glutes, MuscleGroup.legs, MuscleGroup.core],
      equipment: ExerciseEquipment.kettlebell,
      category: ExerciseCategory.compound,
      instructionsEn:
          'Hinge at hips and snap glutes explosively to float kettlebell to chest height with straight arms.',
      instructionsTr:
          'Kalçayı geriye kır ve patlayıcı biçimde öne iterek kettlebelli kol gücü değil kalça gücüyle savur.',
      isDevelopmentMockData: false,
    ),
  ];

  static final Map<String, ExerciseFormGuide> _guidesById = {
    'ex_barbell_bench_press': const ExerciseFormGuide(
      exerciseId: 'ex_barbell_bench_press',
      primaryMuscles: [MuscleGroup.chest],
      secondaryMuscles: [MuscleGroup.shoulders, MuscleGroup.triceps],
      stepsTr: [
        'Sehpaya uzan, ayaklarını yere sağlam bas ve kürek kemiklerini birbirine yaklaştırıp sehpaya sabitle.',
        'Barı omuz genişliğinden biraz açık tut, derin nefes alıp karnı sık ve barı raftan çıkar.',
        'Dirsekleri gövdeyle yaklaşık 45° açıda tutarak barı kontrollü şekilde göğüs alt hizasına indir.',
        'Göğse hafif dokunduktan sonra nefes vererek barı dikey eksende yukarı it.',
      ],
      stepsEn: [
        'Lie on the bench, plant feet firmly, and retract your shoulder blades into the pad.',
        'Grip slightly wider than shoulder width, brace your core, and unrack the bar.',
        'Lower the bar under control to your lower chest with elbows at ~45°.',
        'Press back up smoothly while exhaling without losing upper-back tightness.',
      ],
      mistakesTr: [
        'Dirsekleri 90° dışa açmak omuz eklemine gereksiz yük bindirir.',
        'Barı göğüsten sektirmek ve kalçayı sehpadan kaldırmak.',
      ],
      mistakesEn: [
        'Flaring elbows out to 90° places unnecessary stress on the shoulder joint.',
        'Bouncing the bar off the chest or lifting hips off the bench.',
      ],
      tempoHintTr: '3-1-1-0 • İnerken 3 sn kontrol, göğüste kısa duruş, güçlü itiş',
      tempoHintEn: '3-1-1-0 • 3s controlled descent, brief pause, strong press',
    ),
    'ex_incline_db_press': const ExerciseFormGuide(
      exerciseId: 'ex_incline_db_press',
      primaryMuscles: [MuscleGroup.chest],
      secondaryMuscles: [MuscleGroup.shoulders, MuscleGroup.triceps],
      stepsTr: [
        'Sehpayı 30° eğime ayarla (45° ve üzeri omuza fazla yük bindirir).',
        'Kürek kemiklerini geriye sabitleyip dambılları üst göğüs hizasında konumlandır.',
        'Dirsekleri hafif önde tutarak dambılları göğüs yanına kadar yavaşça indir ve esnemeyi hisset.',
        'Nefes vererek dambılları yukarıda birbirine çarptırmadan kontrollü şekilde it.',
      ],
      stepsEn: [
        'Set the bench to 30° incline to prioritize upper chest over front delts.',
        'Retract shoulder blades and position dumbbells above your upper chest.',
        'Lower dumbbells slowly to chest sides for a full stretch with elbows at ~45°.',
        'Press upward in a smooth arc without clanking the dumbbells together.',
      ],
      mistakesTr: [
        'Sehpa açısını çok dik (45–60°) ayarlamak üst göğüs yerine ön omuzu yorar.',
        'Alt noktada tam esnemeden yarım tekrar yapmak.',
      ],
      mistakesEn: [
        'Setting the incline too steep (45–60°) shifts tension to the front delts.',
        'Cutting range of motion short at the bottom.',
      ],
      tempoHintTr: '3-1-1-0 • Kontrollü iniş, üst göğüste esneme ve güçlü itiş',
      tempoHintEn: '3-1-1-0 • Controlled lowering, full upper-chest stretch',
    ),
    'ex_lat_pulldown': const ExerciseFormGuide(
      exerciseId: 'ex_lat_pulldown',
      primaryMuscles: [MuscleGroup.back],
      secondaryMuscles: [MuscleGroup.biceps],
      stepsTr: [
        'Diz pedini bacaklarını sabitleyecek şekilde ayarla ve barı omuz genişliğinden biraz açık tut.',
        'Göğsü hafif yukarı kaldırıp omuzlarını kulaklarından uzaklaştır (omuz çökertme).',
        'Ellerinle değil, dirseklerini kaburgalarına doğru çekerek barı üst göğüs hizasına indir.',
        'Sırt kaslarını 1 saniye sıkıp barı kontrollü şekilde tamamen yukarı sal.',
      ],
      stepsEn: [
        'Lock knees snugly under pad and grip slightly wider than shoulder width.',
        'Depress shoulder blades and lift your chest slightly before pulling.',
        'Drive elbows down toward your ribs until the bar reaches upper chest.',
        'Squeeze lats for 1 second and extend arms fully under control.',
      ],
      mistakesTr: [
        'Gövdeyi aşırı geriye yatırıp ağırlığı momentumla çekmek.',
        'Barı enseye indirmek (omuz sakatlığı riski yaratır).',
      ],
      mistakesEn: [
        'Leaning far back and using momentum to swing the weight down.',
        'Pulling the bar behind the neck, which strains the shoulder capsule.',
      ],
      tempoHintTr: '2-1-2-0 • Çekerken nefes ver, yukarı salarken 2 sn esnet',
      tempoHintEn: '2-1-2-0 • Exhale on pull, 2s controlled stretch up',
    ),
    'ex_barbell_row': const ExerciseFormGuide(
      exerciseId: 'ex_barbell_row',
      primaryMuscles: [MuscleGroup.back],
      secondaryMuscles: [MuscleGroup.biceps, MuscleGroup.core],
      stepsTr: [
        'Ayakları omuz genişliğinde aç, dizleri hafif bük ve sırtın tamamen düz olacak şekilde 45° öne eğil.',
        'Karnı sıkıca kilitle ve barı omuz genişliğinde kavra.',
        'Dirsekleri geriye-yukarı çekerek barı alt kaburga / göbek hizasına getir.',
        'Üst noktada kürek kemiklerini sık, sonra barı kontrollü indir.',
      ],
      stepsEn: [
        'Stand shoulder-width, hinge hips to ~45° with a flat, braced back.',
        'Grip the bar just outside your knees.',
        'Row the bar into your lower ribs by driving elbows back and squeezing lats.',
        'Lower under control without rounding your lower back.',
      ],
      mistakesTr: [
        'Belin yuvarlanması (kambur duruş) bel disklerine baskı yapar.',
        'Her tekrarda gövdeyi dikleştirip ağırlığı belden sallamak.',
      ],
      mistakesEn: [
        'Rounding the lumbar spine under load.',
        'Using excessive torso heave to jerk the bar up.',
      ],
      tempoHintTr: '2-1-1-0 • Çekişte 1 sn sıkıştırma, kontrollü iniş',
      tempoHintEn: '2-1-1-0 • 1s squeeze at top, controlled lowering',
    ),
    'ex_seated_cable_row': const ExerciseFormGuide(
      exerciseId: 'ex_seated_cable_row',
      primaryMuscles: [MuscleGroup.back],
      secondaryMuscles: [MuscleGroup.biceps],
      stepsTr: [
        'Ayakları platforma yerleştir, dizleri hafif bükülü ve sırtı dik konumda tut.',
        'Tutamağı kavrayıp göğsü dikleştir, omuzlarını geriye çek.',
        'Dirsekleri gövdeye yakın tutarak tutamağı alt kaburgalara çek ve kürek kemiklerini birleştir.',
        'Sırtı kambur yapmadan kolları ileri uzatıp kanat kaslarını esnet.',
      ],
      stepsEn: [
        'Plant feet on the platform with slight knee bend and upright torso.',
        'Pull the handle to your lower ribs keeping elbows tucked close.',
        'Squeeze shoulder blades together for 1 second at peak contraction.',
        'Extend arms forward under control without rounding your lower back.',
      ],
      mistakesTr: [
        'İleri uzanırken beli aşırı bükmek ve geriye yatıp salıncak gibi sallanmak.',
        'Omuzları kulaklara doğru yukarı kaldırmak.',
      ],
      mistakesEn: [
        'Rocking back and forth excessively with lower-back momentum.',
        'Shrugging shoulders up toward ears during the pull.',
      ],
      tempoHintTr: '2-1-2-0 • Kontrollü çekiş, 1 sn sırt sıkıştırma',
      tempoHintEn: '2-1-2-0 • Controlled pull, 1s mid-back squeeze',
    ),
    'ex_barbell_back_squat': const ExerciseFormGuide(
      exerciseId: 'ex_barbell_back_squat',
      primaryMuscles: [MuscleGroup.legs, MuscleGroup.glutes],
      secondaryMuscles: [MuscleGroup.core],
      stepsTr: [
        'Barı üst trapezlere (boyun kemiğine değil kas üzerine) yerleştir ve kürek kemiklerini sık.',
        'Ayakları omuz genişliğinde, ayak uçları hafif dışa dönük konumlandır; derin nefes alıp karnı kilitle.',
        'Kalçayı geriye ve aşağı doğru indir; dizlerin ayak uçlarınla aynı doğrultuda ilerlesin.',
        'Kalça diz hizasına (paralel) indikten sonra tüm ayak tabanından güç alarak dik kalk.',
      ],
      stepsEn: [
        'Rest bar across upper traps, set feet shoulder-width with toes slightly out.',
        'Take a deep belly breath, brace your core, and initiate by sitting back and down.',
        'Descend until hip crease reaches parallel with knees tracking over toes.',
        'Drive forcefully through mid-foot back to standing.',
      ],
      mistakesTr: [
        'Kalkarken dizlerin içe doğru çökmesi (valgus).',
        'Topukların yerden kalkması veya alt noktada belin aşırı yuvarlanması.',
      ],
      mistakesEn: [
        'Allowing knees to cave inward on the ascent.',
        'Heels lifting off the floor or excessive lower-back rounding.',
      ],
      tempoHintTr: '3-0-1-0 • 3 sn kontrollü iniş, patlayıcı ama dengeli kalkış',
      tempoHintEn: '3-0-1-0 • 3s controlled descent, strong drive up',
    ),
    'ex_deadlift': const ExerciseFormGuide(
      exerciseId: 'ex_deadlift',
      primaryMuscles: [MuscleGroup.back, MuscleGroup.glutes, MuscleGroup.legs],
      secondaryMuscles: [MuscleGroup.core],
      stepsTr: [
        'Barı tam ayak ortasının (bağcık hizasının) üzerine getir, ayaklar kalça genişliğinde olsun.',
        'Eğilip barı bacakların hemen dışından kavra, kaval kemiklerini bara değdir ve göğsü aç.',
        'Derin nefes alıp karnı kilitle, bardaki boşluğu al ve bacaklarla yeri iterek barı sürtünerek kaldır.',
        'Üst noktada kalçayı sıkıp dik dur (geriye yatma), ardından kalçayı geriye iterek kontrollü indir.',
      ],
      stepsEn: [
        'Stand with barbell over mid-foot, hip-width stance, grip just outside shins.',
        'Bring shins to bar, lift chest, engage lats, and brace your core hard.',
        'Push the floor away with your legs keeping the bar dragged close to your body.',
        'Lock out hips tall without hyperextending lower back, then hinge down cleanly.',
      ],
      mistakesTr: [
        'Barı vücuttan uzak kaldırmak ve sırtı yuvarlayarak belden çekmek.',
        'Üst noktada beli aşırı geriye bükmek.',
      ],
      mistakesEn: [
        'Letting the bar drift forward away from shins or rounding the back.',
        'Hyperextending the lower back at lockout.',
      ],
      tempoHintTr: '1-0-2-1 • Her tekrarı yerde sıfırlayıp yeniden kur',
      tempoHintEn: '1-0-2-1 • Reset cleanly on the floor each rep',
    ),
    'ex_overhead_barbell_press': const ExerciseFormGuide(
      exerciseId: 'ex_overhead_barbell_press',
      primaryMuscles: [MuscleGroup.shoulders],
      secondaryMuscles: [MuscleGroup.triceps, MuscleGroup.core],
      stepsTr: [
        'Barı omuz genişliğinden çok az açık kavra, ön omuz/köprücük kemiği üzerinde konumlandır.',
        'Kalça ve karın kaslarını sıkıca kilitle — bu belini korur.',
        'Başını hafif geriye çekerek barı düz dikey çizgide baş üstüne it.',
        'Bar başını geçince başı hafif öne al, üstte kilitle ve kontrollü indir.',
      ],
      stepsEn: [
        'Hold bar at front shoulders with hands just outside shoulder width.',
        'Squeeze glutes and brace abs hard to protect your lower back.',
        'Press the bar straight overhead, moving your head slightly back then through.',
        'Lower under control back to the clavicle.',
      ],
      mistakesTr: [
        'Ağır kiloda beli aşırı geriye bükerek hareketi üst göğüs itişine çevirmek.',
        'Dirsekleri barın arkasına kaçırmak.',
      ],
      mistakesEn: [
        'Excessively leaning back and arching the lumbar spine.',
        'Flaring elbows behind the bar instead of slightly in front.',
      ],
      tempoHintTr: '2-0-1-0 • Nefes tutarak kilitle, üstte nefes ver',
      tempoHintEn: '2-0-1-0 • Brace tightly on press, controlled descent',
    ),
    'ex_romanian_deadlift': const ExerciseFormGuide(
      exerciseId: 'ex_romanian_deadlift',
      primaryMuscles: [MuscleGroup.legs, MuscleGroup.glutes],
      secondaryMuscles: [MuscleGroup.back, MuscleGroup.core],
      stepsTr: [
        'Barı dik pozisyonda tut, dizlerini hafif (15°) kırık kilitle ve omuzları geride sabitle.',
        'Sırt düz kalacak şekilde kalçanı mümkün olduğunca geriye iterek barı bacaklara sürterek indir.',
        'Arka bacakta (hamstring) güçlü gerginlik hissettiğin noktada (genelde diz altı) dur.',
        'Kalçanı öne sürerek ve sıkarak başlangıç pozisyonuna dön.',
      ],
      stepsEn: [
        'Hold bar at hips with soft knees (15° bend) and tight lats.',
        'Push hips straight back keeping bar close to thighs and shins.',
        'Stop once hamstrings feel a deep stretch (usually mid-shin) without rounding back.',
        'Drive hips forward squeezing glutes to stand tall.',
      ],
      mistakesTr: [
        'Kalçayı geriye itmek yerine dizleri büküp squat yapmak.',
        'Daha aşağı inmek için beli yuvarlamak.',
      ],
      mistakesEn: [
        'Bending knees too much and turning it into a squat.',
        'Rounding the lower back to chase extra depth.',
      ],
      tempoHintTr: '3-1-1-0 • 3 sn yavaş iniş, arka bacak esnemesine odaklan',
      tempoHintEn: '3-1-1-0 • 3s slow hinge, feel deep hamstring stretch',
    ),
  };

  /// Returns an [ExerciseFormGuide] for any exercise, generating a clean fallback
  /// from its muscle groups & instructions if not in the custom map.
  static ExerciseFormGuide guideForExercise(Exercise exercise) {
    final direct = _guidesById[exercise.id];
    if (direct != null) return direct;

    final primary = exercise.muscleGroups.isNotEmpty
        ? [exercise.muscleGroups.first]
        : [MuscleGroup.fullBody];
    final secondary = exercise.muscleGroups.length > 1
        ? exercise.muscleGroups.sublist(1)
        : const <MuscleGroup>[];

    return ExerciseFormGuide(
      exerciseId: exercise.id,
      primaryMuscles: primary,
      secondaryMuscles: secondary,
      stepsTr: [
        'Ağırlığı kontrol edebileceğin seviyede ayarla, gövdeni ve karın kaslarını sabitle.',
        exercise.instructionsTr,
        'Tam hareket açıklığında (ROM) hedef kası üst noktada 1 saniye sık ve yavaşça başlangıca dön.',
      ],
      stepsEn: [
        'Choose a controllable load and brace your core and posture.',
        exercise.instructionsEn,
        'Move through full range of motion, pause briefly at peak contraction, and lower slowly.',
      ],
      mistakesTr: [
        'Ağırlığı kaldırmak için vücudu sallamak (momentum kullanmak).',
        'İniş (eksantrik) fazını kontrolsüz ve çok hızlı bırakmak.',
      ],
      mistakesEn: [
        'Using body momentum instead of target muscle tension.',
        'Dropping the weight too quickly on the eccentric phase.',
      ],
      tempoHintTr: '2-1-1-0 • Kontrollü iniş, hedef kasta 1 sn sıkıştırma',
      tempoHintEn: '2-1-1-0 • Controlled eccentric, 1s peak squeeze',
    );
  }

  /// Looks up an exercise by ID across the rich catalog, or null if not found.
  static Exercise? findById(String id) {
    for (final ex in richExerciseCatalog) {
      if (ex.id == id) return ex;
    }
    return null;
  }
}
