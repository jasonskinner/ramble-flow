import AVFoundation

/// Converts mic buffers in any format to the 16 kHz mono floats Whisper expects.
/// Stateful: one instance per continuous stream in a single input format.
final class SampleConverter {
    static let sampleRate = 16_000.0

    private let converter: AVAudioConverter
    private let output = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: sampleRate, channels: 1, interleaved: false)!

    init?(from input: AVAudioFormat) {
        guard let converter = AVAudioConverter(from: input, to: output) else { return nil }
        self.converter = converter
    }

    func convert(_ buffer: AVAudioPCMBuffer) -> [Float] { run(buffer) }

    /// Drains the audio still held inside the resampler.
    func flush() -> [Float] { run(nil) }

    private func run(_ input: AVAudioPCMBuffer?) -> [Float] {
        let ratio = Self.sampleRate / converter.inputFormat.sampleRate
        let capacity = AVAudioFrameCount(Double(input?.frameLength ?? 0) * ratio) + 1024
        guard let out = AVAudioPCMBuffer(pcmFormat: output, frameCapacity: capacity) else { return [] }
        var pending = input
        var error: NSError?
        converter.convert(to: out, error: &error) { _, status in
            if let buffer = pending {
                pending = nil
                status.pointee = .haveData
                return buffer
            }
            status.pointee = input == nil ? .endOfStream : .noDataNow
            return nil
        }
        if let error {
            Log.audio.error("Conversion failed: \(error.localizedDescription, privacy: .public)")
            return []
        }
        return Array(UnsafeBufferPointer(start: out.floatChannelData![0], count: Int(out.frameLength)))
    }
}
