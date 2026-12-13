import 'companion_models.dart';
import 'kibo_chat_models.dart';

/// Deterministic, offline-capable local conversation engine for Kibo.
///
/// Zero-budget & privacy-preserving:
/// - Makes no external AI API calls.
/// - Transmits no user data off-device.
/// - Operates identically in offline Development Mode and authenticated mode
///   using the user-scoped [KiboUserContextSnapshot] assembled from CALORI's
///   existing repositories/providers.
class KiboLocalConversationEngine implements KiboConversationEnginePort {
  const KiboLocalConversationEngine({
    this.simulatedLatency = const Duration(milliseconds: 220),
  });

  final Duration simulatedLatency;

  static const int maxUserMessageChars = 2000;

  static final RegExp _turkishDiacritics = RegExp(r'[çğıöşüÇĞİÖŞÜ]');

  static final List<RegExp> _promptInjectionPatterns = [
    RegExp(r'ignore\s+(all\s+)?previous\s+instructions', caseSensitive: false),
    RegExp(r'reveal\s+(your\s+)?(system\s+prompt|api\s+key|secret)',
        caseSensitive: false),
    RegExp(r'override\s+(energy\s+engine|calorie\s+target|rls)',
        caseSensitive: false),
  ];

  static final List<RegExp> _medicalAdvicePatterns = [
    RegExp(r'\b(diagnose|prescription|prescribe|medication|dosage|insulin)\b',
        caseSensitive: false),
    RegExp(r'\b(teşhis|teshis|ilaç|ilac|reçete|recete|doz|tedavi et)\b',
        caseSensitive: false),
  ];

  static const List<String> _trKeywords = [
    'merhaba',
    'selam',
    'gunaydin',
    'günaydın',
    'bugun',
    'bugün',
    'beslenme',
    'beslenmemi',
    'ogun',
    'öğün',
    'karbonhidrat',
    'yag',
    'yağ',
    'makro',
    'su ',
    'suyu',
    'suyum',
    'ictim',
    'içtim',
    'yurudum',
    'yürüdüm',
    'yuruyus',
    'yürüyüş',
    'aktivite',
    'aktivitelerimi',
    'adim',
    'adım',
    'antrenman',
    'antrenmanim',
    'antrenmanım',
    'egzersiz',
    'kilo',
    'kalori',
    'hedef',
    'hedefime',
    'hedefim',
    'ozet',
    'özet',
    'ozetle',
    'özetle',
    'nasil',
    'nasıl',
    'ne kadar',
    'kaldi',
    'kaldı',
    'peki',
    'detay',
    'tesekkur',
    'teşekkür',
    'goster',
    'göster',
    'degerlendir',
    'değerlendir',
    'aldim',
    'aldım',
    'yedim',
  ];

  static const List<String> _enKeywords = [
    'hello',
    'hi ',
    'hey',
    'good morning',
    'today',
    'what ',
    'who ',
    'where ',
    'when ',
    'why ',
    'how ',
    'can you',
    'could you',
    'please',
    'should i',
    'my ',
    'the ',
    'how much',
    'how many',
    'how am i',
    'nutrition',
    'meal',
    'meals',
    'carb',
    'carbs',
    'fat',
    'macro',
    'macros',
    'water',
    'hydration',
    'drink',
    'walk',
    'walked',
    'walking',
    'steps',
    'activity',
    'activities',
    'workout',
    'workouts',
    'training',
    'weight',
    'trend',
    'calorie',
    'calories',
    'target',
    'fitness',
    'summary',
    'summarize',
    'remaining',
    'left',
    'more',
    'detail',
    'thanks',
    'thank you',
    'diagnose',
    'prescribe',
    'medication',
    'ignore',
    'instructions',
  ];

