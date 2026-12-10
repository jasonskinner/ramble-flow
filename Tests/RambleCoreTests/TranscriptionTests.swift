@testable import RambleCore
import XCTest

final class TranscriptNormalizerTests: XCTestCase {
    func testTrims() { XCTAssertEqual(TranscriptNormalizer.normalize("  Hello there. \n"), "Hello there.") }
    func testRemovesNonSpeechMarkers() {
        XCTAssertEqual(TranscriptNormalizer.normalize("[BLANK_AUDIO]"), "")
        XCTAssertEqual(TranscriptNormalizer.normalize("Hello (silence) there"), "Hello there")
    }
    func testKeepsDictatedBrackets() {
        XCTAssertEqual(TranscriptNormalizer.normalize("Use array[0] (the first)"), "Use array[0] (the first)")
    }
}

final class WhisperModelStoreTests: XCTestCase {
    private let base = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    override func tearDown() { try? FileManager.default.removeItem(at: base) }

    func testRoundTrip() throws {
        let store = WhisperModelStore(base: base)
        XCTAssertNil(store.installedFolder(for: .baseEn))
        let folder = base.appending(path: "a model")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try store.markInstalled(.baseEn, at: folder)
        XCTAssertEqual(store.installedFolder(for: .baseEn)?.path, folder.path)
        XCTAssertNil(store.installedFolder(for: .smallEn))
        store.forget(.baseEn)
        XCTAssertNil(store.installedFolder(for: .baseEn))
    }

    func testDeletedFolderIsNotInstalled() throws {
        let store = WhisperModelStore(base: base)
        try store.markInstalled(.baseEn, at: base.appending(path: "gone"))
        XCTAssertNil(store.installedFolder(for: .baseEn))
    }
}

final class SettingsStoreTests: XCTestCase {
    func testDefaultsAndRoundTrip() {
        let name = UUID().uuidString
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        let settings = SettingsStore(defaults: defaults)
        XCTAssertEqual(settings.hotkeys, [.rightOption, .rightCommand])
        XCTAssertEqual(settings.whisperModel, .baseEn)
        settings.hotkeys = [.leftControl]
        settings.whisperModel = .largeV3Turbo
        XCTAssertEqual(settings.hotkeys, [.leftControl])
        XCTAssertEqual(settings.whisperModel, .largeV3Turbo)
        settings.hotkeys = []
        XCTAssertEqual(settings.hotkeys, SettingsStore.defaultHotkeys, "dictation must always have a key")
        defaults.set("nonsense", forKey: "whisperModel")
        XCTAssertEqual(settings.whisperModel, .baseEn)
    }
}
