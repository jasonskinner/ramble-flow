@testable import RambleCore
import XCTest

final class HotkeyStateMachineTests: XCTestCase {
    private var machine = HotkeyStateMachine(minimumHold: 0.25)

    func testHoldAndRelease() {
        XCTAssertEqual(machine.handle(.down, at: 0), .start)
        XCTAssertEqual(machine.handle(.up, at: 1), .finish)
    }

    func testShortPressIsDiscarded() {
        _ = machine.handle(.down, at: 0)
        XCTAssertEqual(machine.handle(.up, at: 0.24), .cancel)
    }

    func testPressOfExactlyTheMinimumCounts() {
        _ = machine.handle(.down, at: 0)
        XCTAssertEqual(machine.handle(.up, at: 0.25), .finish)
    }

    func testTypingWhileHeldCancelsAndStaysCancelledUntilRelease() {
        _ = machine.handle(.down, at: 0)
        XCTAssertEqual(machine.handle(.otherKey, at: 0.5), .cancel)
        XCTAssertNil(machine.handle(.otherKey, at: 0.6))
        XCTAssertNil(machine.handle(.down, at: 0.7))
        XCTAssertNil(machine.handle(.up, at: 2))
        XCTAssertEqual(machine.handle(.down, at: 3), .start)
    }

    func testInterruptionCancelsAndRecovers() {
        _ = machine.handle(.down, at: 0)
        XCTAssertEqual(machine.handle(.interrupted, at: 1), .cancel)
        XCTAssertNil(machine.handle(.up, at: 2))
        XCTAssertEqual(machine.handle(.down, at: 3), .start)
    }

    func testIdleIgnoresEverythingButDown() {
        for input in [HotkeyStateMachine.Input.up, .otherKey, .interrupted] {
            XCTAssertNil(machine.handle(input, at: 0))
        }
    }
}

final class HotkeyEventClassifierTests: XCTestCase {
    private let classifier = HotkeyEventClassifier(hotkeys: [.rightOption, .rightCommand])

    private func flags(_ keyCode: ModifierKey, _ held: ModifierKey...) -> HotkeyStateMachine.Input? {
        // 0x80000 is the side-independent Option bit, present whenever either Option is held.
        classifier.classify(.flagsChanged(keyCode: keyCode.rawValue, flags: held.reduce(0x80000) { $0 | $1.deviceMask }))
    }

    func testPressAndRelease() {
        XCTAssertEqual(flags(.rightOption, .rightOption), .down)
        XCTAssertEqual(flags(.rightOption), .up)
    }

    func testReleaseIsDetectedWhileLeftOptionIsHeld() {
        XCTAssertEqual(flags(.rightOption, .leftOption), .up)
    }

    func testPressWhileAnotherModifierIsHeldIsAChord() {
        XCTAssertEqual(flags(.rightOption, .rightOption, .leftCommand), .otherKey)
    }

    func testOtherModifierPressIsAChordButItsReleaseIsNot() {
        XCTAssertEqual(flags(.leftShift, .rightOption, .leftShift), .otherKey)
        XCTAssertNil(flags(.leftShift, .rightOption))
    }

    func testEitherHotkeyWorks() {
        XCTAssertEqual(flags(.rightCommand, .rightCommand), .down)
        XCTAssertEqual(flags(.rightCommand), .up)
    }

    func testPressingBothHotkeysIsAChord() {
        var machine = HotkeyStateMachine()
        let events: [(HotkeyStateMachine.Input?, HotkeyStateMachine.Action?)] = [
            (flags(.rightOption, .rightOption), .start),
            (flags(.rightCommand, .rightOption, .rightCommand), .cancel),
            (flags(.rightOption, .rightCommand), nil),
            (flags(.rightCommand), nil),
            (flags(.rightCommand, .rightCommand), .start),
        ]
        for (time, (input, expected)) in events.enumerated() {
            XCTAssertEqual(input.flatMap { machine.handle($0, at: Double(time)) }, expected, "event \(time)")
        }
    }

    func testNonHotkeyModifierAloneNeverStarts() {
        XCTAssertEqual(flags(.leftCommand, .leftCommand), .otherKey)
    }

    func testOrdinaryKey() {
        XCTAssertEqual(classifier.classify(.keyDown), .otherKey)
    }

    func testDeviceMasksAreDistinct() {
        XCTAssertEqual(Set(ModifierKey.allCases.map(\.deviceMask)).count, ModifierKey.allCases.count)
    }
}
