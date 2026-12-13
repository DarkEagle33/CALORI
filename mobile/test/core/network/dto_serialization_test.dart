import 'package:flutter_test/flutter_test.dart';
import 'package:calori_mobile/core/network/dto/dto.dart';
import 'package:calori_mobile/features/analytics/domain/analytics_models.dart';
import 'package:calori_mobile/features/nutrition/domain/nutrition_models.dart';
import 'package:calori_mobile/features/onboarding/domain/onboarding_models.dart';
import 'package:calori_mobile/features/workout/domain/workout_models.dart';

void main() {
  group('Core DTO Serialization & Domain Mapping Tests', () {
    // -------------------------------------------------------------------------
    // User Profile, Goal, Measurements & Settings DTOs
    // -------------------------------------------------------------------------
    test('UserProfileDto parses FastAPI JSON and round-trips to Domain', () {
      final json = <String, dynamic>{
        'id': 'usr_123',
        'email': 'sarah@example.com',
        'display_name': 'Sarah Connor',
        'birth_year': 1990,
        'biological_sex': 'female',
        'preferred_language': 'en',
        'preferred_theme_palette': 'amber_warm',
        'preferred_theme_mode': 'light',
        'latest_measurement': {
          'id': 'meas_1',
          'height_cm': 168.0,
          'weight_kg': 62.5,
          'measured_at': '2026-04-01T10:00:00Z',
        },
      };

      final dto = UserProfileDto.fromJson(json);
      expect(dto.displayName, 'Sarah Connor');
      expect(dto.birthYear, 1990);
      expect(dto.biologicalSex, 'female');
      expect(dto.latestMeasurement?.heightCm, 168.0);
      expect(dto.latestMeasurement?.weightKg, 62.5);

      final domain = dto.toDomain();
      expect(domain.displayName, 'Sarah Connor');
      expect(domain.birthYear, 1990);
      expect(domain.biologicalSex, BiologicalSex.female);
      expect(domain.heightCm, 168.0);

      final backToDto = UserProfileDto.fromDomain(
        id: 'usr_123',
        profile: domain,
        email: 'sarah@example.com',
      );
      expect(backToDto.toJson()['display_name'], 'Sarah Connor');
      expect(backToDto.toJson()['biological_sex'], 'female');
    });

    test('FitnessGoalDto parses FastAPI goal payload with nullable target weight and dates', () {
      final json = <String, dynamic>{
        'id': 'goal_1',
        'user_id': 'usr_123',
        'primary_goal': 'lose_weight',
        'activity_level': 'moderately_active',
        'goal_pace': 'steady',
        'target_weight_kg': 65.0,
        'target_date': '2026-08-01',
        'daily_calorie_target_kcal': 1850,
        'daily_protein_target_grams': 130,
      };

      final dto = FitnessGoalDto.fromJson(json);
      expect(dto.primaryGoal, 'lose_weight');
      expect(dto.targetWeightKg, 65.0);
      expect(dto.dailyCalorieTargetKcal, 1850);

      final domain = dto.toDomain();
      expect(domain.primaryGoal, FitnessGoalType.loseWeight);
      expect(domain.targetWeightKg, 65.0);
      expect(domain.preferredPace, GoalPace.steady);

      final serialized = FitnessGoalDto.fromDomain(
        preferences: domain,
        activityLevel: ActivityLevel.moderatelyActive,
      ).toJson();
      expect(serialized['primary_goal'], 'lose_weight');
      expect(serialized['target_weight_kg'], 65.0);
    });

    test('FitnessGoalDto safely parses null activity_level for new users without fabricating default', () {
      final json = <String, dynamic>{
        'id': 'goal_2',
        'user_id': 'usr_456',
        'primary_goal': 'build_muscle',
        'activity_level': null,
        'goal_pace': 'gradual',
      };

      final dto = FitnessGoalDto.fromJson(json);
      expect(dto.primaryGoal, 'build_muscle');
      expect(dto.activityLevel, isNull);
      expect(dto.toJson().containsKey('activity_level'), isFalse);

      final fromDomainNull = FitnessGoalDto.fromDomain(
        preferences: dto.toDomain(),
        activityLevel: null,
      );
      expect(fromDomainNull.activityLevel, isNull);
      expect(fromDomainNull.toJson().containsKey('activity_level'), isFalse);
    });

    test('UserSettingsDto parses preferences JSON and preserves defaults', () {
      final json = <String, dynamic>{
        'user_id': 'usr_123',
        'theme_palette': 'sage_green',
        'theme_mode': 'light',
        'language_code': 'tr',
        'kibo_prompt_style': 'direct',
        'workout_rest_timer_sound_enabled': true,
        'hydration_reminders_enabled': true,
        'ai_provider_mode': 'gemini_flash',
      };

      final dto = UserSettingsDto.fromJson(json);
      expect(dto.themePalette, 'sage_green');
      expect(dto.languageCode, 'tr');
      expect(dto.kiboPromptStyle, 'direct');
      expect(dto.aiProviderMode, 'gemini_flash');
    });

    // -------------------------------------------------------------------------
    // Nutrition DTOs
    // -------------------------------------------------------------------------
    test('FoodCatalogItemDto and MealEntryDto round-trip to domain', () {
      final foodJson = <String, dynamic>{
        'id': 'food_chicken',
        'name_en': 'Grilled Chicken Breast',
        'name_tr': 'Izgara Tavuk Göğsü',
        'category': 'poultry',
        'default_portion_grams': 100.0,
        'calories_per_100g': 165.0,
        'protein_per_100g': 31.0,
        'carbs_per_100g': 0.0,
        'fat_per_100g': 3.6,
        'is_verified': true,
      };

      final foodDto = FoodCatalogItemDto.fromJson(foodJson);
      expect(foodDto.caloriesPer100g, 165.0);
      final foodDomain = foodDto.toDomain();
      expect(foodDomain.nameEn, 'Grilled Chicken Breast');
      expect(foodDomain.nutritionPer100g.proteinGrams, 31.0);

      final entryJson = <String, dynamic>{
        'id': 'entry_1',
        'nutrition_day_id': 'nd_1',
        'user_id': 'usr_123',
        'meal_type': 'lunch',
        'source': 'catalog',
        'food_catalog_item_id': 'food_chicken',
        'food_name_en_snapshot': 'Grilled Chicken Breast',
        'food_name_tr_snapshot': 'Izgara Tavuk Göğsü',
        'portion_grams': 200.0,
        'calories_kcal_snapshot': 330.0,
        'protein_grams_snapshot': 62.0,
        'carbs_grams_snapshot': 0.0,
        'fat_grams_snapshot': 7.2,
        'logged_at': '2026-04-06T12:30:00Z',
      };

      final entryDto = MealEntryDto.fromJson(entryJson);
      expect(entryDto.portionGrams, 200.0);
      expect(entryDto.caloriesKcalSnapshot, 330.0);

      final entryDomain = entryDto.toDomain(foodDomain);
      expect(entryDomain.portionGrams, 200.0);
      expect(entryDomain.category, MealCategory.lunch);
      expect(entryDomain.food.nameEn, 'Grilled Chicken Breast');
    });

    test('DailyNutritionSummaryDto parses aggregate day response', () {
      final summaryJson = <String, dynamic>{
        'log_date': '2026-04-06',
        'total_calories_kcal': 1850.0,
        'total_protein_grams': 120.0,
        'total_carbs_grams': 210.0,
        'total_fat_grams': 55.0,
        'meal_count': 3,
        'categories_with_entries_count': 3,
        'breakdown_by_meal_type': {},
        'target_calories_kcal': 2100,
        'water_intake_ml': 2250,
      };

      final summaryDto = DailyNutritionSummaryDto.fromJson(summaryJson);
      expect(summaryDto.logDate, '2026-04-06');
      expect(summaryDto.waterIntakeMl, 2250);
      expect(summaryDto.targetCaloriesKcal, 2100);
      expect(summaryDto.totalCaloriesKcal, 1850.0);
    });

    test('AIFoodAnalysisDto parses AI lifecycle with recognized fields', () {
      final aiJson = <String, dynamic>{
        'id': 'ai_an_1',
        'user_id': 'usr_123',
        'source_type': 'photo',
        'provider_name': 'gemini',
        'status': 'pending_confirmation',
        'recognized_name_en': 'Turkish Meatballs with Rice',
        'recognized_name_tr': 'Pilavlı Köfte',
        'estimated_portion_grams': 350.0,
        'estimated_calories_kcal': 650.0,
        'estimated_protein_grams': 35.0,
        'estimated_carbs_grams': 70.0,
        'estimated_fat_grams': 22.0,
        'confidence_score': 0.88,
      };

      final aiDto = AIFoodAnalysisDto.fromJson(aiJson);
      expect(aiDto.status, 'pending_confirmation');
      expect(aiDto.confidenceScore, 0.88);
      expect(aiDto.recognizedNameEn, 'Turkish Meatballs with Rice');

      final aiDomain = aiDto.toDomain();
      expect(aiDomain.imageDescriptionEn, 'Turkish Meatballs with Rice');
      expect(aiDomain.isConfirmed, isFalse);
      expect(aiDomain.detectedItems.length, 1);
    });

    // -------------------------------------------------------------------------
    // Workout DTOs
    // -------------------------------------------------------------------------
    test('ExerciseDto and WorkoutSessionDto correctly parse external weight and bodyweight sets', () {
      final exerciseJson = <String, dynamic>{
        'id': 'ex_bench',
        'name_en': 'Barbell Bench Press',
        'name_tr': 'Halter Göğüs Pres',
        'primary_muscle_group': 'chest',
        'equipment': 'barbell',
        'category': 'compound',
        'instructions_en': 'Press barbell up.',
        'instructions_tr': 'Halteri yukarı itin.',
      };

      final exerciseDto = ExerciseDto.fromJson(exerciseJson);
      expect(exerciseDto.primaryMuscleGroup, 'chest');
      final exerciseDomain = exerciseDto.toDomain();
      expect(exerciseDomain.equipment, ExerciseEquipment.barbell);
      expect(exerciseDomain.muscleGroups.contains(MuscleGroup.chest), isTrue);

      final sessionJson = <String, dynamic>{
        'id': 'sess_1',
        'user_id': 'usr_123',
        'title': 'Upper Body Push',
        'status': 'completed',
        'started_at': '2026-04-06T18:00:00Z',
        'completed_at': '2026-04-06T18:50:00Z',
        'active_duration_seconds': 3000,
        'notes': 'Great session',
        'exercises': [
          {
            'id': 'we_1',
            'exercise_id': 'ex_bench',
            'exercise_order': 0,
            'exercise': exerciseJson,
            'sets': [
              {
                'id': 'set_1',
                'set_number': 1,
                'weight_kg': 80.0,
                'reps': 8,
                'is_completed': true,
                'is_warmup': false,
                'is_bodyweight': false,
              },
              {
                'id': 'set_2',
                'set_number': 2,
                'weight_kg': 0.0,
                'reps': 15,
                'is_completed': true,
                'is_warmup': false,
                'is_bodyweight': true,
              }
            ],
          }
        ],
      };

      final sessionDto = WorkoutSessionDto.fromJson(sessionJson);
      expect(sessionDto.status, 'completed');
      expect(sessionDto.exercises.length, 1);
      expect(sessionDto.exercises.first.sets[1].isBodyweight, isTrue);

      final sessionDomain = sessionDto.toDomain();
      expect(sessionDomain.isCompleted, isTrue);
      expect(sessionDomain.exercises.length, 1);
      final sets = sessionDomain.exercises.first.sets;
      expect(sets.length, 2);
      expect(sets[0].weightKg, 80.0);
      expect(sets[0].reps, 8);
      expect(sets[1].weightKg, 0.0);
      expect(sets[1].reps, 15);
    });

    // -------------------------------------------------------------------------
    // Analytics & Weight Tracking DTOs
    // -------------------------------------------------------------------------
    test('WeightMeasurementDto and CalorieTargetRecommendationDto round-trip correctly', () {
      final weightJson = <String, dynamic>{
        'id': 'wm_1',
        'user_id': 'usr_123',
        'date_key': '2026-04-06',
        'measured_at': '2026-04-06T07:30:00Z',
        'weight_kg': 75.4,
        'notes': 'Morning fasting check-in',
      };

      final weightDto = WeightMeasurementDto.fromJson(weightJson);
      expect(weightDto.weightKg, 75.4);
      final weightDomain = weightDto.toDomain();
      expect(weightDomain.dateKey, '2026-04-06');
      expect(weightDomain.weightKg, 75.4);

      final recJson = <String, dynamic>{
        'id': 'rec_1',
        'user_id': 'usr_123',
        'created_at': '2026-04-06T08:00:00Z',
        'recommendation_signature': 'sig_hash_987',
        'generated_for_date': '2026-04-06',
        'current_calorie_target_kcal': 2200,
        'recommended_calorie_target_kcal': 2050,
        'delta_kcal': -150,
        'confidence_level': 'high',
        'rationale_code': 'adaptive_energy',
        'status': 'pending_user_approval',
        'explanation_en': 'Target decreased by 150 kcal',
        'explanation_tr': 'Hedef 150 kcal düşürüldü',
      };

      final recDto = CalorieTargetRecommendationDto.fromJson(recJson);
      expect(recDto.recommendedCalorieTargetKcal, 2050);
      expect(recDto.status, 'pending_user_approval');

      final recDomain = recDto.toDomain();
      expect(recDomain.status, RecommendationStatus.pendingUserApproval);
      expect(recDomain.proposedTargetKcal, 2050.0);
      expect(recDomain.evidenceSignature, 'sig_hash_987');

      final backToRecDto = CalorieTargetRecommendationDto.fromDomain(recDomain);
      expect(backToRecDto.status, 'pending_user_approval');
      expect(backToRecDto.recommendedCalorieTargetKcal, 2050);
    });

    // -------------------------------------------------------------------------
    // Mutation Request Serialization Safety Tests (extra="forbid")
    // -------------------------------------------------------------------------
    test('MealEntryCreateRequestDto serializes only accepted fields and excludes server metadata', () {
      final request = MealEntryCreateRequestDto(
        logDate: '2026-04-06',
        mealType: 'breakfast',
        portionGrams: 150.0,
        foodCatalogItemId: 'food_123',
        source: 'catalog',
        notes: 'Pre-workout oatmeal',
      );

      final json = request.toJson();
      expect(json['log_date'], '2026-04-06');
      expect(json['meal_type'], 'breakfast');
      expect(json['portion_grams'], 150.0);
      expect(json['food_catalog_item_id'], 'food_123');
      expect(json['source'], 'catalog');
      expect(json['notes'], 'Pre-workout oatmeal');

      // Crucial verification against extra="forbid": server-managed keys must NOT be present
      expect(json.containsKey('id'), isFalse);
      expect(json.containsKey('user_id'), isFalse);
      expect(json.containsKey('nutrition_day_id'), isFalse);
      expect(json.containsKey('calculated_calories'), isFalse);
      expect(json.containsKey('created_at'), isFalse);
      expect(json.containsKey('updated_at'), isFalse);
    });

    test('WorkoutSessionCreateRequestDto & WorkoutSetCreateRequestDto exclude server-managed fields', () {
      final sessionReq = WorkoutSessionCreateRequestDto(
        title: 'Morning Push',
        startedAt: DateTime.utc(2026, 4, 6, 8, 30),
        notes: 'Chest and Shoulders focus',
      );

      final sessionJson = sessionReq.toJson();
      expect(sessionJson['title'], 'Morning Push');
      expect(sessionJson['started_at'], '2026-04-06T08:30:00.000Z');
      expect(sessionJson['notes'], 'Chest and Shoulders focus');
      expect(sessionJson.containsKey('id'), isFalse);
      expect(sessionJson.containsKey('user_id'), isFalse);
      expect(sessionJson.containsKey('status'), isFalse);
      expect(sessionJson.containsKey('active_duration_seconds'), isFalse);

      final setReq = WorkoutSetCreateRequestDto(
        setNumber: 1,
        setType: 'working',
        weightKg: 80.0,
        reps: 8,
        rpe: 8.5,
        isCompleted: true,
      );

      final setJson = setReq.toJson();
      expect(setJson['set_number'], 1);
      expect(setJson['set_type'], 'working');
      expect(setJson['weight_kg'], 80.0);
      expect(setJson['reps'], 8);
      expect(setJson['rpe'], 8.5);
      expect(setJson['is_completed'], isTrue);
      expect(setJson.containsKey('id'), isFalse);
      expect(setJson.containsKey('user_id'), isFalse);
      expect(setJson.containsKey('workout_session_exercise_id'), isFalse);
      expect(setJson.containsKey('volume_kg'), isFalse);
      expect(setJson.containsKey('estimated_1rm_kg'), isFalse);
    });

    test('ProfileUpdateRequestDto preserves PATCH semantics by omitting unprovided keys', () {
      const updateReq = ProfileUpdateRequestDto(
        displayName: 'John Wick',
        birthYear: 1985,
      );

      final json = updateReq.toJson();
      expect(json['display_name'], 'John Wick');
      expect(json['birth_year'], 1985);
      // Unspecified optional fields must NOT be included in PATCH body
      expect(json.containsKey('biological_sex'), isFalse);
      expect(json.containsKey('preferred_language'), isFalse);
      expect(json.containsKey('preferred_theme_palette'), isFalse);
      expect(json.containsKey('id'), isFalse);
      expect(json.containsKey('email'), isFalse);
    });

    test('BodyMeasurementCreateRequestDto excludes server fields and formats measured_at as ISO8601', () {
      final measReq = BodyMeasurementCreateRequestDto(
        heightCm: 182.0,
        weightKg: 78.5,
        waistCm: 84.0,
        bodyFatPercentage: 14.5,
        measuredAt: DateTime.utc(2026, 4, 6, 7, 0),
      );

      final json = measReq.toJson();
      expect(json['height_cm'], 182.0);
      expect(json['weight_kg'], 78.5);
      expect(json['waist_cm'], 84.0);
      expect(json['body_fat_percentage'], 14.5);
      expect(json['measured_at'], '2026-04-06T07:00:00.000Z');
      expect(json.containsKey('id'), isFalse);
      expect(json.containsKey('user_id'), isFalse);
      expect(json.containsKey('created_at'), isFalse);
    });

    test('EnergyEstimateRequestDto serializes only accepted calculation parameters', () {
      const energyReq = EnergyEstimateRequestDto(
        weightKg: 78.5,
        heightCm: 182.0,
        age: 35,
        biologicalSex: 'male',
        activityLevel: 'moderately_active',
        calculationMethod: 'mifflin_st_jeor',
      );

      final json = energyReq.toJson();
      expect(json['weight_kg'], 78.5);
      expect(json['height_cm'], 182.0);
      expect(json['age'], 35);
      expect(json['biological_sex'], 'male');
      expect(json['activity_level'], 'moderately_active');
      expect(json['calculation_method'], 'mifflin_st_jeor');
      expect(json.containsKey('id'), isFalse);
      expect(json.containsKey('user_id'), isFalse);
      expect(json.containsKey('tdee_kcal'), isFalse);
    });
  });
}
