import Foundation

/// Tidies Whisper's raw output.
public enum TranscriptNormalizer {
    /// Markers Whisper emits for non-speech. A fixed list, so dictated brackets survive.
    private static let markers = #"(?i)[\[(]\s*(blank[_ ]audio|silence|no audio|inaudible|music)\s*[\])]"#

    public static func normalize(_ text: String) -> String {
        text.replacingOccurrences(of: markers, with: " ", options: .regularExpression)
            .replacingOccurrences(of: #"[ \t]{2,}"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

/// Whisper invents phrases like "Thank you." for silent audio, so silence never reaches it.
public enum SilenceDetector {
    /// About -54 dBFS over the loudest 100 ms: below quiet speech, above typical mic noise.
    public static let threshold: Float = 0.002

    public static func isSilent(_ samples: [Float], windowSize: Int = 1600) -> Bool {
        var start = 0
        while start < samples.count {
            let window = samples[start..<min(start + windowSize, samples.count)]
            let rms = (window.reduce(0) { $0 + $1 * $1 } / Float(window.count)).squareRoot()
            if rms >= threshold { return false }
            start += windowSize
        }
        return true
    }
}