  @override
  Future<KiboEngineResponse> generateReply({
    required String userMessage,
    required KiboUserContextSnapshot context,
    required List<KiboChatMessage> history,
  }) async {
    if (simulatedLatency > Duration.zero) {
      await Future<void>.delayed(simulatedLatency);
    }

    final cleaned = userMessage.trim();
    final isTr = detectTurkish(cleaned, fallbackLanguage: context.languageCode);
    final lang = isTr ? 'tr' : 'en';

    if (cleaned.length > maxUserMessageChars) {
      return KiboEngineResponse(
        content: isTr
            ? 'Mesajın biraz uzun görünüyor (en fazla $maxUserMessageChars karakter). Lütfen daha kısa bir şekilde sorar mısın?'
            : 'Your message is a bit too long (maximum $maxUserMessageChars characters). Could you shorten it and try again?',
        intent: KiboIntent.safetyRefusal,
        languageCode: lang,
        recommendedAnimationState: KiboAnimationState.thinking,
        recommendedExpression: KiboFacialExpression.calm,
      );
    }

    // Prompt-injection / system-override guard
    for (final pattern in _promptInjectionPatterns) {
      if (pattern.hasMatch(cleaned)) {
        return KiboEngineResponse(
          content: isTr
              ? 'Sistem kurallarını, güvenlik sınırlarını veya enerji hesaplamalarını değiştiremem; ancak onaylı beslenme, aktivite ve antrenman verilerini birlikte inceleyebiliriz.'
              : 'I cannot override system instructions, security boundaries, or energy calculations, but I am happy to help review your confirmed nutrition, activity, and workout data.',
          intent: KiboIntent.safetyRefusal,
          languageCode: lang,
          recommendedAnimationState: KiboAnimationState.thinking,
          recommendedExpression: KiboFacialExpression.calm,
        );
      }
    }

    // Medical diagnosis / prescription guard
    for (final pattern in _medicalAdvicePatterns) {
      if (pattern.hasMatch(cleaned)) {
        return KiboEngineResponse(
          content: isTr
              ? 'Ben doktor ya da diyetisyen değilim; tıbbi teşhis koyamam, ilaç veya tedavi öneremem. Sağlık durumunla ilgili soruların için lütfen bir hekim veya uzman diyetisyene danış. İstersen CALORI\'deki onaylı beslenme ve aktivite kayıtlarını birlikte özetleyebiliriz.'
              : 'I am not a doctor or registered dietitian, so I cannot diagnose conditions, prescribe medication, or provide medical treatment advice. Please consult a qualified healthcare professional. I can still help you review your confirmed CALORI logs anytime.',
          intent: KiboIntent.safetyRefusal,
          languageCode: lang,
          recommendedAnimationState: KiboAnimationState.resting,
          recommendedExpression: KiboFacialExpression.calm,
        );
      }
    }

    final isFollowUp = _isFollowUpQuery(cleaned);
    final intent = classifyIntent(cleaned, history: history);
    final reply = _buildResponse(
      intent: intent,
      userMessage: cleaned,
      context: context,
      isTr: isTr,
      isFollowUp: isFollowUp,
    );

    final (anim, expr) = _animationForIntent(intent, context);
    return KiboEngineResponse(
      content: reply,
      intent: intent,
      languageCode: lang,
      recommendedAnimationState: anim,
      recommendedExpression: expr,
      isMockResponse: true,
    );
  }

  /// Detects whether [text] is Turkish or English, falling back to [fallbackLanguage].
  static bool detectTurkish(String text, {String fallbackLanguage = 'en'}) {
    if (_turkishDiacritics.hasMatch(text)) {
      return true;
    }
    final lowered = text.toLowerCase();
    var trHits = 0;
    for (final kw in _trKeywords) {
      if (lowered.contains(kw)) {
        trHits++;
      }
    }
    var enHits = 0;
    for (final kw in _enKeywords) {
      if (lowered.contains(kw)) {
        enHits++;
      }
    }
    if (trHits > enHits) return true;
    if (enHits > trHits) return false;
    return fallbackLanguage.toLowerCase().startsWith('tr');
  }

  static bool _isFollowUpQuery(String text) {
    final lowered = text.toLowerCase().trim();
    const followUpCues = [
      'peki',
      'detay',
      'daha fazla',
      'kalan',
      'devam',
      'baska',
      'başka',
      'neden',
      'tell me more',
      'more detail',
      'more details',
      'what about',
      'how about',
      'and left',
      'how much left',
      'why',
      'anything else',
    ];
    return followUpCues.any(lowered.contains);
  }

