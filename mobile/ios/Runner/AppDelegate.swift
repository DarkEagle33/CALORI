import CoreMotion
import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let pedometer = CMPedometer()
  private var motionChannel: FlutterMethodChannel?
  private var liveActivityChannel: FlutterMethodChannel?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    if #available(iOS 10.0, *) {
      UNUserNotificationCenter.current().delegate = self as UNUserNotificationCenterDelegate
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    let messenger = engineBridge.applicationRegistrar.messenger()

    let channel = FlutterMethodChannel(
      name: "com.calori.app/ios_motion",
      binaryMessenger: messenger
    )
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handleMotionMethodCall(call, result: result)
    }
    self.motionChannel = channel

    let workoutLiveChannel = FlutterMethodChannel(
      name: "com.calori.app/workout_live_activity",
      binaryMessenger: messenger
    )
    WorkoutLiveActivityManager.shared.attach(channel: workoutLiveChannel)
    self.liveActivityChannel = workoutLiveChannel
  }

  private func handleMotionMethodCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "isAvailable":
      result(CMPedometer.isStepCountingAvailable())
    case "queryDay":
      guard CMPedometer.isStepCountingAvailable() else {
        result(
          FlutterError(
            code: "UNAVAILABLE",
            message: "Step counting is not available on this device.",
            details: nil
          )
        )
        return
      }
      guard
        let args = call.arguments as? [String: Any],
        let startMs = args["startMs"] as? NSNumber,
        let endMs = args["endMs"] as? NSNumber
      else {
        result(
          FlutterError(
            code: "INVALID_ARGS",
            message: "Expected startMs and endMs integer timestamps.",
            details: nil
          )
        )
        return
      }

      let startDate = Date(timeIntervalSince1970: startMs.doubleValue / 1000.0)
      let endDate = Date(timeIntervalSince1970: endMs.doubleValue / 1000.0)

      pedometer.queryPedometerData(from: startDate, to: endDate) { data, error in
        DispatchQueue.main.async {
          if let nsError = error as NSError? {
            if nsError.domain == CMErrorDomain
              && nsError.code == Int(CMErrorMotionActivityNotAuthorized.rawValue)
            {
              result(
                FlutterError(
                  code: "PERMISSION_DENIED",
                  message: "Motion & Fitness permission was denied.",
                  details: nsError.localizedDescription
                )
              )
            } else {
              result(
                FlutterError(
                  code: "QUERY_FAILED",
                  message: nsError.localizedDescription,
                  details: nsError.code
                )
              )
            }
            return
          }

          let steps = data?.numberOfSteps.intValue ?? 0
          let distanceMeters = data?.distance?.doubleValue ?? 0.0
          result([
            "steps": steps,
            "distanceMeters": distanceMeters,
          ])
        }
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }
}
