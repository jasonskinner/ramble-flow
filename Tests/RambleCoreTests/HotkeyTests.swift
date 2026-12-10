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
    private let classifier = HotkeyEventClassifier(hotkey: .rightOption)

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

    func testPressIsIgnoredWhenAnotherModifierIsHeld() {
        XCTAssertNil(flags(.rightOption, .rightOption, .leftCommand))
    }

    func testOtherModifierPressIsAChordButItsReleaseIsNot() {
        XCTAssertEqual(flags(.leftShift, .rightOption, .leftShift), .otherKey)
        XCTAssertNil(flags(.leftShift, .rightOption))
    }

    func testOrdinaryKey() {
        XCTAssertEqual(classifier.classify(.keyDown), .otherKey)
    }

    func testDeviceMasksAreDistinct() {
        XCTAssertEqual(Set(ModifierKey.allCases.map(\.deviceMask)).count, ModifierKey.allCases.count)
    }
}