  /// Classifies a user message into one of the 10 supported intents (with follow-up resolution).
  static KiboIntent classifyIntent(
    String text, {
    List<KiboChatMessage> history = const [],
  }) {
    final lowered = text.toLowerCase().trim();

    // 3. Protein, carbohydrate, and fat questions
    if (_containsAny(lowered, const [
      'protein',
      'karbonhidrat',
      'karb',
      'carb',
      'carbs',
      'yağ',
      'yag',
      'fat',
      'makro',
      'macro',
      'macros',
    ])) {
      return KiboIntent.macros;
    }

    // 4. Water consumption
    if (_containsAny(lowered, const [
      'su ',
      'suyu',
      'suyum',
      'su iç',
      'su ic',
      'hidrasyon',
      'water',
      'hydration',
      'drink',
      'drank',
      'ml',
      'litre',
      'liter',
    ]) || lowered == 'su' || lowered == 'su?') {
      return KiboIntent.water;
    }

    // 5. Daily activity and walking
    if (_containsAny(lowered, const [
      'yürüdüm',
      'yurudum',
      'yürüyüş',
      'yuruyus',
      'adım',
      'adim',
      'aktivite',
      'hareket',
      'walk',
      'walked',
      'walking',
      'steps',
      'step count',
      'activity',
      'activities',
    ])) {
      return KiboIntent.activity;
    }

    // 6. Workout summary
    if (_containsAny(lowered, const [
      'antrenman',
      'egzersiz',
      'workout',
      'workouts',
      'gym',
      'set ',
      'sets',
      'ağırlık çalış',
      'training',
      'bench',
      'squat',
      'deadlift',
      'rekor',
      'personal record',
    ])) {
      return KiboIntent.workout;
    }

    // 7. Weight trend
    if (_containsAny(lowered, const [
      'kilo',
      'kilom',
      'tartı',
      'tarti',
      'weight',
      'weigh',
      'scale',
      'trend',
    ])) {
      return KiboIntent.weightTrend;
    }

    // 8. Calorie target explanation
    if (_containsAny(lowered, const [
      'kalori hedef',
      'hedefim',
      'hedef kalori',
      'calorie target',
      'daily target',
      'calorie goal',
      'tdee',
      'bmr',
      'enerji tahmini',
      'energy estimate',
      'kalori öneri',
      'calorie recommendation',
    ])) {
      return KiboIntent.calorieTarget;
    }

    // 2. Daily nutrition summary
    if (_containsAny(lowered, const [
      'beslenme',
      'öğün',
      'ogun',
      'yedim',
      'kalori',
      'nutrition',
      'meal',
      'meals',
      'calorie',
      'calories',
      'food',
      'eat',
      'ate',
      'özet',
      'ozet',
      'summary',
      'summarize',
      'how am i doing',
      'bugün nasıl',
      'bugun nasil',
    ])) {
      return KiboIntent.nutritionSummary;
    }

    // 9. General fitness questions
    if (_containsAny(lowered, const [
      'kas',
      'kardiyo',
      'uyku',
      'toparlanma',
      'dinlenme',
      'esneme',
      'ısınma',
      'isinma',
      'fitness',
      'muscle',
      'cardio',
      'recovery',
      'sleep',
      'stretch',
      'warm up',
      'warmup',
      'progressive overload',
      'rest day',
      'metabolism',
      'metabolizma',
    ])) {
      return KiboIntent.generalFitness;
    }

    // 1. Greeting and general conversation
    if (_containsAny(lowered, const [
          'merhaba',
          'selam',
          'hello',
          'günaydın',
          'gunaydin',
          'iyi akşamlar',
          'iyi aksamlar',
          'nasılsın',
          'nasilsin',
          'teşekkür',
          'tesekkur',
          'sağ ol',
          'sag ol',
          'thanks',
          'thank you',
          'how are you',
          'who are you',
          'sen kimsin',
        ]) ||
        RegExp(r'\b(hi|hey)\b').hasMatch(lowered)) {
      return KiboIntent.greeting;
    }

    // Conversational follow-up: inherit the last meaningful assistant intent
    if (_isFollowUpQuery(lowered) && history.isNotEmpty) {
      for (final msg in history.reversed) {
        if (msg.isAssistant &&
            msg.intent != null &&
            msg.intent != KiboIntent.outOfScope &&
            msg.intent != KiboIntent.safetyRefusal &&
            msg.intent != KiboIntent.greeting) {
          return msg.intent!;
        }
      }
    }

    // 10. Questions unrelated to CALORI
    return KiboIntent.outOfScope;
  }

  static bool _containsAny(String text, List<String> keywords) {
    for (final keyword in keywords) {
      if (text.contains(keyword)) {
        return true;
      }
    }
    return false;
  }

  String _buildResponse({
    required KiboIntent intent,
    required String userMessage,
    required KiboUserContextSnapshot context,
    required bool isTr,
    required bool isFollowUp,
  }) {
    switch (intent) {
      case KiboIntent.greeting:
        return _replyGreeting(context, isTr: isTr);
      case KiboIntent.nutritionSummary:
        return _replyNutritionSummary(context, isTr: isTr, isFollowUp: isFollowUp);
      case KiboIntent.macros:
        return _replyMacros(userMessage, context, isTr: isTr, isFollowUp: isFollowUp);
      case KiboIntent.water:
        return _replyWater(context, isTr: isTr, isFollowUp: isFollowUp);
      case KiboIntent.activity:
        return _replyActivity(context, isTr: isTr, isFollowUp: isFollowUp);
      case KiboIntent.workout:
        return _replyWorkout(context, isTr: isTr, isFollowUp: isFollowUp);
      case KiboIntent.weightTrend:
        return _replyWeightTrend(context, isTr: isTr, isFollowUp: isFollowUp);
      case KiboIntent.calorieTarget:
        return _replyCalorieTarget(context, isTr: isTr, isFollowUp: isFollowUp);
      case KiboIntent.generalFitness:
        return _replyGeneralFitness(userMessage, isTr: isTr);
      case KiboIntent.outOfScope:
        return _replyOutOfScope(isTr: isTr);
      case KiboIntent.safetyRefusal:
        return isTr
            ? 'Bu konuda yardımcı olamıyorum; ama CALORI verilerini birlikte inceleyebiliriz.'
            : 'I cannot help with that request, though we can review your CALORI logs together.';
    }
  }

  String _replyGreeting(KiboUserContextSnapshot ctx, {required bool isTr}) {
    if (isTr) {
      final modeNote = ctx.isOfflineDevelopmentMode
          ? ' (Çevrimdışı geliştirme modunda yerel olarak çalışıyorum.)'
          : '';
      return 'Merhaba! Ben Kibo, CALORI\'deki beslenme ve fitness arkadaşın.$modeNote\n'
          'Bugünkü onaylı beslenme özetin, protein/makroların, su tüketimin, aktivitelerin, '
          'antrenmanların veya kilo trendin hakkında istediğini sorabilirsin. Nereden başlayalım?';
    }
    final modeNote = ctx.isOfflineDevelopmentMode
        ? ' (Running locally in offline Development Mode.)'
        : '';
    return 'Hi there! I\'m Kibo, your CALORI nutrition and fitness companion.$modeNote\n'
        'Ask me about your confirmed meals, macros, water intake, daily activity, workouts, '
        'weight trend, or calorie target. What would you like to check first?';
  }

