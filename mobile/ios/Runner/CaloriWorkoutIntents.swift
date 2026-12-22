import Foundation

/// Thread-safe bridge between iOS 17+ `LiveActivityIntent` actions (which execute
/// directly inside the main host app process) and `WorkoutLiveActivityManager`.
///
/// Using `UserDefaults.standard` inside the host process avoids requiring a paid
/// App Group entitlement, keeping Sideloadly / free Apple ID installs working.
public enum CaloriWorkoutIntentBridge {
  public static let pendingActionsKey = "calori_pending_workout_actions"
  private static let lock = NSLock()
  private static var _onAction: ((String) -> Bool)?

  public static func setActionHandler(_ handler: ((String) -> Bool)?) {
    lock.lock()
    _onAction = handler
    lock.unlock()
  }

  public static func dispatchAction(_ actionId: String) {
    lock.lock()
    let handler = _onAction
    if handler == nil {
      // Flutter engine is suspended or not yet attached — persist atomically for replay on resume.
      var queue = UserDefaults.standard.stringArray(forKey: pendingActionsKey) ?? []
      queue.append(actionId)
      UserDefaults.standard.set(queue, forKey: pendingActionsKey)
      lock.unlock()
      return
    }
    lock.unlock()

    if let handler = handler, !handler(actionId) {
      lock.lock()
      defer { lock.unlock() }
      var queue = UserDefaults.standard.stringArray(forKey: pendingActionsKey) ?? []
      queue.append(actionId)
      UserDefaults.standard.set(queue, forKey: pendingActionsKey)
    }
  }

  public static func consumePendingActions() -> [String] {
    lock.lock()
    defer { lock.unlock() }
    let queue = UserDefaults.standard.stringArray(forKey: pendingActionsKey) ?? []
    if !queue.isEmpty {
      UserDefaults.standard.removeObject(forKey: pendingActionsKey)
    }
    return queue
  }
}

#if canImport(AppIntents)
import AppIntents

@available(iOS 17.0, *)
public struct CompleteWorkoutSetIntent: LiveActivityIntent {
  public static var title: LocalizedStringResource = "Complete Workout Set"
  public static var description = IntentDescription(
    "Marks the active workout set (or superset pair) as completed in CALORI."
  )
  public static var openAppWhenRun: Bool = false
  public static var authenticationPolicy: IntentAuthenticationPolicy = .alwaysAllowed

  public init() {}

  public func perform() async throws -> some IntentResult {
    CaloriWorkoutIntentBridge.dispatchAction("complete_set")
    return .result()
  }
}

@available(iOS 17.0, *)
public struct SkipWorkoutExerciseIntent: LiveActivityIntent {
  public static var title: LocalizedStringResource = "Next Exercise"
  public static var description = IntentDescription(
    "Advances the active CALORI workout to the next exercise."
  )
  public static var openAppWhenRun: Bool = false
  public static var authenticationPolicy: IntentAuthenticationPolicy = .alwaysAllowed

  public init() {}

  public func perform() async throws -> some IntentResult {
    CaloriWorkoutIntentBridge.dispatchAction("next_exercise")
    return .result()
  }
}

@available(iOS 17.0, *)
public struct StartOrExtendRestIntent: LiveActivityIntent {
  public static var title: LocalizedStringResource = "Start or Extend Rest"
  public static var description = IntentDescription(
    "Starts the workout rest timer or adds extra seconds on the Lock Screen."
  )
  public static var openAppWhenRun: Bool = false
  public static var authenticationPolicy: IntentAuthenticationPolicy = .alwaysAllowed

  @Parameter(title: "Seconds")
  public var seconds: Int

  public init() {
    self.seconds = 30
  }

  public init(seconds: Int) {
    self.seconds = seconds
  }

  public func perform() async throws -> some IntentResult {
    if seconds >= 60 {
      CaloriWorkoutIntentBridge.dispatchAction("rest_start")
    } else {
      CaloriWorkoutIntentBridge.dispatchAction("rest_add_30")
    }
    return .result()
  }
}

@available(iOS 17.0, *)
public struct SkipRestIntent: LiveActivityIntent {
  public static var title: LocalizedStringResource = "Skip Rest"
  public static var description = IntentDescription(
    "Ends the active rest countdown and returns to lifting mode."
  )
  public static var openAppWhenRun: Bool = false
  public static var authenticationPolicy: IntentAuthenticationPolicy = .alwaysAllowed

  public init() {}

  public func perform() async throws -> some IntentResult {
    CaloriWorkoutIntentBridge.dispatchAction("rest_skip")
    return .result()
  }
}
#endif
