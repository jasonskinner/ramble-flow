import Foundation

public struct StageTimings: Equatable, Sendable {
    public var record: TimeInterval = 0
    public var transcribe: TimeInterval = 0
    public var insert: TimeInterval = 0
    /// Key release to paste: the delay the user feels.
    public var total: TimeInterval = 0
}

/// The pipeline: record → transcribe → insert.
@MainActor
public final class DictationController {
    private let state: AppState
    private let recorder: AudioRecording
    private let engine: TranscriptionEngine
    private let inserter: TextInserting
    private let tail: Duration
    private let maxRecording: Duration

    public var onTimings: ((StageTimings) -> Void)?

    private enum Command { case hotkey(HotkeyStateMachine.Action), timeLimit(session: Int) }
    private let commands: AsyncStream<Command>.Continuation
    private var loop: Task<Void, Never>?
    private var lastJob: Task<Void, Never>?
    private var recordingStarted = ContinuousClock.now
    private var session = 0

    /// - Parameter tail: keeps recording briefly after release, because the mic delivers audio in
    ///   ~100 ms buffers and stopping at once would clip the last word.
    public init(
        state: AppState, recorder: AudioRecording, engine: TranscriptionEngine, inserter: TextInserting,
        tail: Duration = .milliseconds(120), maxRecording: Duration = .seconds(300)
    ) {
        self.state = state
        self.recorder = recorder
        self.engine = engine
        self.inserter = inserter
        self.tail = tail
        self.maxRecording = maxRecording
        let (stream, continuation) = AsyncStream.makeStream(of: Command.self)
        commands = continuation
        // One consumer, so a release can't overtake a press whose mic is still starting up.
        loop = Task { [weak self] in
            for await command in stream { await self?.process(command) }
        }
    }

    deinit { commands.finish() }

    public func handle(_ action: HotkeyStateMachine.Action) { commands.yield(.hotkey(action)) }

    public func loadModel() async {
        state.modelState = .loading
        do {
            try await engine.prepare()
            state.modelState = .ready
        } catch {
            Log.engine.error("Model load failed: \(error.localizedDescription, privacy: .public)")
            state.modelState = .failed("Couldn't load the speech model: \(error.localizedDescription)")
        }
    }

    private func process(_ command: Command) async {
        switch command {
        case .hotkey(.start): await start()
        case .hotkey(.finish): await finish()
        case .hotkey(.cancel): await cancel()
        case let .timeLimit(session): if session == self.session { await finish() }
        }
    }

    private func start() async {
        guard !state.isRecording, state.modelState == .ready else { return }
        state.lastError = nil
        state.isRecording = true
        recordingStarted = .now
        session += 1
        do {
            try await recorder.start()
            Log.audio.info("Mic started in \((ContinuousClock.now - self.recordingStarted).seconds * 1000, format: .fixed(precision: 0)) ms")
        } catch {
            state.isRecording = false
            fail(error)
            return
        }
        Task { [session, maxRecording, commands] in
            try? await Task.sleep(for: maxRecording)
            commands.yield(.timeLimit(session: session))
        }
    }

    private func cancel() async {
        guard state.isRecording else { return }
        await recorder.cancel()
        state.isRecording = false
    }

    private func finish() async {
        guard state.isRecording else { return }
        let released = ContinuousClock.now
        try? await Task.sleep(for: tail)
        let samples = await recorder.stop()
        state.isRecording = false
        guard !SilenceDetector.isSilent(samples) else {
            Log.audio.info("No speech detected")
            return
        }

        var timings = StageTimings()
        timings.record = (released - recordingStarted).seconds
        state.pendingJobs += 1
        // Chained so that back-to-back dictations are inserted in the order they were spoken.
        lastJob = Task { [previous = lastJob] in
            await previous?.value
            await transcribeAndInsert(samples, released: released, timings: timings)
            state.pendingJobs -= 1
        }
    }

    private func transcribeAndInsert(_ samples: [Float], released: ContinuousClock.Instant, timings: StageTimings) async {
        var timings = timings
        do {
            var mark = ContinuousClock.now
            let text = try await engine.transcribe(samples)
            timings.transcribe = (ContinuousClock.now - mark).seconds
            guard !text.isEmpty else { return }

            mark = .now
            try await inserter.insert(text) {
                timings.insert = (ContinuousClock.now - mark).seconds
                timings.total = (ContinuousClock.now - released).seconds
                report(timings)
            }
        } catch {
            fail(error)
        }
    }

    private func report(_ t: StageTimings) {
        Log.timing.info("record \(t.record, format: .fixed(precision: 2))s | transcribe \(t.transcribe * 1000, format: .fixed(precision: 0)) ms | insert \(t.insert * 1000, format: .fixed(precision: 0)) ms | release-to-text \(t.total * 1000, format: .fixed(precision: 0)) ms")
        onTimings?(t)
    }

    private func fail(_ error: Error) {
        Log.app.error("Dictation failed: \(error.localizedDescription, privacy: .public)")
        state.lastError = error.localizedDescription
    }
}

extension Duration {
    var seconds: Double { Double(components.seconds) + Double(components.attoseconds) / 1e18 }
}