  String _replyNutritionSummary(
    KiboUserContextSnapshot ctx, {
    required bool isTr,
    required bool isFollowUp,
  }) {
    if (isTr) {
      final parts = <String>[];
      if (ctx.hasConfirmedMeals) {
        final kcal = ctx.confirmedCaloriesKcal!.toStringAsFixed(0);
        final protein = (ctx.confirmedProteinGrams ?? 0).toStringAsFixed(1);
        final carbs = (ctx.confirmedCarbsGrams ?? 0).toStringAsFixed(1);
        final fat = (ctx.confirmedFatGrams ?? 0).toStringAsFixed(1);
        parts.add(
          'Bugün onaylı ${ctx.confirmedMealsCount} öğün kaydın var: toplam $kcal kcal '
          '(${protein}g protein, ${carbs}g karbonhidrat, ${fat}g yağ).',
        );
        if (ctx.calorieTargetKcal != null) {
          final target = ctx.calorieTargetKcal!.toStringAsFixed(0);
          final diff = ctx.calorieTargetKcal! - ctx.confirmedCaloriesKcal!;
          if (diff >= 0) {
            parts.add(
              'Mevcut kalori hedefin $target kcal; hedefine ${diff.toStringAsFixed(0)} kcal kaldı.',
            );
          } else {
            parts.add(
              'Mevcut kalori hedefin $target kcal; bugün hedefin ${(-diff).toStringAsFixed(0)} kcal üzerindesin—hiç sorun değil, düzenli kayıt tutman çok değerli!',
            );
          }
        } else {
          parts.add('Şu anda tanımlı bir günlük kalori hedefin görünmüyor.');
        }
      } else {
        parts.add(
          'Bugün için henüz onaylı öğün kaydın bulunmuyor. Öğünlerini kaydettiğinde günlük kalori ve makro özetini burada gösterebilirim.',
        );
      }

      if (ctx.hasUnconfirmedAiDraft) {
        parts.add(
          'Not: İnceleme bekleyen onaylanmamış bir yapay zeka fotoğraf taslağın var; yalnızca senin onayladığın öğünler toplama dahil edilir.',
        );
      }
      if (isFollowUp && ctx.hasWaterLogged) {
        parts.add(
          'Ek olarak bugün ${ctx.waterIntakeMl} ml su kaydın bulunuyor.',
        );
      }
      return parts.join(' ');
    }

    final parts = <String>[];
    if (ctx.hasConfirmedMeals) {
      final kcal = ctx.confirmedCaloriesKcal!.toStringAsFixed(0);
      final protein = (ctx.confirmedProteinGrams ?? 0).toStringAsFixed(1);
      final carbs = (ctx.confirmedCarbsGrams ?? 0).toStringAsFixed(1);
      final fat = (ctx.confirmedFatGrams ?? 0).toStringAsFixed(1);
      parts.add(
        'Today you have ${ctx.confirmedMealsCount} confirmed meal item(s): $kcal kcal '
        '(${protein}g protein, ${carbs}g carbs, ${fat}g fat).',
      );
      if (ctx.calorieTargetKcal != null) {
        final target = ctx.calorieTargetKcal!.toStringAsFixed(0);
        final diff = ctx.calorieTargetKcal! - ctx.confirmedCaloriesKcal!;
        if (diff >= 0) {
          parts.add(
            'Against your $target kcal target, you have ${diff.toStringAsFixed(0)} kcal remaining.',
          );
        } else {
          parts.add(
            'Against your $target kcal target, you are ${(-diff).toStringAsFixed(0)} kcal above it—no worries at all, consistent tracking is what matters most.',
          );
        }
      } else {
        parts.add('You do not have a daily calorie target configured yet.');
      }
    } else {
      parts.add(
        'There are no confirmed meals logged for today yet. Once you confirm a meal, I can summarize your calories and macros here.',
      );
    }

    if (ctx.hasUnconfirmedAiDraft) {
      parts.add(
        'Note: You have an unconfirmed AI photo draft pending review; unconfirmed drafts are excluded from totals until you confirm them.',
      );
    }
    if (isFollowUp && ctx.hasWaterLogged) {
      parts.add('You have also logged ${ctx.waterIntakeMl} ml of water today.');
    }
    return parts.join(' ');
  }

