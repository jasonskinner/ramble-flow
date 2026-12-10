import AppKit
@testable import RambleCore
import XCTest

@MainActor
final class TextInserterTests: XCTestCase {
    // A private pasteboard, so tests never touch the real clipboard.
    private let pasteboard = NSPasteboard.withUniqueName()
    override func tearDown() async throws { pasteboard.releaseGlobally() }

    private func inserter(canPaste: Bool = true, onSend: @escaping () -> Void = {}) -> TextInserter {
        TextInserter(pasteboard: pasteboard, restoreDelay: .milliseconds(20), canPaste: { canPaste }, sendPaste: onSend)
    }

    func testPastesTextMarkedTransientThenRestoresEveryTypeAndItem() async throws {
        let a = NSPasteboardItem()
        a.setString("plain", forType: .string)
        a.setData(Data("<b>rich</b>".utf8), forType: .html)
        let b = NSPasteboardItem()
        b.setString("second", forType: .string)
        pasteboard.clearContents()
        pasteboard.writeObjects([a, b])

        var pasted: String?
        var types: [NSPasteboard.PasteboardType] = []
        try await inserter { [pasteboard] in
            pasted = pasteboard.string(forType: .string)
            types = pasteboard.types ?? []
        }.insert("dictated") {}

        XCTAssertEqual(pasted, "dictated")
        XCTAssertTrue(types.contains(TextInserter.transientType))
        let items = try XCTUnwrap(pasteboard.pasteboardItems)
        XCTAssertEqual(items.map { $0.string(forType: .string) }, ["plain", "second"])
        XCTAssertEqual(items[0].data(forType: .html), Data("<b>rich</b>".utf8))
    }

    func testEmptyClipboardStaysEmpty() async throws {
        pasteboard.clearContents()
        try await inserter().insert("dictated") {}
        XCTAssertNil(pasteboard.string(forType: .string))
    }

    func testDoesNotOverwriteSomethingCopiedMeanwhile() async throws {
        pasteboard.clearContents()
        pasteboard.setString("old", forType: .string)
        try await inserter { [pasteboard] in
            pasteboard.clearContents()
            pasteboard.setString("new copy", forType: .string)
        }.insert("dictated") {}
        XCTAssertEqual(pasteboard.string(forType: .string), "new copy")
    }

    func testWithoutAccessibilityLeavesTextOnClipboardAndThrows() async {
        var sent = false
        do {
            try await inserter(canPaste: false) { sent = true }.insert("dictated") {}
            XCTFail("expected an error")
        } catch {}
        XCTAssertFalse(sent)
        XCTAssertEqual(pasteboard.string(forType: .string), "dictated")
    }
}
