import Foundation
import WhisperKit

public actor LocalWhisperEngine: TranscriptionEngine {
    public enum EngineError: LocalizedError {
        case notReady
        public var errorDescription: String? { "The speech model isn't loaded yet" }
    }

    private let model: WhisperModel
    private let store: WhisperModelStore
    private var whisper: WhisperKit?

    public init(model: WhisperModel, store: WhisperModelStore = .init()) {
        self.model = model
        self.store = store
    }

    public func prepare() async throws {
        guard whisper == nil else { return }
        let started = ContinuousClock.now
        let folder = try await modelFolder()
        do {
            let loaded = try await WhisperKit(WhisperKitConfig(
                downloadBase: store.base,
                modelFolder: folder.path(percentEncoded: false),
                tokenizerFolder: store.base,
                verbose: false,
                load: true,
                download: false
            ))
            // The first inference is slow; spend it now rather than on the first dictation.
            _ = try await run(loaded, [Float](repeating: 0, count: 16_000))
            whisper = loaded
        } catch {
            // The files may be damaged: check them against the server on the next try.
            store.forget(model)
            throw error
        }
        Log.engine.info("Loaded \(self.model.rawValue, privacy: .public) in \(String(describing: ContinuousClock.now - started), privacy: .public)")
    }

    public func transcribe(_ samples: [Float]) async throws -> String {
        guard let whisper else { throw EngineError.notReady }
        return try await run(whisper, samples)
    }

    private func modelFolder() async throws -> URL {
        if let installed = store.installedFolder(for: model) { return installed }
        Log.engine.info("Downloading \(self.model.rawValue, privacy: .public)")
        let folder = try await WhisperKit.download(variant: model.folderName, downloadBase: store.base)
        try store.markInstalled(model, at: folder)
        return folder
    }

    private func run(_ whisper: WhisperKit, _ samples: [Float]) async throws -> String {
        let options = DecodingOptions(
            language: "en",
            skipSpecialTokens: true,
            withoutTimestamps: true,
            // The default (1 s) drops the last second of audio, and all of a shorter clip.
            windowClipTime: 0,
            chunkingStrategy: .vad
        )
        let results = try await whisper.transcribe(audioArray: samples, decodeOptions: options)
        return TranscriptNormalizer.normalize(results.map(\.text).joined(separator: " "))
    }
}
