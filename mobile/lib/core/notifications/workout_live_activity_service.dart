import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Immutable payload synchronized to the native iOS Lock Screen & Dynamic Island
/// Workout Live Activity (`CaloriWorkoutAttributes`).
@immutable
class WorkoutLiveActivityState {
  const WorkoutLiveActivityState({
    required this.sessionId,
    required this.workoutTitle,
    required this.startedAt,
    required this.exerciseTitle,
    required this.detailText,
    required this.isSuperset,
    required this.currentSet,
    required this.totalSets,
    required this.completedSetsTotal,
    required this.plannedSetsTotal,
    required this.isResting,
    this.restEndTime,
    required this.isFinished,
    required this.languageCode,
  });

  final String sessionId;
  final String workoutTitle;
  final DateTime startedAt;
  final String exerciseTitle;
  final String detailText;
  final bool isSuperset;
  final int currentSet;
  final int totalSets;
  final int completedSetsTotal;
  final int plannedSetsTotal;
  final bool isResting;
  final DateTime? restEndTime;
  final bool isFinished;
  final String languageCode;

  Map<String, dynamic> toChannelMap() {
    return <String, dynamic>{
      'sessionId': sessionId,
      'workoutTitle': workoutTitle,
      'startedAtEpochMs': startedAt.millisecondsSinceEpoch,
      'exerciseTitle': exerciseTitle,
      'detailText': detailText,
      'isSuperset': isSuperset,
      'currentSet': currentSet,
      'totalSets': totalSets,
      'completedSetsTotal': completedSetsTotal,
      'plannedSetsTotal': plannedSetsTotal,
      'isResting': isResting,
      'restEndEpochMs': restEndTime?.millisecondsSinceEpoch ?? 0,
      'isFinished': isFinished,
      'languageCode': languageCode,
    };
  }
}

/// Abstract port for native iOS Live Activity + Dynamic Island workout controls.
abstract interface class WorkoutLiveActivityPort {
  static const String actionCompleteSet = 'complete_set';
  static const String actionNextExercise = 'next_exercise';
  static const String actionRestStart = 'rest_start';
  static const String actionRestAdd30 = 'rest_add_30';
  static const String actionRestSkip = 'rest_skip';

  void setActionHandler(void Function(String actionId)? handler);

  Future<bool> isSupported();

  /// Returns `true` when the native Live Activity was started or updated.
  /// Returns `false` if unavailable so callers can fall back to notifications.
  Future<bool> startOrUpdate(WorkoutLiveActivityState state);

  Future<void> end();

  /// Drains any Lock Screen actions queued while the Flutter engine was suspended.
  Future<List<String>> consumePendingActions();
}

/// Real iOS `MethodChannel` implementation backed by `WorkoutLiveActivityManager.swift`.
/// Gracefully returns `false`/no-op on Android, web, desktop, or headless tests.
class IosWorkoutLiveActivityService implements WorkoutLiveActivityPort {
  IosWorkoutLiveActivityService({MethodChannel? channel})
      : _channel = channel ??
            const MethodChannel('com.calori.app/workout_live_activity');

  final MethodChannel _channel;
  void Function(String actionId)? _actionHandler;
  bool _channelHandlerAttached = false;

  bool get _isIosPlatform {
    if (kIsWeb) return false;
    return Platform.isIOS;
  }

  void _ensureChannelHandlerAttached() {
    if (_channelHandlerAttached || !_isIosPlatform) return;
    try {
      _channel.setMethodCallHandler(_handleNativeCall);
      _channelHandlerAttached = true;
    } catch (_) {
      // Headless unit test without WidgetsFlutterBinding initialized.
    }
  }

  Future<dynamic> _handleNativeCall(MethodCall call) async {
    if (call.method == 'onWorkoutAction') {
      final args = call.arguments;
      final actionId = args is Map ? args['actionId']?.toString() : null;
      if (actionId != null && actionId.isNotEmpty) {
        _actionHandler?.call(actionId);
      }
    }
    return null;
  }

  @override
  void setActionHandler(void Function(String actionId)? handler) {
    _actionHandler = handler;
    if (handler != null) {
      _ensureChannelHandlerAttached();
    }
  }

  @override
  Future<bool> isSupported() async {
    if (!_isIosPlatform) return false;
    try {
      final supported = await _channel.invokeMethod<bool>('isSupported');
      return supported ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> startOrUpdate(WorkoutLiveActivityState state) async {
    if (!_isIosPlatform) return false;
    try {
      final ok = await _channel.invokeMethod<bool>(
        'startOrUpdate',
        state.toChannelMap(),
      );
      return ok ?? false;
    } catch (e) {
      debugPrint('[WorkoutLiveActivityService] startOrUpdate skipped: $e');
      return false;
    }
  }

  @override
  Future<void> end() async {
    if (!_isIosPlatform) return;
    try {
      await _channel.invokeMethod<void>('end');
    } catch (e) {
      debugPrint('[WorkoutLiveActivityService] end skipped: $e');
    }
  }

  @override
  Future<List<String>> consumePendingActions() async {
    if (!_isIosPlatform) return const <String>[];
    try {
      final raw = await _channel.invokeMethod<List<dynamic>>(
        'consumePendingActions',
      );
      if (raw == null || raw.isEmpty) return const <String>[];
      return raw.map((e) => e.toString()).toList(growable: false);
    } catch (_) {
      return const <String>[];
    }
  }
}

/// Riverpod provider for native iOS Workout Live Activity controls.
final workoutLiveActivityServiceProvider = Provider<WorkoutLiveActivityPort>(
  (ref) => IosWorkoutLiveActivityService(),
);
