import CoreGraphics
import Foundation

/// Watches the keyboard globally and reports push-to-talk actions on the main queue.
///
/// The tap is active (`.defaultTap`) rather than listen-only because that needs just
/// Accessibility, not Input Monitoring too. It always passes events through unchanged, and
/// runs on its own thread so a busy main thread can't delay the user's typing.
public final class HotkeyManager {
    /// Marks keyboard events this app posts, so our own Cmd+V isn't mistaken for a chord.
    public static let syntheticEventTag: Int64 = 0x52414D42

    public var onAction: ((HotkeyStateMachine.Action) -> Void)?

    private let classifier: HotkeyEventClassifier
    private var machine = HotkeyStateMachine() // main queue only
    private var tap: CFMachPort?

    public init(hotkeys: Set<ModifierKey>) { classifier = HotkeyEventClassifier(hotkeys: hotkeys) }

    /// Returns false if macOS refused the tap (Accessibility not granted).
    /// The manager must live for the rest of the process once this succeeds.
    public func start() -> Bool {
        guard tap == nil else { return true }
        let mask = CGEventMask(1 << CGEventType.flagsChanged.rawValue) | CGEventMask(1 << CGEventType.keyDown.rawValue)
        let callback: CGEventTapCallBack = { _, type, event, refcon in
            Unmanaged<HotkeyManager>.fromOpaque(refcon!).takeUnretainedValue().receive(type, event)
            return Unmanaged.passUnretained(event)
        }
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
            eventsOfInterest: mask, callback: callback,
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else { return false }
        self.tap = tap

        let thread = Thread {
            CFRunLoopAddSource(CFRunLoopGetCurrent(), CFMachPortCreateRunLoopSource(nil, tap, 0), .commonModes)
            CGEvent.tapEnable(tap: tap, enable: true)
            CFRunLoopRun()
        }
        thread.name = "hotkey-tap"
        thread.qualityOfService = .userInteractive
        thread.start()
        return true
    }

    private func receive(_ type: CGEventType, _ event: CGEvent) {
        let input: HotkeyStateMachine.Input?
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            Log.hotkey.error("Event tap was disabled; re-enabled")
            input = .interrupted
        case .keyDown:
            let synthetic = event.getIntegerValueField(.eventSourceUserData) == Self.syntheticEventTag
            input = synthetic ? nil : classifier.classify(.keyDown)
        case .flagsChanged:
            let keyCode = Int(event.getIntegerValueField(.keyboardEventKeycode))
            input = classifier.classify(.flagsChanged(keyCode: keyCode, flags: event.flags.rawValue))
        default:
            input = nil
        }
        guard let input else { return }
        let time = ProcessInfo.processInfo.systemUptime
        DispatchQueue.main.async {
            if let action = self.machine.handle(input, at: time) { self.onAction?(action) }
        }
    }
}
