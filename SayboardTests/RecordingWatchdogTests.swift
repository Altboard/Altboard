import Foundation
import Testing
@testable import Sayboard

private let start: TimeInterval = 1_000
private let changedAt: TimeInterval = 1_000.125
private let askedAt: TimeInterval = 1_002.125
private let pollInterval: TimeInterval = 0.05
private let level: Float = 0.4

private func staleHeartbeatAge() -> TimeInterval {
  60
}

private func freshHeartbeatAge() -> TimeInterval {
  1
}

@Suite("RecordingWatchdog")
struct RecordingWatchdogTests {

  @Test
  func `a level that keeps changing never asks the app`() {
    var watchdog = RecordingWatchdog(now: start)

    for tick in 1...200 {
      let level: Float = tick.isMultiple(of: 2) ? 0.2 : 0.3
      let verdict = watchdog.poll(level: level, now: start + Double(tick) * pollInterval, heartbeatAge: staleHeartbeatAge)
      #expect(verdict == .recording)
    }
  }

  @Test
  func `a level held for two seconds asks the app`() {
    var watchdog = self.watchdogWithLevelSet()

    #expect(watchdog.poll(level: level, now: askedAt - 0.0625, heartbeatAge: staleHeartbeatAge) == .recording)
    #expect(watchdog.poll(level: level, now: askedAt, heartbeatAge: staleHeartbeatAge) == .askApp)
    #expect(watchdog.isAwaitingReply)
  }

  @Test
  func `a check asks the app once, not on every poll`() {
    var watchdog = self.watchdogAskingApp()

    var tick = askedAt + pollInterval
    while tick < askedAt + 3.9 {
      #expect(watchdog.poll(level: level, now: tick, heartbeatAge: staleHeartbeatAge) == .recording)
      tick += pollInterval
    }
  }

  @Test
  func `a recording reply keeps the dictation and restarts the two-second wait`() {
    var watchdog = self.watchdogAskingApp()
    let repliedAt = askedAt + 0.125
    watchdog.noteRecordingReply(at: repliedAt)

    #expect(!watchdog.isAwaitingReply)
    #expect(watchdog.poll(level: level, now: repliedAt + 1.9375, heartbeatAge: staleHeartbeatAge) == .recording)
    #expect(watchdog.poll(level: level, now: repliedAt + 2, heartbeatAge: staleHeartbeatAge) == .askApp)
  }

  @Test
  func `a recording reply between checks restarts the two-second wait`() {
    var watchdog = self.watchdogWithLevelSet()
    watchdog.noteRecordingReply(at: changedAt + 1)

    #expect(watchdog.poll(level: level, now: askedAt, heartbeatAge: staleHeartbeatAge) == .recording)
    #expect(watchdog.poll(level: level, now: changedAt + 3, heartbeatAge: staleHeartbeatAge) == .askApp)
  }

  @Test
  func `a meter pinned at full scale stays recording while the app confirms it`() {
    var watchdog = RecordingWatchdog(now: start)
    var tick = start

    while tick < start + 60 {
      tick += pollInterval
      let verdict = watchdog.poll(level: 1, now: tick, heartbeatAge: staleHeartbeatAge)
      #expect(verdict == .recording || verdict == .askApp)
      if verdict == .askApp {
        watchdog.noteSessionReply(at: tick + 0.01)
        watchdog.noteRecordingReply(at: tick + 0.02)
      }
    }
  }

  @Test
  func `a session reply without a recording reply means the app stopped recording`() {
    var watchdog = self.watchdogAskingApp()
    let repliedAt = askedAt + 0.125
    watchdog.noteSessionReply(at: repliedAt)

    #expect(watchdog.poll(level: level, now: repliedAt + 1.4375, heartbeatAge: staleHeartbeatAge) == .recording)
    #expect(watchdog.isAwaitingReply)
    #expect(watchdog.poll(level: level, now: repliedAt + 1.5, heartbeatAge: staleHeartbeatAge) == .appStoppedRecording)
    #expect(!watchdog.isAwaitingReply)
  }

  @Test
  func `a session reply just before the reply deadline still gets its full wait`() {
    var watchdog = self.watchdogAskingApp()
    let repliedAt = askedAt + 3.75
    watchdog.noteSessionReply(at: repliedAt)

    #expect(watchdog.poll(level: level, now: askedAt + 4, heartbeatAge: staleHeartbeatAge) == .recording)
    #expect(watchdog.poll(level: level, now: repliedAt + 1.5, heartbeatAge: staleHeartbeatAge) == .appStoppedRecording)
  }

