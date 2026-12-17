import 'package:flutter/foundation.dart';

import '../../nutrition/domain/nutrition_calculator.dart';
import '../../nutrition/domain/nutrition_models.dart';
import '../../workout/domain/workout_models.dart';

/// Supported interactive app actions that Kibo can propose inside chat
/// for 1-tap user confirmation (Yaklaşım A).
enum KiboActionType {
  logMeal,
  logWater,
  logWorkoutExercise,
  updateHydrationTarget,
  toggleActiveDayBoost,
}

/// Execution lifecycle status for a proposed action card inside chat.
enum KiboActionStatus {
  pending,
  applying,
  applied,
  dismissed,
}

/// Immutable, user-confirmable action proposed by Kibo inside a chat message.
@immutable
class KiboProposedAction {
  const KiboProposedAction({
    required this.id,
    required this.type,
    required this.titleTr,
    required this.titleEn,
    required this.subtitleTr,
    required this.subtitleEn,
    required this.confirmLabelTr,
    required this.confirmLabelEn,
    this.status = KiboActionStatus.pending,
    this.food,
    this.portionGrams,
    this.mealCategory,
    this.quickCaloriesKcal,
    this.quickMealLabel,
    this.waterDeltaMl,
    this.exercise,
    this.setsCount,
    this.reps,
    this.weightKg,
    this.markSetsCompleted = true,
    this.newWaterTargetMl,
    this.activeDayBoostEnabled,
  });

  final String id;
  final KiboActionType type;
  final String titleTr;
  final String titleEn;
  final String subtitleTr;
  final String subtitleEn;
  final String confirmLabelTr;
  final String confirmLabelEn;
  final KiboActionStatus status;

  // Meal logging payload
  final Food? food;
  final double? portionGrams;
  final MealCategory? mealCategory;
  final double? quickCaloriesKcal;
  final String? quickMealLabel;

  // Water logging payload
  final int? waterDeltaMl;

  // Workout logging payload
  final Exercise? exercise;
  final int? setsCount;
  final int? reps;
  final double? weightKg;
  final bool markSetsCompleted;

  // Settings / targets payload
  final int? newWaterTargetMl;
  final bool? activeDayBoostEnabled;

  String localizedTitle(String lang) => lang == 'tr' ? titleTr : titleEn;
  String localizedSubtitle(String lang) =>
      lang == 'tr' ? subtitleTr : subtitleEn;
  String localizedConfirmLabel(String lang) =>
      lang == 'tr' ? confirmLabelTr : confirmLabelEn;

  KiboProposedAction copyWith({
    KiboActionStatus? status,
  }) {
    return KiboProposedAction(
      id: id,
      type: type,
      titleTr: titleTr,
      titleEn: titleEn,
      subtitleTr: subtitleTr,
      subtitleEn: subtitleEn,
      confirmLabelTr: confirmLabelTr,
      confirmLabelEn: confirmLabelEn,
      status: status ?? this.status,
      food: food,
      portionGrams: portionGrams,
      mealCategory: mealCategory,
      quickCaloriesKcal: quickCaloriesKcal,
      quickMealLabel: quickMealLabel,
      waterDeltaMl: waterDeltaMl,
      exercise: exercise,
      setsCount: setsCount,
      reps: reps,
      weightKg: weightKg,
      markSetsCompleted: markSetsCompleted,
      newWaterTargetMl: newWaterTargetMl,
      activeDayBoostEnabled: activeDayBoostEnabled,
    );
  }
}

/// Deterministic natural-language parser that extracts confirmable CALORI app
/// actions (meal logging, workout exercise/set logging, water logging, and
/// target/setting updates) from Turkish and English user messages.
abstract final class KiboActionParser {
  static int _seq = 0;

  static String _nextActionId(String prefix) {
    _seq += 1;
    return '${prefix}_${DateTime.now().millisecondsSinceEpoch}_$_seq';
  }

  static String _normalize(String input) {
    return input
        .toLowerCase()
        .replaceAll('İ', 'i')
        .replaceAll('I', 'ı')
        .replaceAll('ğ', 'g')
        .replaceAll('ü', 'u')
        .replaceAll('ş', 's')
        .replaceAll('ö', 'o')
        .replaceAll('ç', 'c')
        .replaceAll('ı', 'i')
        .trim();
  }

