import AVFoundation
@testable import RambleCore
import XCTest

/// Real speech through the real model: `make test-integration`.
final class WhisperIntegrationTests: XCTestCase {
    private static let engine = LocalWhisperEngine(model: .baseEn)

    override func setUp() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["RAMBLE_INTEGRATION"] == "1", "run `make test-integration`")
        try await Self.engine.prepare()
    }

    private func speak(_ text: String) throws -> [Float] {
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).aiff")
        defer { try? FileManager.default.removeItem(at: url) }
        let say = Process()
        say.executableURL = URL(filePath: "/usr/bin/say")
        say.arguments = ["-o", url.path, text]
        try say.run()
        say.waitUntilExit()
        let file = try AVAudioFile(forReading: url)
        let buffer = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)))
        try file.read(into: buffer)
        let converter = try XCTUnwrap(SampleConverter(from: buffer.format))
        return converter.convert(buffer) + converter.flush()
    }

    private func words(_ text: String) -> String {
        text.lowercased().filter { $0.isLetter || $0 == " " }
    }

    func testSentenceUnderOneSecond() async throws {
        let samples = try speak("The quick brown fox jumps over the lazy dog.")
        let start = ContinuousClock.now
        let text = try await Self.engine.transcribe(samples)
        let elapsed = (ContinuousClock.now - start).seconds
        print("INTEGRATION transcribe \(Double(samples.count) / 16_000)s audio in \(elapsed)s")
        XCTAssertEqual(words(text), "the quick brown fox jumps over the lazy dog")
        XCTAssertLessThan(elapsed, 1)
    }

    /// WhisperKit's defaults drop clips shorter than a second.
    func testVeryShortClip() async throws {
        let samples = try speak("Hello.")
        print("INTEGRATION short clip \(Double(samples.count) / 16_000)s")
        let text = try await Self.engine.transcribe(samples)
        XCTAssertTrue(words(text).contains("hello"), text)
    }

    /// Longer than Whisper's 30-second window: both ends must survive.
    func testLongClip() async throws {
        // Varied on purpose: Whisper collapses repeated sentences.
        let samples = try speak("""
        Elephants are first. On Monday morning I drove to the office and parked beside the old library. \
        My colleague Sarah had already made coffee, so we sat down to review the budget for next quarter. \
        The numbers looked better than expected, although travel costs had doubled since the summer. \
        After lunch we called the supplier in Chicago to ask about a late delivery of printer paper. \
        They apologized and promised to send everything by Thursday at no extra charge. \
        In the evening I cooked pasta with tomatoes, watched a documentary about volcanoes, and went to bed early. \
        The last word is pineapple.
        """)
        XCTAssertGreaterThan(samples.count, 30 * 16_000)
        let text = words(try await Self.engine.transcribe(samples))
        print("INTEGRATION long clip \(Double(samples.count) / 16_000)s: \(text)")
        for word in ["elephants", "library", "budget", "summer", "chicago", "thursday", "volcanoes"] {
            XCTAssertTrue(text.contains(word), "lost: \(word)")
        }
        XCTAssertTrue(text.contains("pineapple"), text)
    }
}
