/// A modifier usable as the push-to-talk key. Raw values are macOS virtual key codes.
public enum ModifierKey: Int, CaseIterable, Sendable {
    case rightCommand = 54, leftCommand = 55
    case leftShift = 56, rightShift = 60
    case leftOption = 58, rightOption = 61
    case leftControl = 59, rightControl = 62

    /// Device-dependent CGEventFlags bit (NX_DEVICE…KEYMASK); unlike `.maskAlternate`
    /// and friends, it distinguishes left from right.
    public var deviceMask: UInt64 {
        switch self {
        case .leftControl: 0x0001
        case .leftShift: 0x0002
        case .rightShift: 0x0004
        case .leftCommand: 0x0008
        case .rightCommand: 0x0010
        case .leftOption: 0x0020
        case .rightOption: 0x0040
        case .rightControl: 0x2000
        }
    }

    static let allDeviceMasks = allCases.reduce(UInt64(0)) { $0 | $1.deviceMask }
}