  static List<KiboProposedAction> parseUserMessage({
    required String rawMessage,
    required List<Food> availableFoods,
    required List<Exercise> availableExercises,
  }) {
    final actions = <KiboProposedAction>[];
    final norm = _normalize(rawMessage);
    if (norm.isEmpty) return actions;

    // 1. Update Daily Water Target (e.g. "su hedefimi 3000 ml yap", "water target 3L")
    final targetAction = _tryParseWaterTargetUpdate(norm);
    if (targetAction != null) {
      actions.add(targetAction);
    }

    // 2. Active Day +200 kcal Boost Toggle
    final boostAction = _tryParseActiveDayBoost(norm);
    if (boostAction != null) {
      actions.add(boostAction);
    }

    // 3. Log Water Intake (e.g. "500 ml su içtim", "2 bardak su ekle")
    if (targetAction == null) {
      final waterAction = _tryParseWaterIntake(norm);
      if (waterAction != null) {
        actions.add(waterAction);
      }
    }

    // 4. Log Workout Exercises & Sets (e.g. "4x10 60 kg bench press ve 3x12 alna triceps yaptım")
    actions.addAll(_tryParseWorkoutExercises(norm, availableExercises));

    // 5. Log Meal Items (e.g. "akşam yemeğinde 2 adet kayseri kıymalı pide yedim")
    actions.addAll(_tryParseMealItems(norm, rawMessage, availableFoods));

    return actions;
  }

  static KiboProposedAction? _tryParseWaterTargetUpdate(String norm) {
    final isWaterTarget = (norm.contains('su hedef') ||
            norm.contains('water target') ||
            norm.contains('water goal')) &&
        (norm.contains('yap') ||
            norm.contains('ayarla') ||
            norm.contains('guncelle') ||
            norm.contains('degistir') ||
            norm.contains('set') ||
            norm.contains('update'));
    if (!isWaterTarget) return null;

    final literMatch = RegExp(r'(\d+(?:[.,]\d+)?)\s*(?:l|lt|litre|liter)\b')
        .firstMatch(norm);
    final mlMatch = RegExp(r'(\d{3,5})\s*ml\b').firstMatch(norm);

    int? targetMl;
    if (mlMatch != null) {
      targetMl = int.tryParse(mlMatch.group(1)!);
    } else if (literMatch != null) {
      final liters =
          double.tryParse(literMatch.group(1)!.replaceAll(',', '.'));
      if (liters != null) targetMl = (liters * 1000).round();
    }

    if (targetMl == null || targetMl < 500 || targetMl > 12000) return null;

    return KiboProposedAction(
      id: _nextActionId('water_target'),
      type: KiboActionType.updateHydrationTarget,
      titleTr: 'Günlük Su Hedefini Güncelle',
      titleEn: 'Update Daily Water Target',
      subtitleTr: 'Yeni hedef: $targetMl ml (${(targetMl / 1000).toStringAsFixed(1)} L)',
      subtitleEn: 'New target: $targetMl ml (${(targetMl / 1000).toStringAsFixed(1)} L)',
      confirmLabelTr: 'Hedefi Güncelle',
      confirmLabelEn: 'Update Target',
      newWaterTargetMl: targetMl,
    );
  }

  static KiboProposedAction? _tryParseActiveDayBoost(String norm) {
    final mentionsBoost = norm.contains('spor gun') ||
        norm.contains('aktif gun') ||
        norm.contains('+200') ||
        norm.contains('active day');
    final mentionsToggle = norm.contains('ac') ||
        norm.contains('ekle') ||
        norm.contains('aktif') ||
        norm.contains('kapat') ||
        norm.contains('enable') ||
        norm.contains('disable');
    if (!mentionsBoost || !mentionsToggle) return null;

    final enable = !norm.contains('kapat') && !norm.contains('disable');
    return KiboProposedAction(
      id: _nextActionId('active_boost'),
      type: KiboActionType.toggleActiveDayBoost,
      titleTr: enable
          ? 'Spor Günü Desteğini Aç (+200 kcal)'
          : 'Spor Günü Desteğini Kapat',
      titleEn: enable
          ? 'Enable Active Day Boost (+200 kcal)'
          : 'Disable Active Day Boost',
      subtitleTr: enable
          ? 'Günlük kalori hedefine +200 kcal ve +50g karbonhidrat eklenir.'
          : 'Günlük hedefler standart seviyesine döner.',
      subtitleEn: enable
          ? 'Adds +200 kcal and +50g carbs to today\'s daily targets.'
          : 'Returns daily targets to baseline.',
      confirmLabelTr: enable ? 'Desteği Aç' : 'Desteği Kapat',
      confirmLabelEn: enable ? 'Enable Boost' : 'Disable Boost',
      activeDayBoostEnabled: enable,
    );
  }

