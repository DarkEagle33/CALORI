import Foundation

#if canImport(ActivityKit)
import ActivityKit

@available(iOS 16.2, *)
public struct CaloriWorkoutAttributes: ActivityAttributes {
  public struct ContentState: Codable, Hashable {
    public var exerciseTitle: String
    public var detailText: String
    public var isSuperset: Bool
    public var currentSet: Int
    public var totalSets: Int
    public var completedSetsTotal: Int
    public var plannedSetsTotal: Int
    public var isResting: Bool
    public var restEndEpochMs: Double
    public var isFinished: Bool
    public var languageCode: String

    public init(
      exerciseTitle: String,
      detailText: String,
      isSuperset: Bool,
      currentSet: Int,
      totalSets: Int,
      completedSetsTotal: Int,
      plannedSetsTotal: Int,
      isResting: Bool,
      restEndEpochMs: Double,
      isFinished: Bool,
      languageCode: String
    ) {
      self.exerciseTitle = exerciseTitle
      self.detailText = detailText
      self.isSuperset = isSuperset
      self.currentSet = currentSet
      self.totalSets = totalSets
      self.completedSetsTotal = completedSetsTotal
      self.plannedSetsTotal = plannedSetsTotal
      self.isResting = isResting
      self.restEndEpochMs = restEndEpochMs
      self.isFinished = isFinished
      self.languageCode = languageCode
    }

    public var isTurkish: Bool {
      languageCode.lowercased().hasPrefix("tr")
    }

    public var progressFraction: Double {
      guard plannedSetsTotal > 0 else { return isFinished ? 1.0 : 0.0 }
      return min(max(Double(completedSetsTotal) / Double(plannedSetsTotal), 0.0), 1.0)
    }

    public var progressPercent: Int {
      Int((progressFraction * 100.0).rounded())
    }

    public var restEndDate: Date? {
      guard isResting, restEndEpochMs > 0 else { return nil }
      return Date(timeIntervalSince1970: restEndEpochMs / 1000.0)
    }
  }

  public var sessionId: String
  public var workoutTitle: String
  public var startedAtEpochMs: Double

  public init(sessionId: String, workoutTitle: String, startedAtEpochMs: Double) {
    self.sessionId = sessionId
    self.workoutTitle = workoutTitle
    self.startedAtEpochMs = startedAtEpochMs
  }

  public var startedAtDate: Date {
    Date(timeIntervalSince1970: startedAtEpochMs / 1000.0)
  }
}
#endif