  @Test
  func `a recording reply that follows the session reply keeps the dictation`() {
    var watchdog = self.watchdogAskingApp()
    watchdog.noteSessionReply(at: askedAt + 0.125)
    watchdog.noteRecordingReply(at: askedAt + 0.25)

    #expect(watchdog.poll(level: level, now: askedAt + 1.75, heartbeatAge: staleHeartbeatAge) == .recording)
  }

  @Test
  func `a recording reply that overtakes the session reply keeps the dictation`() {
    var watchdog = self.watchdogAskingApp()
    watchdog.noteRecordingReply(at: askedAt + 0.125)
    watchdog.noteSessionReply(at: askedAt + 0.25)

    #expect(watchdog.poll(level: level, now: askedAt + 1.75, heartbeatAge: staleHeartbeatAge) == .recording)
  }

  @Test
  func `no reply and a stale heartbeat mean the app is gone`() {
    var watchdog = self.watchdogAskingApp()

    #expect(watchdog.poll(level: level, now: askedAt + 3.9375, heartbeatAge: staleHeartbeatAge) == .recording)
    #expect(watchdog.poll(level: level, now: askedAt + 4, heartbeatAge: staleHeartbeatAge) == .appGone)
  }

  @Test
  func `no reply but a fresh heartbeat asks again instead of giving up`() {
    var watchdog = self.watchdogAskingApp()
    let decidedAt = askedAt + 4

    #expect(watchdog.poll(level: level, now: decidedAt, heartbeatAge: freshHeartbeatAge) == .askApp)
    #expect(watchdog.poll(level: level, now: decidedAt + 3.9375, heartbeatAge: staleHeartbeatAge) == .recording)
    #expect(watchdog.poll(level: level, now: decidedAt + 4, heartbeatAge: staleHeartbeatAge) == .appGone)
  }

  @Test
  func `a level change during a check cancels it`() {
    var watchdog = self.watchdogAskingApp()
    watchdog.noteSessionReply(at: askedAt + 0.0625)
    let movedAt = askedAt + 0.125

    #expect(watchdog.poll(level: 0.5, now: movedAt, heartbeatAge: staleHeartbeatAge) == .recording)
    #expect(!watchdog.isAwaitingReply)
    #expect(watchdog.poll(level: 0.5, now: movedAt + 1.5, heartbeatAge: staleHeartbeatAge) == .recording)
    #expect(watchdog.poll(level: 0.5, now: movedAt + 2, heartbeatAge: staleHeartbeatAge) == .askApp)
  }

  @Test
  func `a session reply with no check pending does not count for the next check`() {
    var watchdog = self.watchdogWithLevelSet()
    watchdog.noteSessionReply(at: changedAt + 1)

    #expect(watchdog.poll(level: level, now: askedAt, heartbeatAge: staleHeartbeatAge) == .askApp)
    #expect(watchdog.poll(level: level, now: askedAt + 1.5, heartbeatAge: staleHeartbeatAge) == .recording)
    #expect(watchdog.poll(level: level, now: askedAt + 4, heartbeatAge: staleHeartbeatAge) == .appGone)
  }

  @Test
  func `a heartbeat younger than five seconds proves the app alive`() {
    #expect(RecordingWatchdog.isAppAlive(heartbeatAge: 0))
    #expect(RecordingWatchdog.isAppAlive(heartbeatAge: 4.9375))
    #expect(!RecordingWatchdog.isAppAlive(heartbeatAge: 5))
  }

  @Test
  func `a heartbeat from the future, after the clock was set back, proves nothing`() {
    #expect(!RecordingWatchdog.isAppAlive(heartbeatAge: -1))
  }

  private func watchdogWithLevelSet() -> RecordingWatchdog {
    var watchdog = RecordingWatchdog(now: start)
    _ = watchdog.poll(level: level, now: changedAt, heartbeatAge: staleHeartbeatAge)
    return watchdog
  }

  private func watchdogAskingApp() -> RecordingWatchdog {
    var watchdog = self.watchdogWithLevelSet()
    _ = watchdog.poll(level: level, now: askedAt, heartbeatAge: staleHeartbeatAge)
    return watchdog
  }
}
