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

    // ==================== V2 EXPANDED CHEST (GÖĞÜS) ====================
    Exercise(
      id: 'ex_decline_barbell_bench_press',
      nameEn: 'Decline Barbell Bench Press',
      nameTr: 'Decline Barbell Bench Press (Alt Göğüs)',
      muscleGroups: [MuscleGroup.chest, MuscleGroup.triceps, MuscleGroup.shoulders],
      equipment: ExerciseEquipment.barbell,
      category: ExerciseCategory.compound,
      trackingMode: ExerciseTrackingMode.barbellTotal,
      instructionsEn:
          'Secure legs on decline bench, lower barbell to lower chest with tucked elbows, and press cleanly.',
      instructionsTr:
          'Ayakları decline sehpaya sabitle, barı alt göğüs hizasına kontrollü indir ve yukarı it.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_decline_db_bench_press',
      nameEn: 'Decline Dumbbell Bench Press',
      nameTr: 'Decline Dambıl Bench Press (Alt Göğüs)',
      muscleGroups: [MuscleGroup.chest, MuscleGroup.triceps, MuscleGroup.shoulders],
      equipment: ExerciseEquipment.dumbbell,
      category: ExerciseCategory.compound,
      trackingMode: ExerciseTrackingMode.dumbbellPerHand,
      instructionsEn:
          'Lie on decline bench, lower dumbbells beside lower chest, and press upward in a controlled arc.',
      instructionsTr:
          'Decline sehpaya uzan, dambılları alt göğüs yanına indirip kontrollü şekilde yukarı it.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_machine_chest_press',
      nameEn: 'Machine Chest Press',
      nameTr: 'Makine Göğüs Pres (Chest Press)',
      muscleGroups: [MuscleGroup.chest, MuscleGroup.triceps, MuscleGroup.shoulders],
      equipment: ExerciseEquipment.machine,
      category: ExerciseCategory.compound,
      trackingMode: ExerciseTrackingMode.machineOrCable,
      instructionsEn:
          'Adjust seat so handles align with mid-chest, keep shoulders pinned back, and press smoothly.',
      instructionsTr:
          'Koltuğu tutamaklar göğüs ortasına gelecek şekilde ayarla, omuzları geride tutarak ileri it.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_incline_db_fly',
      nameEn: 'Incline Dumbbell Fly',
      nameTr: 'Eğimli Dambıl Fly (Üst Göğüs Açış)',
      muscleGroups: [MuscleGroup.chest, MuscleGroup.shoulders],
      equipment: ExerciseEquipment.dumbbell,
      category: ExerciseCategory.isolation,
      trackingMode: ExerciseTrackingMode.dumbbellPerHand,
      instructionsEn:
          'Set bench to 30°, keep elbows slightly bent, open arms wide for a chest stretch, and hug back up.',
      instructionsTr:
          'Sehpayı 30° ayarla, dirsekleri hafif bükülü tutup kolları yanlara aç ve üst göğsü sıkarak kapat.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_landmine_press',
      nameEn: 'Landmine Press',
      nameTr: 'Landmine Press (Üst Göğüs & Omuz)',
      muscleGroups: [MuscleGroup.chest, MuscleGroup.shoulders, MuscleGroup.triceps, MuscleGroup.core],
      equipment: ExerciseEquipment.barbell,
      category: ExerciseCategory.compound,
      trackingMode: ExerciseTrackingMode.barbellTotal,
      instructionsEn:
          'Hold the barbell sleeve at chest height with braced core and press upward along the arc.',
      instructionsTr:
          'Karın kaslarını sıkı tutarak bar ucunu göğüs hizasından yukarı ve ileri doğru it.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_svend_press',
      nameEn: 'Svend Press',
      nameTr: 'Svend Press (Plaka Göğüs Sıkıştırma)',
      muscleGroups: [MuscleGroup.chest, MuscleGroup.shoulders],
      equipment: ExerciseEquipment.barbell,
      category: ExerciseCategory.isolation,
      trackingMode: ExerciseTrackingMode.barbellTotal,
      instructionsEn:
          'Squeeze weight plates together between palms at chest level and press straight forward.',
      instructionsTr:
          'Ağırlık plakasını avuç içleriyle göğüs önünde sıkıştırıp kolları düz ileri uzat.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_weighted_push_up',
      nameEn: 'Weighted Push-Up',
      nameTr: 'Ağırlıklı Şınav (Weighted Push-Up)',
      muscleGroups: [MuscleGroup.chest, MuscleGroup.triceps, MuscleGroup.core],
      equipment: ExerciseEquipment.bodyweight,
      category: ExerciseCategory.compound,
      trackingMode: ExerciseTrackingMode.weightedBodyweight,
      instructionsEn:
          'Wear a weight vest or plate on upper back, maintain a strict plank line, and press cleanly.',
      instructionsTr:
          'Sırta ağırlık yeleği veya plaka yerleştirerek düz plank hattında kontrollü şınav çek.',
      isDevelopmentMockData: false,
    ),

    // ==================== V2 EXPANDED BACK (SIRT) ====================
    Exercise(
      id: 'ex_chest_supported_db_row',
      nameEn: 'Chest-Supported Dumbbell Row',
      nameTr: 'Sehpa Destekli Dambıl Row',
      muscleGroups: [MuscleGroup.back, MuscleGroup.biceps],
      equipment: ExerciseEquipment.dumbbell,
      category: ExerciseCategory.compound,
      trackingMode: ExerciseTrackingMode.dumbbellPerHand,
      instructionsEn:
          'Lie chest-down on a 30° incline bench and row dumbbells toward hips while squeezing shoulder blades.',
      instructionsTr:
          '30° eğimli sehpaya yüzüstü uzan, bel yükü olmadan dambılları kalçaya doğru çek.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_pendlay_row',
      nameEn: 'Pendlay Row',
      nameTr: 'Pendlay Row (Patlayıcı Yerden Sırt Çekiş)',
      muscleGroups: [MuscleGroup.back, MuscleGroup.biceps, MuscleGroup.core],
      equipment: ExerciseEquipment.barbell,
      category: ExerciseCategory.compound,
      trackingMode: ExerciseTrackingMode.barbellTotal,
      instructionsEn:
          'Keep torso parallel to the floor, pull barbell explosively from dead stop to lower chest.',
      instructionsTr:
          'Gövdeyi yere paralel tut, her tekrarda barı yerden patlayıcı biçimde alt göğse çek.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_close_grip_lat_pulldown',
      nameEn: 'Close-Grip Lat Pulldown',
      nameTr: 'Dar Tutuş Lat Pulldown (V-Bar)',
      muscleGroups: [MuscleGroup.back, MuscleGroup.biceps],
      equipment: ExerciseEquipment.cable,
      category: ExerciseCategory.compound,
      trackingMode: ExerciseTrackingMode.machineOrCable,
      instructionsEn:
          'Use a V-bar or narrow neutral handle, drive elbows down close to torso to target lower lats.',
      instructionsTr:
          'V-bar tutamakla dirsekleri gövdeye yakın aşağı çekerek alt kanat kaslarını hedefle.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_meadows_row',
      nameEn: 'Meadows Row',
      nameTr: 'Meadows Row (Tek Kol Landmine Çekiş)',
      muscleGroups: [MuscleGroup.back, MuscleGroup.biceps],
      equipment: ExerciseEquipment.barbell,
      category: ExerciseCategory.compound,
      trackingMode: ExerciseTrackingMode.barbellTotal,
      instructionsEn:
          'Stand perpendicular to a landmine barbell, brace free elbow on thigh, and row the sleeve high.',
      instructionsTr:
          'Landmine bara yan dur, boş dirseğini uyluğa sabitle ve bar ucunu güçlüce geri çek.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_rack_pull',
      nameEn: 'Rack Pull',
      nameTr: 'Rack Pull (Üst Sırt & Trapez Deadlift)',
      muscleGroups: [MuscleGroup.back, MuscleGroup.glutes, MuscleGroup.core],
      equipment: ExerciseEquipment.barbell,
      category: ExerciseCategory.compound,
      trackingMode: ExerciseTrackingMode.barbellTotal,
      instructionsEn:
          'Set barbell on safety pins just below knee height, brace core, and drive hips forward to lockout.',
      instructionsTr:
          'Barı diz altı seviyesindeki sehpalara koy, sırtı düz tutup kalçayı kilitleyerek kaldır.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_back_extension',
      nameEn: 'Back Extension (Hyperextension)',
      nameTr: 'Bel Uzatma (Hyperextension)',
      muscleGroups: [MuscleGroup.back, MuscleGroup.glutes, MuscleGroup.legs],
      equipment: ExerciseEquipment.bodyweight,
      category: ExerciseCategory.isolation,
      trackingMode: ExerciseTrackingMode.weightedBodyweight,
      instructionsEn:
          'Hinge at hips on a 45° Roman chair and extend torso to neutral spine without hyperextending.',
      instructionsTr:
          '45° bel sehpasında kalçadan eğil, beli aşırı bükmeden nötr hizaya kadar yüksel.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_inverted_row',
      nameEn: 'Inverted Row',
      nameTr: 'Ters Barfiks (Inverted Row)',
      muscleGroups: [MuscleGroup.back, MuscleGroup.biceps, MuscleGroup.core],
      equipment: ExerciseEquipment.bodyweight,
      category: ExerciseCategory.bodyweight,
      trackingMode: ExerciseTrackingMode.bodyweight,
      instructionsEn:
          'Hang underneath a waist-high bar with straight body and pull chest cleanly up to the bar.',
      instructionsTr:
          'Bel hizasındaki barın altına gir, vücudu düz tutarak göğsünü bara doğru çek.',
      isDevelopmentMockData: false,
    ),

    // ==================== V2 EXPANDED SHOULDERS (OMUZ) ====================
    Exercise(
      id: 'ex_machine_shoulder_press',
      nameEn: 'Machine Shoulder Press',
      nameTr: 'Makine Omuz Pres (Shoulder Press)',
      muscleGroups: [MuscleGroup.shoulders, MuscleGroup.triceps],
      equipment: ExerciseEquipment.machine,
      category: ExerciseCategory.compound,
      trackingMode: ExerciseTrackingMode.machineOrCable,
      instructionsEn:
          'Keep back firmly against pad, press handles vertically overhead without shrugging traps.',
      instructionsTr:
          'Sırtı mindere yasla, omuzları kulaklara kaldırmadan tutamakları dikey olarak yukarı it.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_upright_row',
      nameEn: 'Upright Row',
      nameTr: 'Upright Row (Çeneye Çekiş)',
      muscleGroups: [MuscleGroup.shoulders, MuscleGroup.back],
      equipment: ExerciseEquipment.barbell,
      category: ExerciseCategory.compound,
      trackingMode: ExerciseTrackingMode.barbellTotal,
      instructionsEn:
          'Use a shoulder-width grip, lead with elbows to chest height, and lower under control.',
      instructionsTr:
          'Omuz genişliğinde tut, dirsekleri yanlara ve yukarı yönlendirerek barı üst göğse çek.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_reverse_pec_deck',
      nameEn: 'Reverse Pec Deck',
      nameTr: 'Ters Kelebek (Reverse Pec Deck)',
      muscleGroups: [MuscleGroup.shoulders, MuscleGroup.back],
      equipment: ExerciseEquipment.machine,
      category: ExerciseCategory.isolation,
      trackingMode: ExerciseTrackingMode.machineOrCable,
      instructionsEn:
          'Face the pad with chest supported, sweep arms backward with soft elbows to isolate rear delts.',
      instructionsTr:
          'Göğsünü mindere yasla, dirsekleri hafif bükülü tutarak kolları geriye açıp arka omuzu sık.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_barbell_shrug',
      nameEn: 'Barbell Shrug',
      nameTr: 'Barbell Shrug (Halter Trapez)',
      muscleGroups: [MuscleGroup.shoulders, MuscleGroup.back],
      equipment: ExerciseEquipment.barbell,
      category: ExerciseCategory.isolation,
      trackingMode: ExerciseTrackingMode.barbellTotal,
      instructionsEn:
          'Hold barbell at thighs with straight arms, elevate shoulders straight up toward ears, and pause.',
      instructionsTr:
          'Kollar düzken omuzları dikey olarak kulaklara doğru kaldır, üstte 1 sn bekle ve indir.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_db_shrug',
      nameEn: 'Dumbbell Shrug',
      nameTr: 'Dambıl Shrug (Dambıl Trapez)',
      muscleGroups: [MuscleGroup.shoulders, MuscleGroup.back],
      equipment: ExerciseEquipment.dumbbell,
      category: ExerciseCategory.isolation,
      trackingMode: ExerciseTrackingMode.dumbbellPerHand,
      instructionsEn:
          'Hold dumbbells at your sides, lift shoulders vertically without rolling, and squeeze upper traps.',
      instructionsTr:
          'Dambılları yanlarda tut, omuzları döndürmeden dikey yukarı kaldırıp üst trapezi sık.',
      isDevelopmentMockData: false,
    ),

    // ==================== V2 EXPANDED BICEPS & FOREARMS ====================
    Exercise(
      id: 'ex_concentration_curl',
      nameEn: 'Concentration Curl',
      nameTr: 'Konsantrasyon Curl (Tek Kol Biceps)',
      muscleGroups: [MuscleGroup.biceps],
      equipment: ExerciseEquipment.dumbbell,
      category: ExerciseCategory.isolation,
      trackingMode: ExerciseTrackingMode.dumbbellPerHand,
      instructionsEn:
          'Brace elbow against inner thigh, curl dumbbell smoothly without shoulder swing, and squeeze peak.',
      instructionsTr:
          'Dirseğini iç uyluğa sabitle, omuzdan destek almadan dambılı kaldırıp zirvede biceps kasını sık.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_cable_bicep_curl',
      nameEn: 'Cable Bicep Curl',
      nameTr: 'Kablo Biceps Curl',
      muscleGroups: [MuscleGroup.biceps],
      equipment: ExerciseEquipment.cable,
      category: ExerciseCategory.isolation,
      trackingMode: ExerciseTrackingMode.machineOrCable,
      instructionsEn:
          'Keep elbows pinned to sides and curl straight or EZ cable attachment under constant tension.',
      instructionsTr:
          'Dirsekleri gövde yanında sabit tutup alt kabloyu kesintisiz gerilimle omuza doğru çek.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_spider_curl',
      nameEn: 'Spider Curl',
      nameTr: 'Spider Curl (Eğimli Sehpa Ön Kol Biceps)',
      muscleGroups: [MuscleGroup.biceps],
      equipment: ExerciseEquipment.dumbbell,
      category: ExerciseCategory.isolation,
      trackingMode: ExerciseTrackingMode.dumbbellPerHand,
      instructionsEn:
          'Lie chest-down on an incline bench with arms hanging vertically and curl dumbbells smoothly.',
      instructionsTr:
          'Eğimli sehpaya yüzüstü yaslan, kolları yere dik sarkıtarak dambılları sallamadan kaldır.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_reverse_barbell_curl',
      nameEn: 'Reverse Barbell Curl',
      nameTr: 'Ters Tutuş Barbell Curl (Ön Kol)',
      muscleGroups: [MuscleGroup.biceps],
      equipment: ExerciseEquipment.barbell,
      category: ExerciseCategory.isolation,
      trackingMode: ExerciseTrackingMode.barbellTotal,
      instructionsEn:
          'Hold bar with pronated (palms down) grip and curl smoothly to build brachioradialis and forearms.',
      instructionsTr:
          'Barı üstten (avuç içi aşağı) tutuşla kavrayıp ön kol ve brakioradyalis için kontrollü kaldır.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_wrist_curl',
      nameEn: 'Wrist Curl',
      nameTr: 'Bilek Curl (Ön Kol Güçlendirme)',
      muscleGroups: [MuscleGroup.biceps],
      equipment: ExerciseEquipment.dumbbell,
      category: ExerciseCategory.isolation,
      trackingMode: ExerciseTrackingMode.dumbbellPerHand,
      instructionsEn:
          'Rest forearms flat on a bench with wrists hanging over edge and curl weight smoothly upward.',
      instructionsTr:
          'Ön kolları sehpaya sabitle, bilekleri kenardan sarkıtıp kontrollü şekilde yukarı kıvır.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_farmers_walk',
      nameEn: "Farmer's Walk",
      nameTr: "Çiftçi Yürüyüşü (Farmer's Walk)",
      muscleGroups: [MuscleGroup.fullBody, MuscleGroup.core, MuscleGroup.biceps],
      equipment: ExerciseEquipment.dumbbell,
      category: ExerciseCategory.compound,
      trackingMode: ExerciseTrackingMode.timedIsometric,
      instructionsEn:
          'Hold heavy dumbbells at your sides with tall posture, brace core, and walk steadily for time.',
      instructionsTr:
          'Ağır dambılları yanlarda tut, dik duruş ve sıkı karınla belirlenen süre boyunca yürü.',
      isDevelopmentMockData: false,
    ),

    // ==================== V2 EXPANDED TRICEPS ====================
    Exercise(
      id: 'ex_db_tricep_kickback',
      nameEn: 'Dumbbell Tricep Kickback',
      nameTr: 'Dambıl Triceps Kickback',
      muscleGroups: [MuscleGroup.triceps],
      equipment: ExerciseEquipment.dumbbell,
      category: ExerciseCategory.isolation,
      trackingMode: ExerciseTrackingMode.dumbbellPerHand,
      instructionsEn:
          'Hinge forward keeping upper arm parallel to floor, extend forearm back to full lockout.',
      instructionsTr:
          'Öne eğilip üst kolu yere paralel sabitle, ön kolu geriye tam kilitleyerek tricepsi sık.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_diamond_push_up',
      nameEn: 'Diamond Push-Up',
      nameTr: 'Elmas Şınav (Diamond Push-Up)',
      muscleGroups: [MuscleGroup.triceps, MuscleGroup.chest, MuscleGroup.core],
      equipment: ExerciseEquipment.bodyweight,
      category: ExerciseCategory.bodyweight,
      trackingMode: ExerciseTrackingMode.bodyweight,
      instructionsEn:
          'Place thumbs and index fingers together beneath chest and perform strict triceps-focused push-ups.',
      instructionsTr:
          'Başparmak ve işaret parmaklarını göğüs altında elmas şeklinde birleştirip kontrollü şınav çek.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_bench_dip',
      nameEn: 'Bench Dip',
      nameTr: 'Sehpa Dips (Bench Dip)',
      muscleGroups: [MuscleGroup.triceps, MuscleGroup.shoulders],
      equipment: ExerciseEquipment.bodyweight,
      category: ExerciseCategory.bodyweight,
      trackingMode: ExerciseTrackingMode.weightedBodyweight,
      instructionsEn:
          'Place hands behind you on a bench, lower hips smoothly until elbows reach 90°, then press up.',
      instructionsTr:
          'Ellerini arkadaki sehpaya koy, dirsekler 90° olana kadar kontrollü in ve tricepsle yüksel.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_single_arm_cable_pushdown',
      nameEn: 'Single-Arm Cable Pushdown',
      nameTr: 'Tek Kol Kablo Triceps İtiş',
      muscleGroups: [MuscleGroup.triceps],
      equipment: ExerciseEquipment.cable,
      category: ExerciseCategory.isolation,
      trackingMode: ExerciseTrackingMode.machineOrCable,
      instructionsEn:
          'Grip single cable handle, keep elbow tucked at ribcage, and extend arm fully downward.',
      instructionsTr:
          'Tek el tutamağını kavra, dirseği gövdede sabit tutarak kolu aşağı doğru tam aç.',
      isDevelopmentMockData: false,
    ),

    // ==================== V2 EXPANDED LEGS & GLUTES ====================
    Exercise(
      id: 'ex_front_squat',
      nameEn: 'Front Squat',
      nameTr: 'Ön Squat (Front Squat)',
      muscleGroups: [MuscleGroup.legs, MuscleGroup.glutes, MuscleGroup.core],
      equipment: ExerciseEquipment.barbell,
      category: ExerciseCategory.compound,
      trackingMode: ExerciseTrackingMode.barbellTotal,
      instructionsEn:
          'Rest barbell across front delts with high elbows, stay upright, squat deep, and drive up.',
      instructionsTr:
          'Barı ön omuzlara yerleştir, dirsekleri yüksek ve gövdeyi dik tutarak derin squat yap.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_hack_squat',
      nameEn: 'Hack Squat',
      nameTr: 'Hack Squat Makinesi',
      muscleGroups: [MuscleGroup.legs, MuscleGroup.glutes],
      equipment: ExerciseEquipment.machine,
      category: ExerciseCategory.compound,
      trackingMode: ExerciseTrackingMode.machineOrCable,
      instructionsEn:
          'Brace back firmly against sled pad, lower deep with knees tracking toes, and drive through feet.',
      instructionsTr:
          'Sırtı kızak minderine tam yasla, dizler ayak ucunu takip ederek derine in ve güçlü it.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_seated_leg_curl',
      nameEn: 'Seated Leg Curl',
      nameTr: 'Oturarak Arka Bacak (Seated Leg Curl)',
      muscleGroups: [MuscleGroup.legs],
      equipment: ExerciseEquipment.machine,
      category: ExerciseCategory.isolation,
      trackingMode: ExerciseTrackingMode.machineOrCable,
      instructionsEn:
          'Lock thigh pad snugly over knees and pull ankle roller smoothly underneath the seat.',
      instructionsTr:
          'Üst bacak pedini sıkıca sabitle, bilek silindirini koltuğun altına doğru kontrollü çek.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_sumo_deadlift',
      nameEn: 'Sumo Deadlift',
      nameTr: 'Sumo Deadlift (Geniş Duruş)',
      muscleGroups: [MuscleGroup.legs, MuscleGroup.glutes, MuscleGroup.back, MuscleGroup.core],
      equipment: ExerciseEquipment.barbell,
      category: ExerciseCategory.compound,
      trackingMode: ExerciseTrackingMode.barbellTotal,
      instructionsEn:
          'Take a wide stance with toes angled out, grip inside knees, keep chest tall, and spread the floor.',
      instructionsTr:
          'Geniş duruş ve dışa dönük ayaklarla barı dizlerin içinden kavra, göğsü dik tutup kaldır.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_db_step_up',
      nameEn: 'Dumbbell Step-Up',
      nameTr: 'Dambıl Step-Up (Kutuya Çıkış)',
      muscleGroups: [MuscleGroup.legs, MuscleGroup.glutes, MuscleGroup.core],
      equipment: ExerciseEquipment.dumbbell,
      category: ExerciseCategory.compound,
      trackingMode: ExerciseTrackingMode.dumbbellPerHand,
      instructionsEn:
          'Plant full foot on knee-high box and drive upward through the lead leg without pushing off back foot.',
      instructionsTr:
          'Ayağını kutuya tam bas, arka ayaktan sekmeden öndeki bacak gücüyle yukarı çık.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_seated_calf_raise',
      nameEn: 'Seated Calf Raise',
      nameTr: 'Oturarak Baldır Kaldırma (Seated Calf)',
      muscleGroups: [MuscleGroup.legs],
      equipment: ExerciseEquipment.machine,
      category: ExerciseCategory.isolation,
      trackingMode: ExerciseTrackingMode.machineOrCable,
      instructionsEn:
          'Lower heels fully for a deep soleus stretch, then press up high and pause 1 second at top.',
      instructionsTr:
          'Topukları tam aşağı indirip esnet, parmak ucunda yükselerek 1 saniye sık.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_hip_abduction_machine',
      nameEn: 'Hip Abduction Machine',
      nameTr: 'Kalça Dışa Açma Makinesi (Abduction)',
      muscleGroups: [MuscleGroup.glutes, MuscleGroup.legs],
      equipment: ExerciseEquipment.machine,
      category: ExerciseCategory.isolation,
      trackingMode: ExerciseTrackingMode.machineOrCable,
      instructionsEn:
          'Keep torso steady and push outer knee pads apart smoothly to target glute medius.',
      instructionsTr:
          'Gövdeyi sabit tut, diz pedlerini dışa doğru kontrollü açarak yan kalçayı sık.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_hip_adduction_machine',
      nameEn: 'Hip Adduction Machine',
      nameTr: 'İç Bacak Sıkıştırma Makinesi (Adduction)',
      muscleGroups: [MuscleGroup.legs],
      equipment: ExerciseEquipment.machine,
      category: ExerciseCategory.isolation,
      trackingMode: ExerciseTrackingMode.machineOrCable,
      instructionsEn:
          'Squeeze inner thigh pads together smoothly and return slowly under control.',
      instructionsTr:
          'İç bacak pedlerini kontrollü biçimde birbirine yaklaştırıp yavaşça geri aç.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_cable_glute_kickback',
      nameEn: 'Cable Glute Kickback',
      nameTr: 'Kablo Kalça Geri İtiş (Glute Kickback)',
      muscleGroups: [MuscleGroup.glutes, MuscleGroup.legs],
      equipment: ExerciseEquipment.cable,
      category: ExerciseCategory.isolation,
      trackingMode: ExerciseTrackingMode.machineOrCable,
      instructionsEn:
          'Attach ankle strap to low pulley, keep lower back neutral, and drive heel backward squeezing glute.',
      instructionsTr:
          'Bilek kayışını alt kabloya tak, beli bükmeden topuğu geriye itip kalçayı sık.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_nordic_hamstring_curl',
      nameEn: 'Nordic Hamstring Curl',
      nameTr: 'Nordic Hamstring Curl (Arka Bacak)',
      muscleGroups: [MuscleGroup.legs, MuscleGroup.glutes],
      equipment: ExerciseEquipment.bodyweight,
      category: ExerciseCategory.bodyweight,
      trackingMode: ExerciseTrackingMode.bodyweight,
      instructionsEn:
          'Anchor ankles firmly, keep hips straight, and lower torso as slowly as possible using hamstrings.',
      instructionsTr:
          'Ayak bileklerini sabitle, kalçayı düz tutup arka bacak gücüyle olabildiğince yavaş öne in.',
      isDevelopmentMockData: false,
    ),

    // ==================== V2 EXPANDED CORE (KARIN) ====================
    Exercise(
      id: 'ex_ab_wheel_rollout',
      nameEn: 'Ab Wheel Rollout',
      nameTr: 'Karın Tekerleği (Ab Wheel Rollout)',
      muscleGroups: [MuscleGroup.core, MuscleGroup.shoulders],
      equipment: ExerciseEquipment.bodyweight,
      category: ExerciseCategory.coreStability,
      trackingMode: ExerciseTrackingMode.bodyweight,
      instructionsEn:
          'Tuck pelvis slightly, roll wheel forward while keeping lower back flat, and pull back with abs.',
      instructionsTr:
          'Kalçayı hafif içeri topla, beli çukurlaştırmadan tekerleği ileri sürüp karınla geri çek.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_russian_twist',
      nameEn: 'Russian Twist',
      nameTr: 'Russian Twist (Yan Karın)',
      muscleGroups: [MuscleGroup.core],
      equipment: ExerciseEquipment.bodyweight,
      category: ExerciseCategory.coreStability,
      trackingMode: ExerciseTrackingMode.weightedBodyweight,
      instructionsEn:
          'Lean back at 45° with braced core and rotate torso smoothly from side to side.',
      instructionsTr:
          '45° geriye yaslan, karnı sıkı tutarak gövdeyi kontrollü şekilde sağa ve sola döndür.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_dead_bug',
      nameEn: 'Dead Bug',
      nameTr: 'Dead Bug (Derin Core Stabilizasyon)',
      muscleGroups: [MuscleGroup.core],
      equipment: ExerciseEquipment.bodyweight,
      category: ExerciseCategory.coreStability,
      trackingMode: ExerciseTrackingMode.bodyweight,
      instructionsEn:
          'Press lower back flat into floor and extend opposite arm and leg slowly while exhaling.',
      instructionsTr:
          'Belini yere tam yapıştır, nefes vererek ters kol ve bacağı yavaşça uzatıp geri getir.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_bicycle_crunch',
      nameEn: 'Bicycle Crunch',
      nameTr: 'Bisiklet Mekik (Bicycle Crunch)',
      muscleGroups: [MuscleGroup.core],
      equipment: ExerciseEquipment.bodyweight,
      category: ExerciseCategory.coreStability,
      trackingMode: ExerciseTrackingMode.bodyweight,
      instructionsEn:
          'Alternate bringing elbow toward opposite knee in a controlled pedaling rhythm without pulling neck.',
      instructionsTr:
          'Boynu çekmeden dirseği çapraz dize doğru kontrollü bisiklet ritmiyle yaklaştır.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_side_plank',
      nameEn: 'Side Plank',
      nameTr: 'Yan Plank (Side Plank)',
      muscleGroups: [MuscleGroup.core],
      equipment: ExerciseEquipment.bodyweight,
      category: ExerciseCategory.coreStability,
      trackingMode: ExerciseTrackingMode.timedIsometric,
      instructionsEn:
          'Stack feet, lift hips into a straight diagonal line on one forearm, and hold steadily.',
      instructionsTr:
          'Tek ön kol üzerinde kalçayı düz çizgiye kaldırıp yan karın kaslarını sıkarak bekle.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_pallof_press',
      nameEn: 'Pallof Press',
      nameTr: 'Pallof Press (Kablo Anti-Rotasyon Core)',
      muscleGroups: [MuscleGroup.core],
      equipment: ExerciseEquipment.cable,
      category: ExerciseCategory.coreStability,
      trackingMode: ExerciseTrackingMode.machineOrCable,
      instructionsEn:
          'Stand sideways to cable at chest height, press handle straight out, and resist rotational pull.',
      instructionsTr:
          'Kabloya yan dur, tutamağı göğüs önünden ileri itip gövdenin dönmesine diren.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_mountain_climbers',
      nameEn: 'Mountain Climbers',
      nameTr: 'Dağ Tırmanışı (Mountain Climbers)',
      muscleGroups: [MuscleGroup.core, MuscleGroup.cardio, MuscleGroup.fullBody],
      equipment: ExerciseEquipment.bodyweight,
      category: ExerciseCategory.coreStability,
      trackingMode: ExerciseTrackingMode.timedIsometric,
      instructionsEn:
          'Hold a high plank and drive knees rapidly and cleanly toward chest while keeping hips level.',
      instructionsTr:
          'Yüksek plank pozisyonunda kalçayı sabit tutup dizleri ritmik şekilde göğse çek.',
      isDevelopmentMockData: false,
    ),

    // ==================== KARDİYO (DEDICATED CARDIO SECTION) ====================
    Exercise(
      id: 'ex_cardio_walking',
      nameEn: 'Walking (Outdoor / Treadmill)',
      nameTr: 'Yürüyüş (Açık Hava / Koşu Bandı)',
      muscleGroups: [MuscleGroup.cardio, MuscleGroup.legs],
      equipment: ExerciseEquipment.cardioMachine,
      category: ExerciseCategory.cardio,
      trackingMode: ExerciseTrackingMode.cardio,
      instructionsEn:
          'Maintain a brisk, steady pace with upright posture and rhythmic arm swing.',
      instructionsTr:
          'Dik duruş ve düzenli kol salınımıyla tempolu ve kesintisiz yürüyüş yap.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_cardio_incline_walk',
      nameEn: 'Incline Treadmill Walk (12-3-30)',
      nameTr: 'Eğimli Yürüyüş (12-3-30 Koşu Bandı)',
      muscleGroups: [MuscleGroup.cardio, MuscleGroup.glutes, MuscleGroup.legs],
      equipment: ExerciseEquipment.cardioMachine,
      category: ExerciseCategory.cardio,
      trackingMode: ExerciseTrackingMode.cardio,
      instructionsEn:
          'Set treadmill incline to 10–12% at 4.5–5 km/h without holding handrails for Zone 2 fat burn.',
      instructionsTr:
          'Koşu bandını %10–12 eğim ve 4.5–5 km/s hıza ayarla; tutamaklara tutunmadan tempolu yürü.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_cardio_treadmill_run',
      nameEn: 'Treadmill Running',
      nameTr: 'Koşu Bandı Koşusu',
      muscleGroups: [MuscleGroup.cardio, MuscleGroup.legs],
      equipment: ExerciseEquipment.cardioMachine,
      category: ExerciseCategory.cardio,
      trackingMode: ExerciseTrackingMode.cardio,
      instructionsEn:
          'Use 1% incline to simulate outdoor air resistance and keep a light midfoot stride.',
      instructionsTr:
          'Açık hava direncini dengelemek için %1 eğimle ve orta ayak temasıyla akıcı koş.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_cardio_outdoor_run',
      nameEn: 'Outdoor Running',
      nameTr: 'Açık Hava Koşusu',
      muscleGroups: [MuscleGroup.cardio, MuscleGroup.legs, MuscleGroup.core],
      equipment: ExerciseEquipment.bodyweight,
      category: ExerciseCategory.cardio,
      trackingMode: ExerciseTrackingMode.cardio,
      instructionsEn:
          'Keep shoulders relaxed, cadence steady, and breathe rhythmically throughout your run.',
      instructionsTr:
          'Omuzları rahat bırak, adım ritmini ve nefes kontrolünü koruyarak koş.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_cardio_stationary_bike',
      nameEn: 'Stationary Bike / Spinning',
      nameTr: 'Kondisyon Bisikleti / Spinning',
      muscleGroups: [MuscleGroup.cardio, MuscleGroup.legs],
      equipment: ExerciseEquipment.cardioMachine,
      category: ExerciseCategory.cardio,
      trackingMode: ExerciseTrackingMode.cardio,
      instructionsEn:
          'Adjust seat height so knee has a slight bend at bottom of pedal stroke; keep steady cadence.',
      instructionsTr:
          'Sele yüksekliğini pedal en alttayken diz hafif bükülü kalacak şekilde ayarla ve sabit kadans tut.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_cardio_elliptical',
      nameEn: 'Elliptical Trainer',
      nameTr: 'Eliptik Bisiklet',
      muscleGroups: [MuscleGroup.cardio, MuscleGroup.fullBody, MuscleGroup.legs],
      equipment: ExerciseEquipment.cardioMachine,
      category: ExerciseCategory.cardio,
      trackingMode: ExerciseTrackingMode.cardio,
      instructionsEn:
          'Push and pull moving handles actively while driving smoothly through the pedals.',
      instructionsTr:
          'Eklem dostu tempo için pedalları akıcı çevirirken kol tutamaklarını aktif itip çek.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_cardio_rowing_machine',
      nameEn: 'Rowing Machine',
      nameTr: 'Kürek Makinesi (Rowing)',
      muscleGroups: [MuscleGroup.cardio, MuscleGroup.back, MuscleGroup.legs, MuscleGroup.core],
      equipment: ExerciseEquipment.cardioMachine,
      category: ExerciseCategory.cardio,
      trackingMode: ExerciseTrackingMode.cardio,
      instructionsEn:
          'Drive powerfully with legs first, then lean slightly back and pull handle to lower ribs.',
      instructionsTr:
          'Önce bacaklarla güçlü it, ardından gövdeyi hafif geri alıp tutamağı alt kaburgaya çek.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_cardio_stairmaster',
      nameEn: 'StairMaster',
      nameTr: 'Merdiven Makinesi (StairMaster)',
      muscleGroups: [MuscleGroup.cardio, MuscleGroup.glutes, MuscleGroup.legs],
      equipment: ExerciseEquipment.cardioMachine,
      category: ExerciseCategory.cardio,
      trackingMode: ExerciseTrackingMode.cardio,
      instructionsEn:
          'Climb with full foot steps and upright posture without leaning weight onto the rails.',
      instructionsTr:
          'Korkuluklara abanmadan dik duruşla tam ayak basarak merdiven çık.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_cardio_jump_rope',
      nameEn: 'Jump Rope',
      nameTr: 'İp Atlama (Jump Rope)',
      muscleGroups: [MuscleGroup.cardio, MuscleGroup.legs, MuscleGroup.core],
      equipment: ExerciseEquipment.bodyweight,
      category: ExerciseCategory.cardio,
      trackingMode: ExerciseTrackingMode.cardio,
      instructionsEn:
          'Turn the rope from your wrists, bounce lightly on balls of feet, and keep elbows tucked.',
      instructionsTr:
          'İpi bileklerden çevir, dirsekleri gövdeye yakın tutup parmak uçlarında hafif sıçra.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_cardio_hiit_sprints',
      nameEn: 'HIIT Sprint Intervals',
      nameTr: 'HIIT Sprint İnterval',
      muscleGroups: [MuscleGroup.cardio, MuscleGroup.legs, MuscleGroup.fullBody],
      equipment: ExerciseEquipment.bodyweight,
      category: ExerciseCategory.cardio,
      trackingMode: ExerciseTrackingMode.cardio,
      instructionsEn:
          'Alternate high-intensity 20–30s sprints with 40–60s active recovery walks or jogs.',
      instructionsTr:
          '20–30 sn yüksek tempolu sprint ile 40–60 sn aktif dinlenme yürüyüşünü dönüşümlü uygula.',
      isDevelopmentMockData: false,
    ),
    Exercise(
      id: 'ex_cardio_swimming',
      nameEn: 'Swimming',
      nameTr: 'Yüzme',
      muscleGroups: [MuscleGroup.cardio, MuscleGroup.fullBody, MuscleGroup.back, MuscleGroup.shoulders],
      equipment: ExerciseEquipment.bodyweight,
      category: ExerciseCategory.cardio,
      trackingMode: ExerciseTrackingMode.cardio,
      instructionsEn:
          'Maintain long streamlined strokes and bilateral breathing at a steady aerobic rhythm.',
      instructionsTr:
          'Uzun ve akıcı kulaçlarla dengeli nefes ritmi tutarak kesintisiz yüz.',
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
