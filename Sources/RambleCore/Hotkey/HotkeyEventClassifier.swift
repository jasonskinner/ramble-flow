/// Translates raw keyboard events into what they mean for the push-to-talk keys.
public struct HotkeyEventClassifier {
    public enum RawEvent {
        case keyDown
        case flagsChanged(keyCode: Int, flags: UInt64)
    }

    public var hotkeys: Set<ModifierKey>

    public init(hotkeys: Set<ModifierKey>) { self.hotkeys = hotkeys }

    public func classify(_ event: RawEvent) -> HotkeyStateMachine.Input? {
        switch event {
        case .keyDown:
            return .otherKey
        case let .flagsChanged(keyCode, flags):
            let key = ModifierKey(rawValue: keyCode)
            let isPressed = key.map { flags & $0.deviceMask != 0 } ?? false
            guard let key, hotkeys.contains(key) else { return isPressed ? .otherKey : nil }
            guard isPressed else { return .up }
            // With another modifier down (even another hotkey) it's a chord, not a dictation.
            let others = ModifierKey.allDeviceMasks & ~key.deviceMask
            return flags & others == 0 ? .down : .otherKey
        }
    }
}
