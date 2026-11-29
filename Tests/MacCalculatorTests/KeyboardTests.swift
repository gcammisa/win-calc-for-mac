import AppKit
import XCTest
@testable import MacCalculator

final class KeyboardTests: XCTestCase {
    private func event(
        _ characters: String = "",
        ignoring: String? = nil,
        flags: NSEvent.ModifierFlags = [],
        keyCode: UInt16 = 0
    ) -> NSEvent {
        NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: flags,
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            characters: characters,
            charactersIgnoringModifiers: ignoring ?? characters,
            isARepeat: false,
            keyCode: keyCode
        )!
    }

    func testBasicAndDestructiveKeys() {
        XCTAssertEqual(CalculatorKeyboard.command(for: event("7"), mode: .standard, radix: 314), 137)
        XCTAssertEqual(CalculatorKeyboard.command(for: event("+"), mode: .standard, radix: 314), 93)
        XCTAssertEqual(CalculatorKeyboard.command(for: event("=", keyCode: 24), mode: .standard, radix: 314), 121)
        XCTAssertEqual(CalculatorKeyboard.command(for: event(keyCode: 51), mode: .standard, radix: 314), 83)
        XCTAssertEqual(CalculatorKeyboard.command(for: event(keyCode: 117), mode: .standard, radix: 314), 82)
        XCTAssertEqual(CalculatorKeyboard.command(for: event(keyCode: 53), mode: .standard, radix: 314), 81)
        XCTAssertEqual(CalculatorKeyboard.command(for: event(keyCode: 101), mode: .standard, radix: 314), 80)
        XCTAssertNil(CalculatorKeyboard.command(for: event(" ", keyCode: 49), mode: .standard, radix: 314))
    }

    func testMacCommandShortcutsRemainUnmapped() {
        XCTAssertNil(CalculatorKeyboard.command(for: event("q", flags: .command), mode: .standard, radix: 314))
        XCTAssertNil(CalculatorKeyboard.command(for: event("c", flags: .command), mode: .scientific, radix: 314))
    }

    func testControlMemoryShortcuts() {
        for (letter, opcode) in [("m",124), ("r",123), ("p",125), ("q",126), ("l",122)] {
            XCTAssertEqual(CalculatorKeyboard.command(for: event(letter, flags: .control), mode: .standard, radix: 314), opcode)
            XCTAssertEqual(CalculatorKeyboard.command(for: event(letter, flags: .control), mode: .scientific, radix: 314), opcode)
        }
        XCTAssertNil(CalculatorKeyboard.command(for: event("m", flags: [.control, .shift]), mode: .standard, radix: 314))
    }

    func testScientificFunctionShortcutsAndModifiers() {
        XCTAssertEqual(CalculatorKeyboard.command(for: event("s", ignoring: "s"), mode: .scientific, radix: 314), 102)
        XCTAssertEqual(CalculatorKeyboard.command(for: event("S", ignoring: "s", flags: .shift), mode: .scientific, radix: 314), 202)
        XCTAssertEqual(CalculatorKeyboard.command(for: event("s", flags: .control), mode: .scientific, radix: 314), 105)
        XCTAssertEqual(CalculatorKeyboard.command(for: event("S", ignoring: "s", flags: [.control, .shift]), mode: .scientific, radix: 314), 206)
        XCTAssertEqual(CalculatorKeyboard.command(for: event("l", flags: .shift), mode: .scientific, radix: 314), 500)
        XCTAssertEqual(CalculatorKeyboard.command(for: event("g", flags: .control), mode: .scientific, radix: 314), 117)
        XCTAssertEqual(CalculatorKeyboard.command(for: event("n", flags: .control), mode: .scientific, radix: 314), 205)
        XCTAssertEqual(CalculatorKeyboard.command(for: event("y", flags: .control), mode: .scientific, radix: 314), 96)
        XCTAssertNil(CalculatorKeyboard.command(for: event("^"), mode: .standard, radix: 314))
        XCTAssertEqual(CalculatorKeyboard.command(for: event("^"), mode: .scientific, radix: 314), 97)
    }

    func testModeSpecificFunctionAndRadixKeys() {
        XCTAssertEqual(CalculatorKeyboard.command(for: event(keyCode: 99), mode: .scientific, radix: 314), 323) // F3 Grad
        XCTAssertEqual(CalculatorKeyboard.command(for: event(keyCode: 118), mode: .scientific, radix: 314), 321) // F4 Degrees
        XCTAssertEqual(CalculatorKeyboard.command(for: event(keyCode: 96), mode: .scientific, radix: 314), 322) // F5 Radians
        XCTAssertEqual(CalculatorKeyboard.command(for: event(keyCode: 120), mode: .programmer, radix: 314), 317) // F2 QWORD
        XCTAssertEqual(CalculatorKeyboard.command(for: event(keyCode: 99), mode: .programmer, radix: 314), 318) // F3 DWORD
        XCTAssertEqual(CalculatorKeyboard.command(for: event(keyCode: 118), mode: .programmer, radix: 314), 319) // F4 WORD
        XCTAssertEqual(CalculatorKeyboard.command(for: event(keyCode: 111), mode: .programmer, radix: 314), 320) // F12 BYTE
        XCTAssertEqual(CalculatorKeyboard.command(for: event(keyCode: 96), mode: .programmer, radix: 314), 313) // F5 HEX
        XCTAssertEqual(CalculatorKeyboard.command(for: event(keyCode: 97), mode: .programmer, radix: 314), 314) // F6 DEC
        XCTAssertEqual(CalculatorKeyboard.command(for: event(keyCode: 98), mode: .programmer, radix: 314), 315) // F7 OCT
        XCTAssertEqual(CalculatorKeyboard.command(for: event(keyCode: 100), mode: .programmer, radix: 314), 316) // F8 BIN
        XCTAssertEqual(CalculatorKeyboard.command(for: event("e"), mode: .standard, radix: 314), 127)
        XCTAssertEqual(CalculatorKeyboard.command(for: event("5"), mode: .standard, radix: 314), 135)
    }

    func testProgrammerHexDigitsAndBitwiseShortcuts() {
        XCTAssertEqual(CalculatorKeyboard.command(for: event("A"), mode: .programmer, radix: 313), 140)
        XCTAssertEqual(CalculatorKeyboard.command(for: event("f"), mode: .programmer, radix: 313), 145)
        XCTAssertNil(CalculatorKeyboard.command(for: event("a"), mode: .programmer, radix: 314))
        XCTAssertEqual(CalculatorKeyboard.command(for: event("&"), mode: .programmer, radix: 314), 86)
        XCTAssertEqual(CalculatorKeyboard.command(for: event("~"), mode: .programmer, radix: 314), 101)
        XCTAssertEqual(CalculatorKeyboard.command(for: event("^"), mode: .programmer, radix: 314), 88)
        XCTAssertEqual(CalculatorKeyboard.command(for: event("."), mode: .programmer, radix: 314), 501)
    }

    func testSecondFunctionStateChangesPrimaryScienceShortcuts() {
        XCTAssertEqual(CalculatorKeyboard.command(for: event("q"), mode: .scientific, radix: 314, second: true), 112)
        XCTAssertEqual(CalculatorKeyboard.command(for: event("y"), mode: .scientific, radix: 314, second: true), 96)
        XCTAssertEqual(CalculatorKeyboard.command(for: event("@"), mode: .scientific, radix: 314, second: true), 116)
    }
}
