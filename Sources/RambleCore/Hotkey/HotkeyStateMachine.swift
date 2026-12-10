import Foundation

/// Push-to-talk logic, free of event taps and clocks so it can be tested.
public struct HotkeyStateMachine {
    public enum Input: Equatable, Sendable {
        case down, up
        /// Any other key or modifier was pressed.
        case otherKey
        /// The event tap was interrupted, so a key-up may have been missed.
        case interrupted
    }

    public enum Action: Equatable, Sendable { case start, finish, cancel }

    private enum State {
        case idle
        case held(since: TimeInterval)
        /// Became a chord; ignore everything until the hotkey is released.
        case suppressed
    }

    public var minimumHold: TimeInterval
    private var state = State.idle

    public init(minimumHold: TimeInterval = 0.25) { self.minimumHold = minimumHold }

    public mutating func handle(_ input: Input, at time: TimeInterval) -> Action? {
        switch (state, input) {
        case (.idle, .down):
            state = .held(since: time)
            return .start
        case let (.held(since), .up):
            state = .idle
            return time - since >= minimumHold ? .finish : .cancel
        case (.held, .otherKey):
            state = .suppressed
            return .cancel
        case (.held, .interrupted):
            state = .idle
            return .cancel
        case (.suppressed, .up), (.suppressed, .interrupted):
            state = .idle
            return nil
        default:
            return nil
        }
    }
}