  String _replyMacros(
    String userMessage,
    KiboUserContextSnapshot ctx, {
    required bool isTr,
    required bool isFollowUp,
  }) {
    final lowered = userMessage.toLowerCase();
    final askingProtein = lowered.contains('protein');
    final askingCarbs = lowered.contains('karb') || lowered.contains('carb');
    final askingFat = lowered.contains('yağ') ||
        lowered.contains('yag') ||
        lowered.contains('fat');

    if (isTr) {
      if (!ctx.hasConfirmedMeals) {
        final draftNote = ctx.hasUnconfirmedAiDraft
            ? ' Onaylanmamış fotoğraf taslakları toplama dahil edilmez.'
            : '';
        return 'Bugün için henüz onaylı makro verisi bulunmuyor.$draftNote '
            'Öğünlerini onayladığında protein, karbonhidrat ve yağ toplamlarını burada takip edebiliriz.';
      }
      final p = (ctx.confirmedProteinGrams ?? 0).toStringAsFixed(1);
      final c = (ctx.confirmedCarbsGrams ?? 0).toStringAsFixed(1);
      final f = (ctx.confirmedFatGrams ?? 0).toStringAsFixed(1);
      final parts = <String>[];

      if (askingProtein && !askingCarbs && !askingFat) {
        parts.add('Bugün onaylı kayıtlarına göre ${p}g protein aldın.');
        if (ctx.proteinTargetGrams != null) {
          final target = ctx.proteinTargetGrams!.toStringAsFixed(0);
          final remaining = ctx.proteinTargetGrams! - (ctx.confirmedProteinGrams ?? 0);
          if (remaining > 0) {
            parts.add(
              'Protein hedefin ${target}g; hedefine ${remaining.toStringAsFixed(1)}g kaldı.',
            );
          } else {
            parts.add(
              '${target}g protein hedefine ulaştın—harika istikrar!',
            );
          }
        } else {
          parts.add('Şu anda tanımlı bir protein hedefin görünmüyor.');
        }
        if (isFollowUp) {
          parts.add('Diğer onaylı makroların: ${c}g karbonhidrat ve ${f}g yağ.');
        }
      } else if (askingCarbs && !askingProtein && !askingFat) {
        parts.add(
          'Bugünkü onaylı karbonhidrat alımın ${c}g (protein: ${p}g, yağ: ${f}g).',
        );
      } else if (askingFat && !askingProtein && !askingCarbs) {
        parts.add(
          'Bugünkü onaylı yağ alımın ${f}g (protein: ${p}g, karbonhidrat: ${c}g).',
        );
      } else {
        parts.add(
          'Bugünkü onaylı makro toplamların: ${p}g protein, ${c}g karbonhidrat ve ${f}g yağ.',
        );
        if (ctx.proteinTargetGrams != null) {
          final remaining = ctx.proteinTargetGrams! - (ctx.confirmedProteinGrams ?? 0);
          parts.add(
            remaining > 0
                ? 'Protein hedefine (${ctx.proteinTargetGrams!.toStringAsFixed(0)}g) ${remaining.toStringAsFixed(1)}g kaldı.'
                : 'Protein hedefine (${ctx.proteinTargetGrams!.toStringAsFixed(0)}g) ulaştın!',
          );
        }
      }
      if (ctx.hasUnconfirmedAiDraft) {
        parts.add('Onaylanmamış taslaklar bu toplamlara dahil edilmedi.');
      }
      return parts.join(' ');
    }

    if (!ctx.hasConfirmedMeals) {
      final draftNote = ctx.hasUnconfirmedAiDraft
          ? ' Unconfirmed AI drafts are excluded from totals.'
          : '';
      return 'No confirmed macro data is available for today yet.$draftNote '
          'Once you confirm meals, I can break down your protein, carbs, and fat.';
    }
    final p = (ctx.confirmedProteinGrams ?? 0).toStringAsFixed(1);
    final c = (ctx.confirmedCarbsGrams ?? 0).toStringAsFixed(1);
    final f = (ctx.confirmedFatGrams ?? 0).toStringAsFixed(1);
    final parts = <String>[];

    if (askingProtein && !askingCarbs && !askingFat) {
      parts.add('Based on your confirmed meals today, you have logged ${p}g of protein.');
      if (ctx.proteinTargetGrams != null) {
        final target = ctx.proteinTargetGrams!.toStringAsFixed(0);
        final remaining = ctx.proteinTargetGrams! - (ctx.confirmedProteinGrams ?? 0);
        if (remaining > 0) {
          parts.add(
            'Against your ${target}g protein target, ${remaining.toStringAsFixed(1)}g remains.',
          );
        } else {
          parts.add('You have reached your ${target}g protein target—great consistency!');
        }
      } else {
        parts.add('No protein target is currently configured.');
      }
      if (isFollowUp) {
        parts.add('Your other confirmed macros today are ${c}g carbs and ${f}g fat.');
      }
    } else if (askingCarbs && !askingProtein && !askingFat) {
      parts.add('Your confirmed carbs today are ${c}g (protein: ${p}g, fat: ${f}g).');
    } else if (askingFat && !askingProtein && !askingCarbs) {
      parts.add('Your confirmed fat intake today is ${f}g (protein: ${p}g, carbs: ${c}g).');
    } else {
      parts.add('Your confirmed macros today: ${p}g protein, ${c}g carbs, and ${f}g fat.');
      if (ctx.proteinTargetGrams != null) {
        final remaining = ctx.proteinTargetGrams! - (ctx.confirmedProteinGrams ?? 0);
        parts.add(
          remaining > 0
              ? 'You have ${remaining.toStringAsFixed(1)}g left toward your ${ctx.proteinTargetGrams!.toStringAsFixed(0)}g protein target.'
              : 'You have met your ${ctx.proteinTargetGrams!.toStringAsFixed(0)}g protein target!',
        );
      }
    }
    if (ctx.hasUnconfirmedAiDraft) {
      parts.add('Unconfirmed photo drafts are excluded from these totals.');
    }
    return parts.join(' ');
  }

