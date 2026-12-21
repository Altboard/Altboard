import Foundation

struct RecordingWatchdog {

  init(now: TimeInterval) {
    self.levelChangedAt = now
  }

  enum Verdict: Equatable {
    case recording
    case askApp
    case appStoppedRecording
    case appGone
  }

  private(set) var levelChangedAt: TimeInterval

  var isAwaitingReply: Bool {
    self.check != nil
  }

  static func isAppAlive(heartbeatAge: TimeInterval) -> Bool {
    heartbeatAge >= 0 && heartbeatAge < Self.aliveHeartbeatAge
  }

  mutating func poll(level: Float, now: TimeInterval, heartbeatAge: () -> TimeInterval) -> Verdict {
    if level != self.lastLevel {
      self.lastLevel = level
      self.levelChangedAt = now
      self.check = nil
      return .recording
    }
    guard let check else {
      guard now - self.levelChangedAt >= Self.stillLevelLimit else { return .recording }
      self.check = Check(askedAt: now)
      return .askApp
    }
    if let sessionRepliedAt = check.sessionRepliedAt {
      guard now - sessionRepliedAt >= Self.recordingReplyGrace else { return .recording }
      self.check = nil
      return .appStoppedRecording
    }
    guard now - check.askedAt >= Self.replyTimeout else { return .recording }
    guard Self.isAppAlive(heartbeatAge: heartbeatAge()) else {
      self.check = nil
      return .appGone
    }
    self.check = Check(askedAt: now)
    return .askApp
  }

  mutating func noteRecordingReply(at time: TimeInterval) {
    self.check = nil
    self.levelChangedAt = time
  }

  mutating func noteSessionReply(at time: TimeInterval) {
    guard var check, check.sessionRepliedAt == nil else { return }
    check.sessionRepliedAt = time
    self.check = check
  }

  private struct Check {
    let askedAt: TimeInterval
    var sessionRepliedAt: TimeInterval?
  }

  private static let stillLevelLimit: TimeInterval = 2
  private static let recordingReplyGrace: TimeInterval = 1.5
  private static let replyTimeout: TimeInterval = 4
  private static let aliveHeartbeatAge: TimeInterval = 5

  private var lastLevel: Float = 0
  private var check: Check?
}
