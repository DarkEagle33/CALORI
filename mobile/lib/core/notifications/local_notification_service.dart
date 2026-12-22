import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../../features/profile/domain/profile_settings_models.dart';

/// Top-level entry point required by `flutter_local_notifications` so action
/// taps on the Lock Screen do not crash or drop when the app is backgrounded.
@pragma('vm:entry-point')
void caloriBackgroundNotificationResponseHandler(
  NotificationResponse response,
) {
  // Background notification tap handled; foreground/resumed isolate syncs state.
  debugPrint(
    '[LocalNotificationService] Background action received: ${response.actionId}',
  );
}

/// Abstract port for scheduling and cancelling local device reminders.
abstract interface class LocalNotificationServicePort {
  Future<void> syncPreferences(
    NotificationPreferences preferences, {
    required String languageCode,
  });

  Future<void> syncHydrationSchedule({
    required bool enabled,
    required int startHour,
    required int endHour,
    required int intervalHours,
    required bool goalReachedToday,
    required bool muteWhenGoalReached,
    required String languageCode,
  });

  void setWorkoutActionHandler(void Function(String actionId)? handler);

  Future<void> showActiveWorkoutLockPanel({
    required String title,
    required String body,
    required String languageCode,
    required bool isSuperset,
    required int currentSet,
    required int totalSets,
  });

  Future<void> cancelActiveWorkoutLockPanel();

  Future<void> cancelAll();
}

/// Real iOS & Android local notification scheduler backed by
/// `flutter_local_notifications` and `timezone`.
///
/// Gracefully no-ops on unsupported platforms (web, desktop, or headless tests).
class DeviceLocalNotificationService implements LocalNotificationServicePort {
  DeviceLocalNotificationService({
    FlutterLocalNotificationsPlugin? plugin,
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;
  void Function(String actionId)? _workoutActionHandler;

  static const int _mealReminderId = 1001;
  static const int _waterReminderId = 1002;
  static const int _workoutReminderId = 1003;
  static const int _progressReminderId = 1004;
  static const int _kiboReminderId = 1005;
  static const int _activeWorkoutLockPanelId = 2200;

  static const String workoutCategoryId = 'calori_active_workout';
  static const String actionCompleteSet = 'complete_set';
  static const String actionNextExercise = 'next_exercise';

  @override
  void setWorkoutActionHandler(void Function(String actionId)? handler) {
    _workoutActionHandler = handler;
  }

  bool get _isSupportedPlatform {
    if (kIsWeb) return false;
    return Platform.isIOS || Platform.isAndroid;
  }

  Future<bool> _ensureInitialized() async {
    if (!_isSupportedPlatform) return false;
    if (_initialized) return true;

    try {
      tz.initializeTimeZones();

      const androidSettings = AndroidInitializationSettings(
        '@mipmap/ic_launcher',
      );
      final darwinSettings = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
        notificationCategories: <DarwinNotificationCategory>[
          DarwinNotificationCategory(
            workoutCategoryId,
            actions: <DarwinNotificationAction>[
              DarwinNotificationAction.plain(
                actionCompleteSet,
                '✓ Seti Bitir',
              ),
              DarwinNotificationAction.plain(
                actionNextExercise,
                '⏭ Sonraki Hareket',
              ),
            ],
          ),
        ],
      );
      final initSettings = InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
      );

      await _plugin.initialize(
        initSettings,
        onDidReceiveNotificationResponse: (NotificationResponse response) {
          final actionId = response.actionId;
          if (actionId != null && actionId.isNotEmpty) {
            _workoutActionHandler?.call(actionId);
          }
        },
        onDidReceiveBackgroundNotificationResponse:
            caloriBackgroundNotificationResponseHandler,
      );

      if (Platform.isIOS) {
        await _plugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >()
            ?.requestPermissions(alert: true, badge: true, sound: true);
      } else if (Platform.isAndroid) {
        await _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()
            ?.requestNotificationsPermission();
      }

      _initialized = true;
      return true;
    } catch (e) {
      debugPrint('[LocalNotificationService] Initialization skipped: $e');
      return false;
    }
  }