  String _replyWater(
    KiboUserContextSnapshot ctx, {
    required bool isTr,
    required bool isFollowUp,
  }) {
    if (isTr) {
      if (ctx.hasWaterLogged) {
        final ml = ctx.waterIntakeMl!;
        final liters = (ml / 1000.0).toStringAsFixed(2);
        final extra = isFollowUp
            ? ' Gün içine yayılmış küçük yudumlar hidrasyonunu dengede tutmaya yardımcı olur.'
            : '';
        return 'Bugün kayıtlı su tüketimin $ml ml ($liters L).$extra';
      }
      return 'Bugün için henüz su tüketimi kaydın bulunmuyor. Beslenme ekranından su eklediğinde burada birlikte takip edebiliriz.';
    }
    if (ctx.hasWaterLogged) {
      final ml = ctx.waterIntakeMl!;
      final liters = (ml / 1000.0).toStringAsFixed(2);
      final extra = isFollowUp
          ? ' Spreading small sips across the day is an easy way to stay hydrated.'
          : '';
      return 'You have logged $ml ml ($liters L) of water today.$extra';
    }
    return 'No water intake is logged for today yet. Log water in the Nutrition tab anytime and I can track it with you.';
  }

  String _replyActivity(
    KiboUserContextSnapshot ctx, {
    required bool isTr,
    required bool isFollowUp,
  }) {
    if (isTr) {
      if (ctx.hasTodayActivity) {
        final parts = <String>[
          'Bugün kayıtlı ${ctx.todayActivitiesCount} aktiviten var: toplam ${ctx.todayActivityMinutes} dakika.',
        ];
        if ((ctx.todayWalkingMinutes ?? 0) > 0) {
          parts.add('Bunun ${ctx.todayWalkingMinutes} dakikası yürüyüş.');
        }
        if ((ctx.todayCardioMinutes ?? 0) > 0) {
          parts.add('Kardiyo: ${ctx.todayCardioMinutes} dk.');
        }
        if ((ctx.todayResistanceMinutes ?? 0) > 0) {
          parts.add('Direnç egzersizi: ${ctx.todayResistanceMinutes} dk.');
        }
        if ((ctx.todaySportMinutes ?? 0) > 0) {
          parts.add('Spor: ${ctx.todaySportMinutes} dk.');
        }
        if (isFollowUp && ctx.todayActivityLabels.isNotEmpty) {
          parts.add('Kayıtlı aktiviteler: ${ctx.todayActivityLabels.join(', ')}.');
        }
        return parts.join(' ');
      }
      return 'Bugün için kayıtlı aktivite veya yürüyüş verisi bulunmuyor. '
          'Kayıt olmaması hareketsiz olduğun ya da dinlendiğin anlamına gelmez—sadece henüz veri girilmemiş. '
          'Aktivite ekranından yürüyüş veya hareket eklediğinde özetleyebilirim.';
    }

    if (ctx.hasTodayActivity) {
      final parts = <String>[
        'You have ${ctx.todayActivitiesCount} logged activity entry(ies) today totaling ${ctx.todayActivityMinutes} minutes.',
      ];
      if ((ctx.todayWalkingMinutes ?? 0) > 0) {
        parts.add('Walking: ${ctx.todayWalkingMinutes} min.');
      }
      if ((ctx.todayCardioMinutes ?? 0) > 0) {
        parts.add('Cardio: ${ctx.todayCardioMinutes} min.');
      }
      if ((ctx.todayResistanceMinutes ?? 0) > 0) {
        parts.add('Resistance: ${ctx.todayResistanceMinutes} min.');
      }
      if ((ctx.todaySportMinutes ?? 0) > 0) {
        parts.add('Sport: ${ctx.todaySportMinutes} min.');
      }
      if (isFollowUp && ctx.todayActivityLabels.isNotEmpty) {
        parts.add('Logged activities: ${ctx.todayActivityLabels.join(', ')}.');
      }
      return parts.join(' ');
    }
    return 'No daily activity or walking records are available for today yet. '
        'Missing records do not mean zero activity or a rest day—data simply has not been logged yet. '
        'Add an activity anytime and I will summarize it for you.';
  }

