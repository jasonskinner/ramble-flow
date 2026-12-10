import AVFoundation

public protocol AudioRecording: AnyObject {
    func start() async throws
    /// Ends the recording and returns 16 kHz mono samples.
    func stop() async -> [Float]
    func cancel() async
}

public enum AudioRecorderError: LocalizedError {
    case microphoneDenied, noInputDevice

    public var errorDescription: String? {
        switch self {
        case .microphoneDenied: "Microphone access is off"
        case .noInputDevice: "No microphone found"
        }
    }
}

/// Records the default input device. Builds a fresh engine per recording so switching mics just works.
public final class AudioRecorder: AudioRecording {
    /// Starting an audio device can block (notably Bluetooth), so it stays off the main thread.
    private let queue = DispatchQueue(label: "audio-recorder", qos: .userInteractive)
    private var engine: AVAudioEngine?
    private var configObserver: NSObjectProtocol?

    /// Guards the fields below, which the realtime tap also touches.
    private let lock = NSLock()
    private var samples: [Float] = []
    private var converter: SampleConverter?
    private var converterFormat: AVAudioFormat?

    public init() {}

    public func start() async throws {
        guard Permissions.hasMicrophone else { throw AudioRecorderError.microphoneDenied }
        try await onQueue {
            self.teardown()
            self.lock.withLock { self.samples = [] }
            try self.startEngine()
        }
    }

    public func stop() async -> [Float] {
        (try? await onQueue {
            self.teardown()
            return self.lock.withLock {
                let tail = self.converter?.flush() ?? []
                let result = self.samples + tail
                self.resetBuffers()
                return result
            }
        }) ?? []
    }

    public func cancel() async {
        try? await onQueue {
            self.teardown()
            self.lock.withLock { self.resetBuffers() }
        }
    }

    private func resetBuffers() {
        samples = []
        converter = nil
        converterFormat = nil
    }

    private func startEngine() throws {
        let engine = AVAudioEngine()
        let input = engine.inputNode
        guard input.outputFormat(forBus: 0).sampleRate > 0 else { throw AudioRecorderError.noInputDevice }
        // nil format: take whatever the hardware delivers, then resample ourselves.
        input.installTap(onBus: 0, bufferSize: 1024, format: nil) { [weak self] buffer, _ in
            self?.append(buffer)
        }
        self.engine = engine
        // e.g. AirPods connecting mid-sentence: carry on with the new device.
        configObserver = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: engine, queue: nil
        ) { [weak self, weak engine] _ in
            self?.queue.async {
                guard let self, let engine, self.engine === engine, !engine.isRunning else { return }
                Log.audio.info("Audio device changed; restarting")
                self.teardown()
                do { try self.startEngine() } catch {
                    Log.audio.error("Restart failed: \(error.localizedDescription, privacy: .public)")
                }
            }
        }
        do { try engine.start() } catch {
            teardown()
            throw error
        }
    }

    private func teardown() {
        if let configObserver { NotificationCenter.default.removeObserver(configObserver) }
        configObserver = nil
        engine?.inputNode.removeTap(onBus: 0)
        engine?.stop()
        engine = nil
    }

    private func append(_ buffer: AVAudioPCMBuffer) {
        lock.withLock {
            if converterFormat != buffer.format {
                samples += converter?.flush() ?? []
                converter = SampleConverter(from: buffer.format)
                converterFormat = buffer.format
            }
            samples += converter?.convert(buffer) ?? []
        }
    }

    private func onQueue<T>(_ work: @escaping () throws -> T) async throws -> T {
        try await withCheckedThrowingContinuation { continuation in
            queue.async { continuation.resume(with: Result(catching: work)) }
        }
    }
}