  tz.TZDateTime _nextDailyInstance(int hour, int minute) {
    final now = tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );
    if (scheduled.isBefore(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    return scheduled;
  }

  NotificationDetails _details({
    required String channelId,
    required String channelName,
  }) {
    return NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        channelName,
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
      ),
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
    );
  }

  Future<void> _scheduleOrCancel({
    required int id,
    required bool enabled,
    required int hour,
    required int minute,
    required String title,
    required String body,
    required String channelId,
    required String channelName,
  }) async {
    if (!enabled) {
      await _plugin.cancel(id);
      return;
    }

    await _plugin.zonedSchedule(
      id,
      title,
      body,
      _nextDailyInstance(hour, minute),
      _details(channelId: channelId, channelName: channelName),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  @override
  Future<void> syncPreferences(
    NotificationPreferences preferences, {
    required String languageCode,
  }) async {
    final ready = await _ensureInitialized();
    if (!ready) return;

    final isTr = languageCode.toLowerCase().startsWith('tr');

    try {
      await _scheduleOrCancel(
        id: _mealReminderId,
        enabled: preferences.mealRemindersEnabled,
        hour: 13,
        minute: 0,
        title: isTr ? 'Öğün Kaydı Hatırlatıcısı' : 'Meal Logging Reminder',
        body: isTr
            ? 'Öğünlerini kaydedip günlük kalori ve makro takibini güncel tut.'
            : 'Log your meals to keep your daily calories and macros accurate.',
        channelId: 'calori_meals',
        channelName: isTr ? 'Öğün Hatırlatıcıları' : 'Meal Reminders',
      );

      await _scheduleOrCancel(
        id: _waterReminderId,
        enabled: preferences.waterRemindersEnabled,
        hour: 15,
        minute: 30,
        title: isTr ? 'Su İçme Hatırlatıcısı' : 'Hydration Reminder',
        body: isTr
            ? 'Bir bardak su içmeyi ve su takibini güncellemeyi unutma.'
            : 'Take a moment to drink water and log your hydration.',
        channelId: 'calori_water',
        channelName: isTr ? 'Su Hatırlatıcıları' : 'Hydration Reminders',
      );

      await _scheduleOrCancel(
        id: _workoutReminderId,
        enabled: preferences.workoutRemindersEnabled,
        hour: 18,
        minute: 0,
        title: isTr ? 'Antrenman & Hareket Zamanı' : 'Workout & Activity Check-in',
        body: isTr
            ? 'Bugünkü antrenmanını veya yürüyüşünü CALORI\'ye ekle.'
            : 'Log today\'s workout or daily movement in CALORI.',
        channelId: 'calori_workout',
        channelName: isTr ? 'Antrenman Hatırlatıcıları' : 'Workout Reminders',
      );

      await _scheduleOrCancel(
        id: _progressReminderId,
        enabled: preferences.progressSummariesEnabled,
        hour: 20,
        minute: 30,
        title: isTr ? 'Günlük İlerleme Özeti' : 'Daily Progress Check-in',
        body: isTr
            ? 'Günün özetini kontrol et ve hedeflerindeki ilerlemeni gör.'
            : 'Review your daily summary and check your goal progress.',
        channelId: 'calori_progress',
        channelName: isTr ? 'İlerleme Özetleri' : 'Progress Summaries',
      );

      await _scheduleOrCancel(
        id: _kiboReminderId,
        enabled: preferences.kiboNotificationsEnabled,
        hour: 19,
        minute: 30,
        title: 'Kibo',
        body: isTr
            ? 'Bugün nasıl geçti? İstersen gününü birlikte değerlendirebiliriz.'
            : 'How did today go? Tap to review your day with Kibo.',
        channelId: 'calori_kibo',
        channelName: isTr ? 'Kibo Bildirimleri' : 'Kibo Notifications',
      );
    } catch (e) {
      debugPrint('[LocalNotificationService] Scheduling error: $e');
    }
  }

  @override
  Future<void> syncHydrationSchedule({
    required bool enabled,
    required int startHour,
    required int endHour,
    required int intervalHours,
    required bool goalReachedToday,
    required bool muteWhenGoalReached,
    required String languageCode,
  }) async {
    final ready = await _ensureInitialized();
    if (!ready) return;

    const baseId = 2100;
    const maxSlots = 20;
    try {
      for (var i = 0; i < maxSlots; i++) {
        await _plugin.cancel(baseId + i);
      }

      if (!enabled || (goalReachedToday && muteWhenGoalReached)) {
        return;
      }

      final isTr = languageCode.toLowerCase().startsWith('tr');
      final safeInterval = intervalHours.clamp(1, 6);
      var slot = 0;
      for (var hour = startHour; hour <= endHour && slot < maxSlots; hour += safeInterval) {
        await _scheduleOrCancel(
          id: baseId + slot,
          enabled: true,
          hour: hour,
          minute: 0,
          title: isTr ? 'Su İçme Hatırlatıcısı' : 'Hydration Reminder',
          body: isTr
              ? 'Günlük su hedefin için bir bardak su içmeyi unutma.'
              : 'Time for a glass of water toward your daily hydration goal.',
          channelId: 'calori_water',
          channelName: isTr ? 'Su Hatırlatıcıları' : 'Hydration Reminders',
        );
        slot += 1;
      }
    } catch (e) {
      debugPrint('[LocalNotificationService] Hydration schedule error: $e');
    }
  }

  @override
  Future<void> showActiveWorkoutLockPanel({
    required String title,
    required String body,
    required String languageCode,
    required bool isSuperset,
    required int currentSet,
    required int totalSets,
  }) async {
    final ready = await _ensureInitialized();
    if (!ready) return;

    final isTr = languageCode.toLowerCase().startsWith('tr');
    final completeLabel = isSuperset
        ? (isTr
            ? '✓ Süper Seti Bitir ($currentSet/$totalSets)'
            : '✓ Finish Superset ($currentSet/$totalSets)')
        : (isTr
            ? '✓ Seti Bitir ($currentSet/$totalSets)'
            : '✓ Finish Set ($currentSet/$totalSets)');
    final nextLabel = isTr ? '⏭ Sonraki Hareket' : '⏭ Next Exercise';

    try {
      await _plugin.show(
        _activeWorkoutLockPanelId,
        title,
        body,
        NotificationDetails(
          android: AndroidNotificationDetails(
            'calori_active_workout_channel_v2',
            isTr ? 'Aktif Antrenman Paneli' : 'Active Workout Panel',
            importance: Importance.high,
            priority: Priority.high,
            playSound: false,
            enableVibration: false,
            ongoing: true,
            autoCancel: false,
            onlyAlertOnce: true,
            visibility: NotificationVisibility.public,
            actions: <AndroidNotificationAction>[
              AndroidNotificationAction(
                actionCompleteSet,
                completeLabel,
                cancelNotification: false,
              ),
              AndroidNotificationAction(
                actionNextExercise,
                nextLabel,
                cancelNotification: false,
              ),
            ],
          ),
          iOS: const DarwinNotificationDetails(
            presentAlert: true,
            presentBanner: true,
            presentList: true,
            presentSound: false,
            categoryIdentifier: workoutCategoryId,
            interruptionLevel: InterruptionLevel.active,
          ),
        ),
      );
    } catch (e) {
      debugPrint('[LocalNotificationService] Active workout panel error: $e');
    }
  }

  @override
  Future<void> cancelActiveWorkoutLockPanel() async {
    if (!_isSupportedPlatform || !_initialized) return;
    try {
      await _plugin.cancel(_activeWorkoutLockPanelId);
    } catch (_) {}
  }

  @override
  Future<void> cancelAll() async {
    if (!_isSupportedPlatform || !_initialized) return;
    try {
      await _plugin.cancelAll();
    } catch (_) {}
  }
}

/// Riverpod provider for local notification scheduling.
final localNotificationServiceProvider = Provider<LocalNotificationServicePort>(
  (ref) => DeviceLocalNotificationService(),
);