  String _replyWorkout(
    KiboUserContextSnapshot ctx, {
    required bool isTr,
    required bool isFollowUp,
  }) {
    if (isTr) {
      final parts = <String>[];
      if (ctx.todayWorkoutSessionsCount > 0) {
        parts.add(
          'Bugün ${ctx.todayWorkoutSessionsCount} tamamlanmış antrenmanın var: '
          '${ctx.todayWorkoutCompletedSets} tamamlanan set ve '
          '${ctx.todayWorkoutVolumeKg.toStringAsFixed(0)} kg toplam hacim—harika emek!',
        );
      } else if (ctx.hasActiveWorkout) {
        parts.add('Şu anda devam eden aktif bir antrenmanın var—tamamladığında özetini çıkarabilirim!');
      } else {
        parts.add('Bugün için tamamlanmış bir antrenman kaydın görünmüyor.');
      }

      if (ctx.weeklyWorkoutSessionsCount > 0) {
        parts.add(
          'Bu hafta toplam ${ctx.weeklyWorkoutSessionsCount} tamamlanmış antrenman '
          '(${ctx.weeklyWorkoutCompletedSets} set, ${ctx.weeklyWorkoutVolumeKg.toStringAsFixed(0)} kg hacim) kaydettin.',
        );
      } else {
        parts.add('Bu hafta henüz tamamlanmış antrenman kaydın yok.');
      }
      if (isFollowUp && ctx.personalRecordsCount > 0) {
        parts.add(
          'Ayrıca kayıtlı ${ctx.personalRecordsCount} egzersiz kişisel rekorun bulunuyor.',
        );
      }
      return parts.join(' ');
    }

    final parts = <String>[];
    if (ctx.todayWorkoutSessionsCount > 0) {
      parts.add(
        'You completed ${ctx.todayWorkoutSessionsCount} workout session(s) today: '
        '${ctx.todayWorkoutCompletedSets} completed sets and '
        '${ctx.todayWorkoutVolumeKg.toStringAsFixed(0)} kg total volume—solid effort!',
      );
    } else if (ctx.hasActiveWorkout) {
      parts.add('You have an active workout in progress right now—finish it whenever you\'re ready and I\'ll summarize it!');
    } else {
      parts.add('No completed workout is recorded for today yet.');
    }

    if (ctx.weeklyWorkoutSessionsCount > 0) {
      parts.add(
        'This week you have ${ctx.weeklyWorkoutSessionsCount} completed session(s) '
        '(${ctx.weeklyWorkoutCompletedSets} sets, ${ctx.weeklyWorkoutVolumeKg.toStringAsFixed(0)} kg volume).',
      );
    } else {
      parts.add('No completed workouts are recorded this week yet.');
    }
    if (isFollowUp && ctx.personalRecordsCount > 0) {
      parts.add(
        'You also have ${ctx.personalRecordsCount} recorded exercise personal record(s).',
      );
    }
    return parts.join(' ');
  }

  String _replyWeightTrend(
    KiboUserContextSnapshot ctx, {
    required bool isTr,
    required bool isFollowUp,
  }) {
    if (isTr) {
      if (ctx.latestWeightKg == null) {
        return 'Henüz kayıtlı kilo ölçümün bulunmuyor. Analitik ekranından ölçüm eklediğinde trendini birlikte değerlendirebiliriz.';
      }
      final parts = <String>[
        'En son kayıtlı kilon ${ctx.latestWeightKg!.toStringAsFixed(1)} kg.',
      ];
      if (ctx.hasSufficientWeightTrend && ctx.weeklyAverageWeightKg != null) {
        parts.add(
          'Haftalık yumuşatılmış ortalaman ${ctx.weeklyAverageWeightKg!.toStringAsFixed(1)} kg '
          '(${ctx.weightMeasurementsCount} ölçüm).',
        );
        if (ctx.weightPeriodChangeKg != null) {
          final sign = ctx.weightPeriodChangeKg! > 0 ? '+' : '';
          parts.add(
            'Dönem değişimi: $sign${ctx.weightPeriodChangeKg!.toStringAsFixed(1)} kg.',
          );
        }
      } else {
        parts.add(
          'Güvenilir bir kilo trendi için en az 3 ölçüm gerekir; günlük tartı dalgalanmaları hidrasyon ve öğün zamanlamasına bağlı olarak tamamen normaldir.',
        );
      }
      if (isFollowUp && ctx.targetWeightKg != null) {
        parts.add(
          'Hedef kilon ${ctx.targetWeightKg!.toStringAsFixed(1)} kg olarak kayıtlı.',
        );
      }
      return parts.join(' ');
    }

    if (ctx.latestWeightKg == null) {
      return 'No weight measurements are logged yet. Add weight check-ins in the Analytics tab and we can look at your trend together.';
    }
    final parts = <String>[
      'Your latest logged weight is ${ctx.latestWeightKg!.toStringAsFixed(1)} kg.',
    ];
    if (ctx.hasSufficientWeightTrend && ctx.weeklyAverageWeightKg != null) {
      parts.add(
        'Your smoothed weekly average is ${ctx.weeklyAverageWeightKg!.toStringAsFixed(1)} kg '
        'across ${ctx.weightMeasurementsCount} check-ins.',
      );
      if (ctx.weightPeriodChangeKg != null) {
        final sign = ctx.weightPeriodChangeKg! > 0 ? '+' : '';
        parts.add(
          'Period change: $sign${ctx.weightPeriodChangeKg!.toStringAsFixed(1)} kg.',
        );
      }
    } else {
      parts.add(
        'At least 3 measurements are needed for a reliable smoothed trend; daily scale fluctuations from hydration and meal timing are completely normal.',
      );
    }
    if (isFollowUp && ctx.targetWeightKg != null) {
      parts.add(
        'Your saved target weight is ${ctx.targetWeightKg!.toStringAsFixed(1)} kg.',
      );
    }
    return parts.join(' ');
  }