  static KiboProposedAction? _tryParseWaterIntake(String norm) {
    final mentionsWater = norm.contains(' su ') ||
        norm.startsWith('su ') ||
        norm.endsWith(' su') ||
        norm.contains('su ictim') ||
        norm.contains('su ekle') ||
        norm.contains('water');
    final hasActionVerb = norm.contains('ictim') ||
        norm.contains('ekle') ||
        norm.contains('drank') ||
        norm.contains('add') ||
        norm.contains('log');
    if (!mentionsWater || !hasActionVerb) return null;

    int? ml;
    final mlMatch = RegExp(r'(\d{2,4})\s*ml\b').firstMatch(norm);
    final literMatch = RegExp(r'(\d+(?:[.,]\d+)?)\s*(?:l|lt|litre|liter)\b')
        .firstMatch(norm);
    final glassMatch = RegExp(r'(\d+)\s*(?:bardak|glass|cup)\b').firstMatch(norm);
    final bottleMatch = RegExp(r'(\d+)\s*(?:sise|bottle)\b').firstMatch(norm);

    if (mlMatch != null) {
      ml = int.tryParse(mlMatch.group(1)!);
    } else if (literMatch != null) {
      final liters =
          double.tryParse(literMatch.group(1)!.replaceAll(',', '.'));
      if (liters != null) ml = (liters * 1000).round();
    } else if (glassMatch != null) {
      final count = int.tryParse(glassMatch.group(1)!);
      if (count != null) ml = count * 250;
    } else if (bottleMatch != null) {
      final count = int.tryParse(bottleMatch.group(1)!);
      if (count != null) ml = count * 500;
    } else {
      ml = 250;
    }

    if (ml == null || ml <= 0 || ml > 5000) return null;

    return KiboProposedAction(
      id: _nextActionId('water_log'),
      type: KiboActionType.logWater,
      titleTr: 'Su Tüketimi Ekle (+$ml ml)',
      titleEn: 'Log Water Intake (+$ml ml)',
      subtitleTr: 'Bugünkü su takibine $ml ml eklenecek.',
      subtitleEn: 'Adds $ml ml to today\'s hydration log.',
      confirmLabelTr: '+$ml ml Ekle',
      confirmLabelEn: 'Add +$ml ml',
      waterDeltaMl: ml,
    );
  }

