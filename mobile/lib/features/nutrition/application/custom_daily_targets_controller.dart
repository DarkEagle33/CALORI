import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/nutrition_calculator.dart';

/// Persisted user-defined daily calorie and macronutrient target override,
/// plus an optional quick toggle for high-activity days (e.g. football / halı saha +200 kcal).
@immutable
class CustomDailyTargetsState {
  const CustomDailyTargetsState({
    this.isCustomEnabled = false,
    this.caloriesKcal,
    this.proteinGrams,
    this.carbsGrams,
    this.fatGrams,
    this.isActiveDayBoost = false,
    this.activeDayBoostKcal = 200.0,
  });

  final bool isCustomEnabled;
  final double? caloriesKcal;
  final double? proteinGrams;
  final double? carbsGrams;
  final double? fatGrams;
  final bool isActiveDayBoost;
  final double activeDayBoostKcal;

  bool get hasValidCustomValues =>
      isCustomEnabled &&
      caloriesKcal != null &&
      caloriesKcal! > 0 &&
      proteinGrams != null &&
      proteinGrams! >= 0 &&
      carbsGrams != null &&
      carbsGrams! >= 0 &&
      fatGrams != null &&
      fatGrams! >= 0;

  /// Resolves the final effective targets by combining custom override (if enabled),
  /// automatic profile calculation fallback, and the active-day boost (+200 kcal / +50g carbs).
  DailyNutritionTargets? resolveEffectiveTargets(
    DailyNutritionTargets? autoTargets,
  ) {
    final DailyNutritionTargets? base;
    if (hasValidCustomValues) {
      base = DailyNutritionTargets(
        caloriesKcal: caloriesKcal!.roundToDouble(),
        proteinGrams: proteinGrams!.roundToDouble(),
        carbsGrams: carbsGrams!.roundToDouble(),
        fatGrams: fatGrams!.roundToDouble(),
      );
    } else {
      base = autoTargets;
    }

    if (base == null) {
      return null;
    }
    if (!isActiveDayBoost || activeDayBoostKcal <= 0) {
      return base;
    }

    final extraCarbs = (activeDayBoostKcal / 4.0).roundToDouble();
    return DailyNutritionTargets(
      caloriesKcal: (base.caloriesKcal + activeDayBoostKcal).roundToDouble(),
      proteinGrams: base.proteinGrams,
      carbsGrams: (base.carbsGrams + extraCarbs).roundToDouble(),
      fatGrams: base.fatGrams,
    );
  }

  CustomDailyTargetsState copyWith({
    bool? isCustomEnabled,
    double? caloriesKcal,
    double? proteinGrams,
    double? carbsGrams,
    double? fatGrams,
    bool? isActiveDayBoost,
    double? activeDayBoostKcal,
  }) {
    return CustomDailyTargetsState(
      isCustomEnabled: isCustomEnabled ?? this.isCustomEnabled,
      caloriesKcal: caloriesKcal ?? this.caloriesKcal,
      proteinGrams: proteinGrams ?? this.proteinGrams,
      carbsGrams: carbsGrams ?? this.carbsGrams,
      fatGrams: fatGrams ?? this.fatGrams,
      isActiveDayBoost: isActiveDayBoost ?? this.isActiveDayBoost,
      activeDayBoostKcal: activeDayBoostKcal ?? this.activeDayBoostKcal,
    );
  }

  Map<String, dynamic> toJson() => {
        'isCustomEnabled': isCustomEnabled,
        'caloriesKcal': caloriesKcal,
        'proteinGrams': proteinGrams,
        'carbsGrams': carbsGrams,
        'fatGrams': fatGrams,
        'isActiveDayBoost': isActiveDayBoost,
        'activeDayBoostKcal': activeDayBoostKcal,
      };

  factory CustomDailyTargetsState.fromJson(Map<String, dynamic> json) {
    return CustomDailyTargetsState(
      isCustomEnabled: json['isCustomEnabled'] as bool? ?? false,
      caloriesKcal: (json['caloriesKcal'] as num?)?.toDouble(),
      proteinGrams: (json['proteinGrams'] as num?)?.toDouble(),
      carbsGrams: (json['carbsGrams'] as num?)?.toDouble(),
      fatGrams: (json['fatGrams'] as num?)?.toDouble(),
      isActiveDayBoost: json['isActiveDayBoost'] as bool? ?? false,
      activeDayBoostKcal:
          (json['activeDayBoostKcal'] as num?)?.toDouble() ?? 200.0,
    );
  }
}

class CustomDailyTargetsController
    extends StateNotifier<CustomDailyTargetsState> {
  CustomDailyTargetsController() : super(const CustomDailyTargetsState()) {
    _load();
  }

  static const String _prefsKey = 'calori_custom_daily_targets_v1';

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null || raw.isEmpty || !mounted) return;
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      if (mounted) {
        state = CustomDailyTargetsState.fromJson(decoded);
      }
    } catch (_) {}
  }

  Future<void> _persist(CustomDailyTargetsState next) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, jsonEncode(next.toJson()));
    } catch (_) {}
  }

  Future<void> saveCustomTargets({
    required double caloriesKcal,
    required double proteinGrams,
    required double carbsGrams,
    required double fatGrams,
    required bool isActiveDayBoost,
    double activeDayBoostKcal = 200.0,
  }) async {
    final next = CustomDailyTargetsState(
      isCustomEnabled: true,
      caloriesKcal: caloriesKcal.roundToDouble(),
      proteinGrams: proteinGrams.roundToDouble(),
      carbsGrams: carbsGrams.roundToDouble(),
      fatGrams: fatGrams.roundToDouble(),
      isActiveDayBoost: isActiveDayBoost,
      activeDayBoostKcal: activeDayBoostKcal.roundToDouble(),
    );
    state = next;
    await _persist(next);
  }

  Future<void> setActiveDayBoost(bool enabled) async {
    final next = state.copyWith(isActiveDayBoost: enabled);
    state = next;
    await _persist(next);
  }

  Future<void> resetToAutomatic({bool keepActiveDayBoost = false}) async {
    final next = CustomDailyTargetsState(
      isCustomEnabled: false,
      isActiveDayBoost: keepActiveDayBoost ? state.isActiveDayBoost : false,
      activeDayBoostKcal: state.activeDayBoostKcal,
    );
    state = next;
    await _persist(next);
  }
}

final customDailyTargetsProvider = StateNotifierProvider<
    CustomDailyTargetsController, CustomDailyTargetsState>((ref) {
  return CustomDailyTargetsController();
});