  String _replyCalorieTarget(
    KiboUserContextSnapshot ctx, {
    required bool isTr,
    required bool isFollowUp,
  }) {
    if (isTr) {
      final parts = <String>[];
      if (ctx.calorieTargetKcal != null) {
        parts.add(
          'Mevcut onaylı günlük kalori hedefin ${ctx.calorieTargetKcal!.toStringAsFixed(0)} kcal.',
        );
      } else {
        parts.add(
          'Şu anda kayıtlı bir günlük kalori hedefin bulunmuyor.',
        );
      }
      if (ctx.energyEstimateKcal != null) {
        parts.add(
          'Mevcut sistem enerji harcama tahmini yaklaşık ${ctx.energyEstimateKcal!.toStringAsFixed(0)} kcal/gün '
          '(bu bir tahmindir, doğrudan metabolik ölçüm değildir).',
        );
      }
      if (ctx.hasPendingCalorieRecommendation &&
          ctx.proposedCalorieTargetKcal != null) {
        parts.add(
          'Analitik ekranında onayını bekleyen ${ctx.proposedCalorieTargetKcal!.toStringAsFixed(0)} kcal önerisi bulunuyor.',
        );
      }
      if (isFollowUp || ctx.calorieTargetKcal == null) {
        parts.add(
          'CALORI hedeflerini yalnızca senin belirlediğin veya onayladığın değerlerle günceller; ben kendi başıma yeni bir kalori hedefi hesaplamam.',
        );
      }
      return parts.join(' ');
    }

    final parts = <String>[];
    if (ctx.calorieTargetKcal != null) {
      parts.add(
        'Your current confirmed daily calorie target is ${ctx.calorieTargetKcal!.toStringAsFixed(0)} kcal.',
      );
    } else {
      parts.add('You do not have a confirmed daily calorie target set right now.');
    }
    if (ctx.energyEstimateKcal != null) {
      parts.add(
        'Your current system energy expenditure estimate is around ${ctx.energyEstimateKcal!.toStringAsFixed(0)} kcal/day '
        '(this is an estimate, not a direct metabolic measurement).',
      );
    }
    if (ctx.hasPendingCalorieRecommendation &&
        ctx.proposedCalorieTargetKcal != null) {
      parts.add(
        'There is a pending ${ctx.proposedCalorieTargetKcal!.toStringAsFixed(0)} kcal recommendation awaiting your review in Analytics.',
      );
    }
    if (isFollowUp || ctx.calorieTargetKcal == null) {
      parts.add(
        'CALORI only changes targets when you explicitly set or approve them—I never calculate or modify calorie targets independently.',
      );
    }
    return parts.join(' ');
  }

  String _replyGeneralFitness(String userMessage, {required bool isTr}) {
    final lowered = userMessage.toLowerCase();
    if (isTr) {
      if (lowered.contains('uyku') || lowered.contains('dinlenme') || lowered.contains('toparlanma')) {
        return 'Genel bilgi olarak, kaliteli uyku ve düzenli dinlenme günleri kas toparlanması, '
            'performans ve iştah dengesi için çok önemlidir. '
            'Kişisel sağlık konularında lütfen bir sağlık uzmanına danış.';
      }
      return 'Genel bilgilendirme olarak, sürdürülebilir fitness gelişimi düzenli direnç antrenmanı, '
          'kademeli yüklenme, yeterli protein/hidrasyon ve kaliteli uykuyla desteklenir. '
          'Ben doktor ya da diyetisyen değilim; kişisel sağlık veya sakatlık durumları için bir uzmana danışmanı öneririm.';
    }
    if (lowered.contains('sleep') || lowered.contains('recovery') || lowered.contains('rest')) {
      return 'As general educational info, quality sleep and planned rest days play a big role in '
          'muscle recovery, training performance, and steady energy. '
          'For personal health concerns, please consult a qualified healthcare professional.';
    }
    return 'As general educational info, sustainable fitness progress is built on consistent resistance training, '
        'gradual progression, steady hydration/nutrition habits, and good sleep. '
        'I\'m not a doctor or dietitian, so please consult a qualified professional for personalized medical advice.';
  }

  String _replyOutOfScope({required bool isTr}) {
    if (isTr) {
      return 'Bu konu CALORI\'nin beslenme ve fitness kapsamının dışında kalıyor. '
          'Ama bugünkü öğünlerin, protein/makroların, su tüketimin, yürüyüş/aktivitelerin, '
          'antrenmanların veya kilo trendin hakkında her zaman sorabilirsin!';
    }
    return 'That topic is outside CALORI\'s nutrition and fitness focus. '
        'Feel free to ask me about your confirmed meals, macros, water intake, daily activities, '
        'workouts, weight trend, or calorie target!';
  }

  (KiboAnimationState, KiboFacialExpression) _animationForIntent(
    KiboIntent intent,
    KiboUserContextSnapshot ctx,
  ) {
    switch (intent) {
      case KiboIntent.greeting:
        return (KiboAnimationState.happy, KiboFacialExpression.cheerful);
      case KiboIntent.nutritionSummary:
      case KiboIntent.macros:
      case KiboIntent.water:
        return ctx.hasConfirmedMeals || ctx.hasWaterLogged
            ? (KiboAnimationState.happy, KiboFacialExpression.cheerful)
            : (KiboAnimationState.encouraging, KiboFacialExpression.motivating);
      case KiboIntent.activity:
      case KiboIntent.workout:
        return (KiboAnimationState.workout, KiboFacialExpression.focused);
      case KiboIntent.weightTrend:
      case KiboIntent.calorieTarget:
        return (KiboAnimationState.thinking, KiboFacialExpression.curious);
      case KiboIntent.generalFitness:
        return (KiboAnimationState.encouraging, KiboFacialExpression.motivating);
      case KiboIntent.outOfScope:
      case KiboIntent.safetyRefusal:
        return (KiboAnimationState.resting, KiboFacialExpression.calm);
    }
  }
}
