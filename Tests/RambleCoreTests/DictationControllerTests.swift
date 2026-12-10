@testable import RambleCore
import XCTest

private struct Boom: LocalizedError { var errorDescription: String? { "boom" } }

private final class FakeRecorder: AudioRecording, @unchecked Sendable {
    var samples = [Float](repeating: 0.1, count: 16_000)
    var startDelay: Duration = .zero
    var startError: Error?
    var log: [String] = []
    func start() async throws {
        try? await Task.sleep(for: startDelay)
        if let startError { throw startError }
        log.append("start")
    }
    func stop() async -> [Float] { log.append("stop"); return samples }
    func cancel() async { log.append("cancel") }
}

private actor FakeEngine: TranscriptionEngine {
    var replies: [(text: String, delay: Duration)]
    var prepareError: Error?
    var transcribeError: Error?
    private(set) var calls = 0
    init(_ replies: [(String, Duration)] = [("hello", .zero)]) { self.replies = replies.map { (text: $0.0, delay: $0.1) } }
    func set(prepareError: Error?) { self.prepareError = prepareError }
    func set(transcribeError: Error?) { self.transcribeError = transcribeError }
    func prepare() async throws { if let prepareError { throw prepareError } }
    func transcribe(_: [Float]) async throws -> String {
        calls += 1
        if let transcribeError { throw transcribeError }
        let reply = replies.count > 1 ? replies.removeFirst() : replies[0]
        try? await Task.sleep(for: reply.delay)
        return reply.text
    }
}

@MainActor
private final class FakeInserter: TextInserting {
    var inserted: [String] = []
    func insert(_ text: String, onPaste: () -> Void) async throws { inserted.append(text); onPaste() }
}

@MainActor
final class DictationControllerTests: XCTestCase {
    private let state = AppState()
    private let recorder = FakeRecorder()
    private let inserter = FakeInserter()

    private func make(_ engine: FakeEngine = FakeEngine(), max: Duration = .seconds(60)) async -> DictationController {
        state.hasMicrophone = true
        state.hasAccessibility = true
        let controller = DictationController(state: state, recorder: recorder, engine: engine, inserter: inserter,
                                             tail: .zero, maxRecording: max)
        await controller.loadModel()
        return controller
    }

    private func wait(_ what: String, file: StaticString = #filePath, line: UInt = #line, until done: () async -> Bool) async {
        for _ in 0..<400 {
            if await done() { return }
            try? await Task.sleep(for: .milliseconds(5))
        }
        XCTFail("timed out: \(what)", file: file, line: line)
    }

    private func settle() async { try? await Task.sleep(for: .milliseconds(60)) }

    func testDictationIsInsertedAndTimed() async {
        let controller = await make()
        var timings: StageTimings?
        controller.onTimings = { timings = $0 }
        controller.handle(.start)
        await wait("recording") { state.status == .recording }
        controller.handle(.finish)
        await wait("inserted") { inserter.inserted == ["hello"] }
        await wait("idle") { state.status == .idle }
        XCTAssertGreaterThan(timings?.total ?? 0, 0)
    }

    func testReleaseWhileMicIsStillStarting() async {
        recorder.startDelay = .milliseconds(50)
        let controller = await make()
        controller.handle(.start)
        controller.handle(.finish)
        await wait("inserted") { inserter.inserted == ["hello"] }
        XCTAssertEqual(recorder.log, ["start", "stop"])
    }

    func testCancelInsertsNothing() async {
        let controller = await make()
        controller.handle(.start)
        controller.handle(.cancel)
        await wait("cancelled") { recorder.log == ["start", "cancel"] }
        await wait("idle") { state.status == .idle }
        XCTAssertEqual(inserter.inserted, [])
    }

    func testBackToBackDictationsKeepTheirOrder() async {
        let controller = await make(FakeEngine([("first", .milliseconds(80)), ("second", .zero)]))
        for _ in 0..<2 { controller.handle(.start); controller.handle(.finish) }
        await wait("both") { inserter.inserted.count == 2 }
        XCTAssertEqual(inserter.inserted, ["first", "second"])
    }

    func testSilenceNeverReachesTheEngine() async {
        recorder.samples = [Float](repeating: 0, count: 16_000)
        let engine = FakeEngine()
        let controller = await make(engine)
        controller.handle(.start)
        controller.handle(.finish)
        await wait("stopped") { recorder.log == ["start", "stop"] }
        await settle()
        let calls = await engine.calls
        XCTAssertEqual(calls, 0)
        XCTAssertEqual(state.status, .idle)
    }

    func testEmptyTranscriptIsNotPasted() async {
        let engine = FakeEngine([("", .zero)])
        let controller = await make(engine)
        controller.handle(.start)
        controller.handle(.finish)
        await wait("transcribed") { await engine.calls == 1 }
        await wait("idle") { state.status == .idle }
        XCTAssertEqual(inserter.inserted, [])
    }

    func testMicFailureShowsAnErrorAndTheNextTryWorks() async {
        recorder.startError = Boom()
        let controller = await make()
        controller.handle(.start)
        controller.handle(.finish)
        await wait("error") { state.status == .error("boom") }
        recorder.startError = nil
        controller.handle(.start)
        controller.handle(.finish)
        await wait("inserted") { inserter.inserted == ["hello"] }
        await wait("idle") { state.status == .idle }
    }

    func testTranscriptionFailureShowsAnError() async {
        let engine = FakeEngine()
        await engine.set(transcribeError: Boom())
        let controller = await make(engine)
        controller.handle(.start)
        controller.handle(.finish)
        await wait("error") { state.status == .error("boom") }
    }

    func testNothingIsRecordedUntilTheModelLoads() async {
        let engine = FakeEngine()
        await engine.set(prepareError: Boom())
        let controller = await make(engine)
        guard case .error = state.status else { return XCTFail("\(state.status)") }
        controller.handle(.start)
        await settle()
        XCTAssertEqual(recorder.log, [])
        await engine.set(prepareError: nil)
        await controller.loadModel()
        XCTAssertEqual(state.status, .idle)
    }

    func testARunawayRecordingIsFinishedAutomatically() async {
        let controller = await make(max: .milliseconds(50))
        controller.handle(.start)
        await wait("inserted") { inserter.inserted == ["hello"] }
        XCTAssertFalse(state.isRecording)
    }

    func testMissingPermissionIsShown() async {
        _ = await make()
        state.hasAccessibility = false
        XCTAssertEqual(state.status, .needsPermission)
    }
}
