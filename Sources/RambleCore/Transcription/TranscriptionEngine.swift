public protocol TranscriptionEngine: Sendable {
    /// Gets ready for a fast first transcription (download, load, warm up).
    func prepare() async throws
    /// Transcribes 16 kHz mono audio. Returns an empty string if there was no speech.
    func transcribe(_ samples: [Float]) async throws -> String
}
