/// Translates raw keyboard events into what they mean for the push-to-talk key.
public struct HotkeyEventClassifier {
    public enum RawEvent {
        case keyDown
        case flagsChanged(keyCode: Int, flags: UInt64)
    }

    public var hotkey: ModifierKey

    public init(hotkey: ModifierKey) { self.hotkey = hotkey }

    public func classify(_ event: RawEvent) -> HotkeyStateMachine.Input? {
        switch event {
        case .keyDown:
            return .otherKey
        case let .flagsChanged(keyCode, flags):
            if keyCode == hotkey.rawValue {
                guard flags & hotkey.deviceMask != 0 else { return .up }
                // Already part of a chord such as Cmd+Option: not a dictation.
                let others = ModifierKey.allDeviceMasks & ~hotkey.deviceMask
                return flags & others == 0 ? .down : nil
            }
            // Another modifier: pressing it makes a chord, releasing it means nothing.
            guard let other = ModifierKey(rawValue: keyCode), flags & other.deviceMask != 0 else { return nil }
            return .otherKey
        }
    }
}