  static List<KiboProposedAction> _tryParseWorkoutExercises(
    String norm,
    List<Exercise> availableExercises,
  ) {
    final hasWorkoutVerb = norm.contains('yaptim') ||
        norm.contains('ekle') ||
        norm.contains('guncelle') ||
        norm.contains('antrenman') ||
        norm.contains('spor') ||
        norm.contains('set') ||
        norm.contains('did') ||
        norm.contains('log') ||
        norm.contains('add') ||
        RegExp(r'\b\d+\s*[x×]\s*\d+\b').hasMatch(norm);
    if (!hasWorkoutVerb || availableExercises.isEmpty) return const [];

    final markCompleted = norm.contains('yaptim') ||
        norm.contains('tamamladim') ||
        norm.contains('did') ||
        norm.contains('finished');

    // Split compound sentences on "ve", "and", ","
    final segments = norm
        .split(RegExp(r'\s+ve\s+|\s+and\s+|,'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    final actions = <KiboProposedAction>[];
    final seenExerciseIds = <String>{};

    for (final seg in segments) {
      final matched = _findBestExercise(seg, availableExercises);
      if (matched == null || seenExerciseIds.contains(matched.id)) continue;
      seenExerciseIds.add(matched.id);

      var setsCount = 3;
      var reps = 10;
      var weightKg = matched.equipment == ExerciseEquipment.bodyweight
          ? 0.0
          : 20.0;

      final setRepMatch = RegExp(r'(\d+)\s*[x×]\s*(\d+)').firstMatch(seg);
      if (setRepMatch != null) {
        setsCount = (int.tryParse(setRepMatch.group(1)!) ?? 3).clamp(1, 12);
        reps = (int.tryParse(setRepMatch.group(2)!) ?? 10).clamp(1, 100);
      } else {
        final setOnly = RegExp(r'(\d+)\s*set').firstMatch(seg);
        final repOnly = RegExp(r'(\d+)\s*(?:tekrar|rep)').firstMatch(seg);
        if (setOnly != null) {
          setsCount = (int.tryParse(setOnly.group(1)!) ?? 3).clamp(1, 12);
        }
        if (repOnly != null) {
          reps = (int.tryParse(repOnly.group(1)!) ?? 10).clamp(1, 100);
        }
      }

      final kgMatch = RegExp(r'(\d+(?:[.,]\d+)?)\s*(?:kg|kilo)\b').firstMatch(seg);
      if (kgMatch != null) {
        weightKg =
            double.tryParse(kgMatch.group(1)!.replaceAll(',', '.')) ?? weightKg;
      }

      final weightStr = weightKg > 0 ? ' • ${weightKg.toStringAsFixed(0)} kg' : '';
      actions.add(
        KiboProposedAction(
          id: _nextActionId('workout_ex'),
          type: KiboActionType.logWorkoutExercise,
          titleTr: matched.nameTr,
          titleEn: matched.nameEn,
          subtitleTr:
              '$setsCount set × $reps tekrar$weightStr (${markCompleted ? 'Tamamlandı' : 'Antrenman listesine'})',
          subtitleEn:
              '$setsCount sets × $reps reps$weightStr (${markCompleted ? 'Completed' : 'Add to session'})',
          confirmLabelTr: 'Antrenmana Ekle',
          confirmLabelEn: 'Add to Workout',
          exercise: matched,
          setsCount: setsCount,
          reps: reps,
          weightKg: weightKg,
          markSetsCompleted: markCompleted,
        ),
      );
    }

    return actions;
  }

  static Exercise? _findBestExercise(String segment, List<Exercise> catalog) {
    final aliasKeywords = <String, List<String>>{
      'ex_skull_crusher': ['alna triceps', 'skull crusher', 'skullcrusher'],
      'ex_barbell_bench_press': ['bench press', 'gogus pres'],
      'ex_incline_db_press': ['incline', 'ust gogus'],
      'ex_lat_pulldown': ['lat pulldown', 'sirt cekis'],
      'ex_barbell_back_squat': ['back squat', 'squat'],
      'ex_bulgarian_split_squat': ['bulgarian', 'split squat'],
      'ex_deadlift': ['deadlift'],
      'ex_romanian_deadlift': ['romanian', 'rdl'],
      'ex_pull_up': ['barfiks', 'pull up', 'pull-up'],
      'ex_push_up': ['sinav', 'push up', 'push-up'],
      'ex_db_lateral_raise': ['lateral raise', 'yan omuz'],
      'ex_overhead_barbell_press': ['overhead press', 'omuz pres', 'ohp'],
      'ex_dumbbell_bicep_curl': ['bicep curl', 'biceps curl'],
      'ex_hammer_curl': ['hammer curl', 'cekic'],
      'ex_cable_tricep_pushdown': ['pushdown', 'triceps itis'],
      'ex_leg_press': ['leg press'],
      'ex_leg_extension': ['leg extension', 'on bacak'],
      'ex_lying_leg_curl': ['leg curl', 'arka bacak'],
      'ex_machine_hip_thrust': ['hip thrust', 'glute bridge'],
      'ex_bodyweight_plank_knee_raise': ['plank'],
      'ex_face_pull': ['face pull'],
      'ex_seated_cable_row': ['cable row', 'seated row'],
      'ex_barbell_row': ['barbell row'],
      'ex_chest_dips': ['dips'],
      'ex_walking_lunge': ['lunge'],
      'ex_standing_calf_raise': ['calf raise', 'baldir'],
      'ex_hanging_leg_raise': ['leg raise', 'bacak kaldirma'],
      'ex_cable_crunch': ['cable crunch', 'mekik'],
      'ex_kettlebell_swing': ['kettlebell swing'],
    };

    for (final entry in aliasKeywords.entries) {
      for (final kw in entry.value) {
        if (segment.contains(kw)) {
          final found = catalog.cast<Exercise?>().firstWhere(
                (e) => e?.id == entry.key,
                orElse: () => null,
              );
          if (found != null) return found;
        }
      }
    }

    // Fallback: direct substring match on normalized catalog names
    for (final ex in catalog) {
      final en = _normalize(ex.nameEn).replaceAll('(dev catalog)', '').trim();
      final tr =
          _normalize(ex.nameTr).replaceAll('(gelistirici katalogu)', '').trim();
      if ((en.length >= 4 && segment.contains(en)) ||
          (tr.length >= 4 && segment.contains(tr))) {
        return ex;
      }
    }
    return null;
  }

  static List<KiboProposedAction> _tryParseMealItems(
    String norm,
    String rawMessage,
    List<Food> availableFoods,
  ) {
    final hasMealVerb = norm.contains('yedim') ||
        norm.contains('ekle') ||
        norm.contains('kahvalti') ||
        norm.contains('ogle') ||
        norm.contains('aksam') ||
        norm.contains('ara ogun') ||
        norm.contains('ate') ||
        norm.contains('dinner') ||
        norm.contains('lunch') ||
        norm.contains('breakfast') ||
        norm.contains('snack');
    if (!hasMealVerb) return const [];

    final category = _detectMealCategory(norm);
    final categoryLabelTr = switch (category) {
      MealCategory.breakfast => 'Kahvaltı',
      MealCategory.lunch => 'Öğle Yemeği',
      MealCategory.dinner => 'Akşam Yemeği',
      MealCategory.snacks => 'Ara Öğün',
    };
    final categoryLabelEn = switch (category) {
      MealCategory.breakfast => 'Breakfast',
      MealCategory.lunch => 'Lunch',
      MealCategory.dinner => 'Dinner',
      MealCategory.snacks => 'Snacks',
    };

    final segments = norm
        .split(RegExp(r'\s+ve\s+|\s+and\s+|,'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    final actions = <KiboProposedAction>[];
    final seenFoodIds = <String>{};

    for (final seg in segments) {
      final food = _findBestFood(seg, availableFoods);
      if (food == null || seenFoodIds.contains(food.id)) continue;
      seenFoodIds.add(food.id);

      double grams = food.defaultServing.grams;
      String portionLabelTr = food.defaultServing.labelTr;
      String portionLabelEn = food.defaultServing.labelEn;

      final gramMatch = RegExp(r'(\d+(?:[.,]\d+)?)\s*(?:g|gr|gram)\b').firstMatch(seg);
      final pieceMatch = RegExp(r'(\d+(?:[.,]\d+)?)\s*(?:adet|tane|porsiyon|dilim|piece)\b')
          .firstMatch(seg);

      if (gramMatch != null) {
        grams = double.tryParse(gramMatch.group(1)!.replaceAll(',', '.')) ??
            food.defaultServing.grams;
        portionLabelTr = '${grams.toStringAsFixed(0)} g';
        portionLabelEn = '${grams.toStringAsFixed(0)} g';
      } else if (pieceMatch != null) {
        final pieces =
            double.tryParse(pieceMatch.group(1)!.replaceAll(',', '.')) ?? 1.0;
        grams = pieces * food.defaultServing.grams;
        final pieceText = (pieces - pieces.roundToDouble()).abs() < 0.01
            ? pieces.round().toString()
            : pieces.toStringAsFixed(1);
        portionLabelTr = '$pieceText adet (${grams.toStringAsFixed(0)} g)';
        portionLabelEn = '$pieceText piece (${grams.toStringAsFixed(0)} g)';
      }

      final macros = NutritionCalculator.calculateFoodPortion(food, grams);
      actions.add(
        KiboProposedAction(
          id: _nextActionId('meal_log'),
          type: KiboActionType.logMeal,
          titleTr: food.nameTr,
          titleEn: food.nameEn,
          subtitleTr:
              '$categoryLabelTr • $portionLabelTr • ${macros.caloriesKcal.toStringAsFixed(0)} kcal (${macros.proteinGrams.toStringAsFixed(0)}g P)',
          subtitleEn:
              '$categoryLabelEn • $portionLabelEn • ${macros.caloriesKcal.toStringAsFixed(0)} kcal (${macros.proteinGrams.toStringAsFixed(0)}g P)',
          confirmLabelTr: '$categoryLabelTr\'ne Ekle',
          confirmLabelEn: 'Add to $categoryLabelEn',
          food: food,
          portionGrams: grams,
          mealCategory: category,
        ),
      );
    }

    // Fallback: Quick Calorie Entry (e.g. "akşam yemeğine 550 kcal ekle")
    if (actions.isEmpty) {
      final kcalMatch = RegExp(r'(\d{2,4})\s*(?:kcal|kalori)\b').firstMatch(norm);
      if (kcalMatch != null && !norm.contains('hedef') && !norm.contains('target')) {
        final kcal = double.tryParse(kcalMatch.group(1)!);
        if (kcal != null && kcal > 0 && kcal <= 5000) {
          actions.add(
            KiboProposedAction(
              id: _nextActionId('quick_kcal'),
              type: KiboActionType.logMeal,
              titleTr: '$categoryLabelTr Hızlı Kalori',
              titleEn: '$categoryLabelEn Quick Calories',
              subtitleTr: '${kcal.toStringAsFixed(0)} kcal ($categoryLabelTr)',
              subtitleEn: '${kcal.toStringAsFixed(0)} kcal ($categoryLabelEn)',
              confirmLabelTr: 'Öğüne Ekle',
              confirmLabelEn: 'Add to Meal',
              mealCategory: category,
              quickCaloriesKcal: kcal,
              quickMealLabel: rawMessage.trim(),
            ),
          );
        }
      }
    }

    return actions;
  }

  static MealCategory _detectMealCategory(String norm) {
    if (norm.contains('kahvalti') || norm.contains('breakfast') || norm.contains('sabah')) {
      return MealCategory.breakfast;
    }
    if (norm.contains('ogle') || norm.contains('lunch')) {
      return MealCategory.lunch;
    }
    if (norm.contains('ara ogun') || norm.contains('atistirmalik') || norm.contains('snack')) {
      return MealCategory.snacks;
    }
    if (norm.contains('aksam') || norm.contains('dinner')) {
      return MealCategory.dinner;
    }
    final hour = DateTime.now().hour;
    if (hour < 11) return MealCategory.breakfast;
    if (hour < 16) return MealCategory.lunch;
    if (hour < 21) return MealCategory.dinner;
    return MealCategory.snacks;
  }

  static Food? _findBestFood(String segment, List<Food> catalog) {
    final aliasKeywords = <String, List<String>>{
      'out_kayseri_kiymali_pide': ['kiymali pide', 'kayseri kiymali'],
      'out_kayseri_peynirli_sebzeli_pide': ['peynirli pide', 'sebzeli pide', 'peynirli&sebzeli'],
      'dev_food_chicken_breast': ['tavuk gogsu', 'izgara tavuk', 'chicken breast'],
      'dev_food_eggs': ['yumurta', 'egg'],
      'dev_food_oats': ['yulaf', 'oat'],
      'dev_food_brown_rice': ['pirinc', 'pilav', 'rice'],
      'dev_food_salmon': ['somon', 'salmon'],
      'dev_food_greek_yogurt': ['yogurt', 'suzme'],
      'dev_food_almonds': ['badem', 'almond'],
    };

    for (final entry in aliasKeywords.entries) {
      for (final kw in entry.value) {
        if (segment.contains(kw)) {
          final found = catalog.cast<Food?>().firstWhere(
                (f) => f?.code == entry.key || f?.id == entry.key,
                orElse: () => null,
              );
          if (found != null) return found;
        }
      }
    }

    // Substring match against normalized catalog food names
    for (final food in catalog) {
      final tr = _normalize(food.nameTr)
          .replaceAll('(gelistirici katalogu)', '')
          .replaceAll('(1 adet)', '')
          .trim();
      final en = _normalize(food.nameEn)
          .replaceAll('(dev catalog)', '')
          .replaceAll('(1 piece)', '')
          .trim();
      if ((tr.length >= 4 && segment.contains(tr)) ||
          (en.length >= 4 && segment.contains(en))) {
        return food;
      }
    }
    return null;
  }
}
