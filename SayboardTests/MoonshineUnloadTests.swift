import Foundation
import MoonshineVoice
import os
import Testing
@testable import Sayboard

@Suite("MoonshineTranscriptionService.unloadModel")
@MainActor
struct MoonshineUnloadTests {

  @Test(.timeLimit(.minutes(1)))
  func `unloading mid-decode keeps the transcriber open until the decode returns`() async throws {
    let probe = TranscriberProbe()
    let service = MoonshineTranscriptionService { _, _ in BlockingTranscriber(probe: probe) }
    await service.loadModel(from: "/unused", archName: "tiny")
    try #require(service.loadState == .loaded)

    let decode = Task { await service.transcribe(audioSamples: [0, 0, 0]) }
    while !probe.isDecoding {
      try await Task.sleep(for: .milliseconds(5))
    }
    service.unloadModel()

    #expect(!probe.wasClosedDuringDecode)
    #expect(!probe.isReleased)
    probe.finishDecode()
    _ = await decode.value
    #expect(probe.isReleased)
  }

  @Test
  func `unloading an idle model releases its transcriber at once`() async throws {
    let probe = TranscriberProbe()
    let service = MoonshineTranscriptionService { _, _ in BlockingTranscriber(probe: probe) }
    await service.loadModel(from: "/unused", archName: "tiny")
    try #require(service.loadState == .loaded)

    service.unloadModel()

    #expect(probe.isReleased)
  }
}

private final class TranscriberProbe: Sendable {

  var isDecoding: Bool {
    self.state.withLock { $0.decoding }
  }

  var wasClosedDuringDecode: Bool {
    self.state.withLock { $0.closedDuringDecode }
  }

  var isReleased: Bool {
    self.state.withLock { $0.released }
  }

  func decode() {
    self.state.withLock { $0.decoding = true }
    self.decodeGate.wait()
    self.state.withLock { $0.decoding = false }
  }

  func finishDecode() {
    self.decodeGate.signal()
  }

  func noteClose() {
    self.state.withLock { state in
      if state.decoding { state.closedDuringDecode = true }
    }
  }

  func noteRelease() {
    self.state.withLock { $0.released = true }
  }

  private struct State {
    var decoding = false
    var closedDuringDecode = false
    var released = false
  }

  private let state = OSAllocatedUnfairLock(initialState: State())
  private let decodeGate = DispatchSemaphore(value: 0)
}

private final class BlockingTranscriber: MoonshineTranscribing {

  init(probe: TranscriberProbe) {
    self.probe = probe
  }

  deinit {
    self.probe.noteRelease()
  }

  func transcribeWithoutStreaming(audioData _: [Float], sampleRate _: Int32, flags _: UInt32) throws -> Transcript {
    self.probe.decode()
    return Transcript(lines: [])
  }

  func close() {
    self.probe.noteClose()
  }

  private let probe: TranscriberProbe
}
