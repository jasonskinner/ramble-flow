import AppKit

@MainActor
public protocol TextInserting: AnyObject {
    /// Inserts text at the cursor. `onPaste` fires when the paste is sent; the call returns
    /// later, once the clipboard is restored.
    func insert(_ text: String, onPaste: () -> Void) async throws
}

public enum TextInserterError: LocalizedError {
    case accessibilityDenied
    public var errorDescription: String? { "Accessibility access is off, so the text was left on your clipboard" }
}

/// Pastes via the clipboard, then puts the user's clipboard back.
@MainActor
public final class TextInserter: TextInserting {
    /// Clipboard managers that follow nspasteboard.org skip items with this type.
    static let transientType = NSPasteboard.PasteboardType("org.nspasteboard.TransientType")

    private let pasteboard: NSPasteboard
    private let restoreDelay: Duration
    private let canPaste: () -> Bool
    private let sendPaste: () -> Void

    /// `restoreDelay`: Electron apps (Slack, VS Code) read the clipboard late.
    public init(
        pasteboard: NSPasteboard = .general,
        restoreDelay: Duration = .milliseconds(300),
        canPaste: @escaping () -> Bool = { Permissions.hasAccessibility },
        sendPaste: @escaping () -> Void = TextInserter.postCommandV
    ) {
        self.pasteboard = pasteboard
        self.restoreDelay = restoreDelay
        self.canPaste = canPaste
        self.sendPaste = sendPaste
    }

    public func insert(_ text: String, onPaste: () -> Void) async throws {
        guard canPaste() else {
            pasteboard.clearContents()
            pasteboard.setString(text, forType: .string)
            throw TextInserterError.accessibilityDenied
        }
        let saved = snapshot()
        let item = NSPasteboardItem()
        item.setString(text, forType: .string)
        item.setData(Data(), forType: Self.transientType)
        pasteboard.clearContents()
        pasteboard.writeObjects([item])
        let ourChange = pasteboard.changeCount

        sendPaste()
        onPaste()

        try? await Task.sleep(for: restoreDelay)
        // If the user copied something meanwhile, theirs wins.
        guard pasteboard.changeCount == ourChange else { return }
        pasteboard.clearContents()
        if !saved.isEmpty { pasteboard.writeObjects(saved) }
    }

    private func snapshot() -> [NSPasteboardItem] {
        (pasteboard.pasteboardItems ?? []).map { original in
            let copy = NSPasteboardItem()
            for type in original.types {
                if let data = original.data(forType: type) { copy.setData(data, forType: type) }
            }
            return copy
        }
    }

    public nonisolated static func postCommandV() {
        let source = CGEventSource(stateID: .privateState)
        for down in [true, false] {
            let event = CGEvent(keyboardEventSource: source, virtualKey: 9 /* V */, keyDown: down)
            event?.flags = .maskCommand
            event?.setIntegerValueField(.eventSourceUserData, value: HotkeyManager.syntheticEventTag)
            event?.post(tap: .cghidEventTap)
        }
    }
}
