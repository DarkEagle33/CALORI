import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/workout_program_models.dart';

@immutable
class WorkoutProgramsState {
  const WorkoutProgramsState({
    required this.builtInPrograms,
    required this.customPrograms,
    required this.activeProgramId,
    required this.nextDayIndex,
  });

  final List<WorkoutProgram> builtInPrograms;
  final List<WorkoutProgram> customPrograms;
  final String activeProgramId;
  final int nextDayIndex;

  List<WorkoutProgram> get allPrograms => [
        ...customPrograms,
        ...builtInPrograms,
      ];

  WorkoutProgram get activeProgram {
    for (final p in allPrograms) {
      if (p.id == activeProgramId) return p;
    }
    return builtInPrograms.first;
  }

  WorkoutProgramDay get nextProgramDay {
    final program = activeProgram;
    if (program.days.isEmpty) {
      return builtInPrograms.first.days.first;
    }
    final safeIdx = nextDayIndex % program.days.length;
    return program.days[safeIdx];
  }

  WorkoutProgramsState copyWith({
    List<WorkoutProgram>? builtInPrograms,
    List<WorkoutProgram>? customPrograms,
    String? activeProgramId,
    int? nextDayIndex,
  }) {
    return WorkoutProgramsState(
      builtInPrograms: builtInPrograms ?? this.builtInPrograms,
      customPrograms: customPrograms ?? this.customPrograms,
      activeProgramId: activeProgramId ?? this.activeProgramId,
      nextDayIndex: nextDayIndex ?? this.nextDayIndex,
    );
  }
}

/// Persists active workout program selection, day rotation index, and user-created
/// custom programs in SharedPreferences.
class WorkoutProgramController extends StateNotifier<WorkoutProgramsState> {
  WorkoutProgramController()
      : super(
          const WorkoutProgramsState(
            builtInPrograms: BuiltInWorkoutPrograms.all,
            customPrograms: [],
            activeProgramId: 'prog_3d_full_body',
            nextDayIndex: 0,
          ),
        ) {
    _load();
  }

  static const String _customProgramsKey = 'calori_custom_workout_programs_v1';
  static const String _activeProgramIdKey = 'calori_active_workout_program_id_v1';
  static const String _nextDayIndexKey = 'calori_active_workout_day_idx_v1';

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawCustom = prefs.getString(_customProgramsKey);
      final savedActiveId = prefs.getString(_activeProgramIdKey);
      final savedDayIdx = prefs.getInt(_nextDayIndexKey) ?? 0;

      List<WorkoutProgram> loadedCustom = const [];
      if (rawCustom != null && rawCustom.isNotEmpty) {
        final list = jsonDecode(rawCustom) as List<dynamic>;
        loadedCustom = list
            .whereType<Map<String, dynamic>>()
            .map(WorkoutProgram.fromJson)
            .toList(growable: false);
      }

      if (mounted) {
        state = state.copyWith(
          customPrograms: loadedCustom,
          activeProgramId: savedActiveId ?? state.activeProgramId,
          nextDayIndex: savedDayIdx,
        );
      }
    } catch (_) {}
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded =
          jsonEncode(state.customPrograms.map((p) => p.toJson()).toList());
      await prefs.setString(_customProgramsKey, encoded);
      await prefs.setString(_activeProgramIdKey, state.activeProgramId);
      await prefs.setInt(_nextDayIndexKey, state.nextDayIndex);
    } catch (_) {}
  }

  Future<void> selectActiveProgram(String programId, {int dayIndex = 0}) async {
    state = state.copyWith(
      activeProgramId: programId,
      nextDayIndex: dayIndex,
    );
    await _persist();
  }

  Future<void> selectDayIndex(int dayIndex) async {
    state = state.copyWith(nextDayIndex: dayIndex);
    await _persist();
  }

  Future<void> advanceToNextDay() async {
    final daysCount = state.activeProgram.days.length;
    if (daysCount <= 0) return;
    state = state.copyWith(
      nextDayIndex: (state.nextDayIndex + 1) % daysCount,
    );
    await _persist();
  }

  Future<void> saveCustomProgram(WorkoutProgram program) async {
    final existingIdx =
        state.customPrograms.indexWhere((p) => p.id == program.id);
    final nextList = [...state.customPrograms];
    if (existingIdx >= 0) {
      nextList[existingIdx] = program;
    } else {
      nextList.insert(0, program);
    }
    state = state.copyWith(
      customPrograms: nextList,
      activeProgramId: program.id,
      nextDayIndex: 0,
    );
    await _persist();
  }

  Future<void> deleteCustomProgram(String programId) async {
    final nextList =
        state.customPrograms.where((p) => p.id != programId).toList();
    final nextActive = state.activeProgramId == programId
        ? BuiltInWorkoutPrograms.all.first.id
        : state.activeProgramId;
    state = state.copyWith(
      customPrograms: nextList,
      activeProgramId: nextActive,
      nextDayIndex: 0,
    );
    await _persist();
  }
}

final workoutProgramControllerProvider =
    StateNotifierProvider<WorkoutProgramController, WorkoutProgramsState>(
  (ref) => WorkoutProgramController(),
);
