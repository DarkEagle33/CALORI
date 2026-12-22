import Flutter
import Foundation

#if canImport(ActivityKit)
import ActivityKit
#endif

/// Manages the lifecycle of CALORI's native iOS Workout Live Activity and
/// bridges interactive `LiveActivityIntent` actions back to Flutter.
final class WorkoutLiveActivityManager {
  static let shared = WorkoutLiveActivityManager()

  private var channel: FlutterMethodChannel?

  private init() {}

  func attach(channel: FlutterMethodChannel) {
    self.channel = channel

    CaloriWorkoutIntentBridge.setActionHandler { [weak self] actionId in
      guard let self = self, let channel = self.channel else {
        return false
      }
      DispatchQueue.main.async {
        channel.invokeMethod("onWorkoutAction", arguments: ["actionId": actionId])
      }
      return true
    }

    channel.setMethodCallHandler { [weak self] call, result in
      self?.handleMethodCall(call, result: result)
    }
  }

  private func handleMethodCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "isSupported":
      #if canImport(ActivityKit)
      if #available(iOS 16.2, *) {
        result(ActivityAuthorizationInfo().areActivitiesEnabled)
        return
      }
      #endif
      result(false)

    case "consumePendingActions":
      result(CaloriWorkoutIntentBridge.consumePendingActions())

    case "startOrUpdate":
      guard let args = call.arguments as? [String: Any] else {
        result(
          FlutterError(
            code: "INVALID_ARGS",
            message: "Expected dictionary payload for startOrUpdate.",
            details: nil
          )
        )
        return
      }
      startOrUpdateLiveActivity(args: args, result: result)

    case "end":
      endAllLiveActivities(result: result)

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func startOrUpdateLiveActivity(
    args: [String: Any],
    result: @escaping FlutterResult
  ) {
    #if canImport(ActivityKit)
    if #available(iOS 16.2, *) {
      guard ActivityAuthorizationInfo().areActivitiesEnabled else {
        result(false)
        return
      }

      let sessionId = (args["sessionId"] as? String) ?? "active_workout"
      let workoutTitle = (args["workoutTitle"] as? String) ?? "CALORI"
      let startedAtEpochMs =
        (args["startedAtEpochMs"] as? NSNumber)?.doubleValue
        ?? (Date().timeIntervalSince1970 * 1000.0)

      let state = CaloriWorkoutAttributes.ContentState(
        exerciseTitle: (args["exerciseTitle"] as? String) ?? "Workout",
        detailText: (args["detailText"] as? String) ?? "",
        isSuperset: (args["isSuperset"] as? Bool) ?? false,
        currentSet: (args["currentSet"] as? NSNumber)?.intValue ?? 1,
        totalSets: (args["totalSets"] as? NSNumber)?.intValue ?? 1,
        completedSetsTotal: (args["completedSetsTotal"] as? NSNumber)?.intValue ?? 0,
        plannedSetsTotal: (args["plannedSetsTotal"] as? NSNumber)?.intValue ?? 1,
        isResting: (args["isResting"] as? Bool) ?? false,
        restEndEpochMs: (args["restEndEpochMs"] as? NSNumber)?.doubleValue ?? 0,
        isFinished: (args["isFinished"] as? Bool) ?? false,
        languageCode: (args["languageCode"] as? String) ?? "tr"
      )

      Task {
        let content = ActivityContent(state: state, staleDate: nil)
        let existing = Activity<CaloriWorkoutAttributes>.activities

        if let matching = existing.first(where: { $0.attributes.sessionId == sessionId }) {
          await matching.update(content)
          // End any duplicate/stale activities from older sessions
          for other in existing where other.id != matching.id {
            await other.end(nil, dismissalPolicy: .immediate)
          }
          DispatchQueue.main.async { result(true) }
          return
        }

        // End any previous session's Live Activity before creating a fresh one
        for other in existing {
          await other.end(nil, dismissalPolicy: .immediate)
        }

        let attributes = CaloriWorkoutAttributes(
          sessionId: sessionId,
          workoutTitle: workoutTitle,
          startedAtEpochMs: startedAtEpochMs
        )

        do {
          _ = try Activity<CaloriWorkoutAttributes>.request(
            attributes: attributes,
            content: content,
            pushType: nil
          )
          DispatchQueue.main.async { result(true) }
        } catch {
          DispatchQueue.main.async {
            result(
              FlutterError(
                code: "LIVE_ACTIVITY_START_FAILED",
                message: error.localizedDescription,
                details: nil
              )
            )
          }
        }
      }
      return
    }
    #endif
    result(false)
  }

  private func endAllLiveActivities(result: @escaping FlutterResult) {
    #if canImport(ActivityKit)
    if #available(iOS 16.2, *) {
      Task {
        for activity in Activity<CaloriWorkoutAttributes>.activities {
          await activity.end(nil, dismissalPolicy: .immediate)
        }
        DispatchQueue.main.async { result(true) }
      }
      return
    }
    #endif
    result(false)
  }
}
