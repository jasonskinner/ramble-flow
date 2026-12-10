import AVFoundation
@testable import RambleCore
import XCTest

final class SampleConverterTests: XCTestCase {
    private func tone(rate: Double, channels: AVAudioChannelCount, seconds: Double) -> AVAudioPCMBuffer {
        let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: channels)!
        let frames = AVAudioFrameCount(rate * seconds)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames)!
        buffer.frameLength = frames
        for c in 0..<Int(channels) {
            for i in 0..<Int(frames) {
                buffer.floatChannelData![c][i] = 0.5 * sin(2 * .pi * 440 * Float(i) / Float(rate))
            }
        }
        return buffer
    }

    private func check(rate: Double, channels: AVAudioChannelCount, file: StaticString = #filePath, line: UInt = #line) throws {
        // Many small buffers, as the mic delivers them.
        let chunk = tone(rate: rate, channels: channels, seconds: 0.1)
        let converter = try XCTUnwrap(SampleConverter(from: chunk.format))
        var out: [Float] = []
        for _ in 0..<10 { out += converter.convert(chunk) }
        out += converter.flush()
        XCTAssertEqual(Double(out.count), 16_000, accuracy: 100, file: file, line: line)
        // Same pitch: 440 Hz crosses zero 880 times a second.
        let crossings = zip(out, out.dropFirst()).filter { ($0 < 0) != ($1 < 0) }.count
        XCTAssertEqual(Double(crossings), 880, accuracy: 25, file: file, line: line)
        XCTAssertGreaterThan(out.max() ?? 0, 0.3, file: file, line: line)
    }

    func test48kMono() throws { try check(rate: 48_000, channels: 1) }
    func test44kStereo() throws { try check(rate: 44_100, channels: 2) }
    func test16kPassthrough() throws { try check(rate: 16_000, channels: 1) }
    func test24kBluetooth() throws { try check(rate: 24_000, channels: 1) }
}

final class SilenceDetectorTests: XCTestCase {
    func testSilence() {
        XCTAssertTrue(SilenceDetector.isSilent([]))
        XCTAssertTrue(SilenceDetector.isSilent([Float](repeating: 0, count: 16_000)))
        XCTAssertTrue(SilenceDetector.isSilent([Float](repeating: 0.0005, count: 16_000)))
    }

    func testAShortSoundInALongSilenceIsHeard() {
        var samples = [Float](repeating: 0, count: 160_000)
        for i in 80_000..<81_600 { samples[i] = 0.05 }
        XCTAssertFalse(SilenceDetector.isSilent(samples))
    }
}
