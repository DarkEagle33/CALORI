import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/nutrition_models.dart';

@immutable
class MealTemplateItem {
  const MealTemplateItem({
    required this.food,
    required this.portionGrams,
    required this.category,
  });

  final Food food;
  final double portionGrams;
  final MealCategory category;

  Map<String, dynamic> toJson() => {
        'food_id': food.id,
        'name_en': food.nameEn,
        'name_tr': food.nameTr,
        'kcal': food.nutritionPer100g.caloriesKcal,
        'p': food.nutritionPer100g.proteinGrams,
        'c': food.nutritionPer100g.carbsGrams,
        'f': food.nutritionPer100g.fatGrams,
        'serving': food.defaultServing.grams,
        'portion': portionGrams,
        'category': category.name,
      };

  factory MealTemplateItem.fromJson(Map<String, dynamic> json) {
    final catName = json['category'] as String? ?? 'breakfast';
    final cat = MealCategory.values.firstWhere(
      (e) => e.name == catName,
      orElse: () => MealCategory.breakfast,
    );
    final serving = (json['serving'] as num?)?.toDouble() ?? 100.0;
    return MealTemplateItem(
      food: Food(
        id: json['food_id'] as String? ?? 'tpl_food',
        nameEn: json['name_en'] as String? ?? 'Food',
        nameTr: json['name_tr'] as String? ?? 'Besin',
        nutritionPer100g: MacronutrientValues(
          caloriesKcal: (json['kcal'] as num?)?.toDouble() ?? 0,
          proteinGrams: (json['p'] as num?)?.toDouble() ?? 0,
          carbsGrams: (json['c'] as num?)?.toDouble() ?? 0,
          fatGrams: (json['f'] as num?)?.toDouble() ?? 0,
        ),
        defaultServing: FoodServing(
          labelEn: '${serving.toStringAsFixed(0)} g',
          labelTr: '${serving.toStringAsFixed(0)} g',
          grams: serving,
        ),
      ),
      portionGrams: (json['portion'] as num?)?.toDouble() ?? 100,
      category: cat,
    );
  }
}

@immutable
class SavedMealTemplate {
  const SavedMealTemplate({
    required this.id,
    required this.name,
    required this.items,
  });

  final String id;
  final String name;
  final List<MealTemplateItem> items;

  double get totalCalories => items.fold(
        0.0,
        (sum, i) =>
            sum + (i.food.nutritionPer100g.caloriesKcal * i.portionGrams / 100.0),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'items': items.map((e) => e.toJson()).toList(),
      };

  factory SavedMealTemplate.fromJson(Map<String, dynamic> json) {
    final rawItems = (json['items'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(MealTemplateItem.fromJson)
        .toList(growable: false);
    return SavedMealTemplate(
      id: json['id'] as String? ?? 'tpl_1',
      name: json['name'] as String? ?? 'Rutin',
      items: rawItems,
    );
  }
}

class MealTemplatesController extends StateNotifier<List<SavedMealTemplate>> {
  MealTemplatesController() : super(const []) {
    _load();
  }

  static const String _prefsKey = 'calori_meal_templates_v1';

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null || raw.isEmpty) return;
      final list = (jsonDecode(raw) as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .map(SavedMealTemplate.fromJson)
          .toList(growable: false);
      if (mounted) state = list;
    } catch (_) {}
  }

  Future<void> _persist(List<SavedMealTemplate> next) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefsKey,
        jsonEncode(next.map((e) => e.toJson()).toList()),
      );
    } catch (_) {}
  }

  Future<void> saveFromSummary({
    required String name,
    required DailyNutritionSummary summary,
  }) async {
    final items = <MealTemplateItem>[];
    for (final meal in summary.orderedMeals) {
      for (final item in meal.confirmedItems) {
        items.add(
          MealTemplateItem(
            food: item.food,
            portionGrams: item.portionGrams,
            category: meal.category,
          ),
        );
      }
    }
    if (items.isEmpty) return;
    final tpl = SavedMealTemplate(
      id: 'tpl_${DateTime.now().millisecondsSinceEpoch}',
      name: name.trim(),
      items: items,
    );
    final next = [tpl, ...state];
    state = next;
    await _persist(next);
  }

  Future<void> deleteTemplate(String id) async {
    final next = state.where((t) => t.id != id).toList(growable: false);
    state = next;
    await _persist(next);
  }
}

final mealTemplatesProvider =
    StateNotifierProvider<MealTemplatesController, List<SavedMealTemplate>>(
  (ref) => MealTemplatesController(),
);
