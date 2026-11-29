import XCTest
import EngineBridge

// The upstream engine has process-global rational constants. Run these sequentially.
final class EngineTests: XCTestCase {
    private var engine: UnsafeMutableRawPointer!
    override func setUp() { engine = calc_create() }
    override func tearDown() { calc_destroy(engine) }
    private func send(_ commands: Int...) { commands.forEach { calc_send(engine, Int32($0)) } }
    private func number(_ text: String) {
        for c in text {
            if c == "." { send(84) } else { send(130 + c.hexDigitValue!) }
        }
    }
    private var result: String { String(cString: calc_display(engine)).replacingOccurrences(of: ",", with: "") }
    func testDecimalArithmeticIsExact() {
        number("0.1"); send(93); number("0.2"); send(121)
        XCTAssertEqual(result, "0.3")
    }
    func testStandardEvaluatesImmediately() {
        number("2"); send(93); number("3"); send(92); number("4"); send(121)
        XCTAssertEqual(result, "20")
    }
    func testScientificPrecedence() {
        calc_mode(engine, 1)
        number("2"); send(93); number("3"); send(92); number("4"); send(121)
        XCTAssertEqual(result, "14")
    }
    func testScientificParentheses() {
        calc_mode(engine, 1)
        send(128); number("2"); send(93); number("3"); send(129,92); number("4"); send(121)
        XCTAssertEqual(result, "20")
    }
    func testBeyondDoubleIntegerPrecision() {
        number("9007199254740992"); send(93); number("1"); send(121)
        XCTAssertEqual(result, "9007199254740993")
    }
    func testPercentOfPendingValue() {
        number("200"); send(93); number("10"); send(118,121)
        XCTAssertEqual(result, "220")
    }
    func testRepeatedEquals() {
        number("5"); send(93); number("2"); send(121,121)
        XCTAssertEqual(result, "9")
    }
    func testDivisionByZeroAndRecovery() {
        number("1"); send(91); number("0"); send(121)
        XCTAssertNotEqual(calc_error(engine), 0)
        XCTAssertTrue(result.lowercased().contains("zero"))
        send(81); number("8"); send(91); number("2"); send(121)
        XCTAssertEqual(result, "4")
        XCTAssertEqual(calc_error(engine), 0)
    }
    func testMemory() {
        number("42"); send(124,81,123)
        XCTAssertEqual(result, "42")
        send(122,81,123)
        XCTAssertEqual(result, "0")
    }
    func testDegreeSine() {
        calc_mode(engine, 1); send(321); number("30"); send(102)
        XCTAssertEqual(result, "0.5")
    }
    func testFactorial() {
        calc_mode(engine, 1); number("10"); send(113)
        XCTAssertEqual(result, "3628800")
    }
    func testProgrammerHexAndBinary() {
        calc_mode(engine, 2); send(313,145,145)
        XCTAssertEqual(String(cString: calc_radix(engine, 10)), "255")
        XCTAssertEqual(String(cString: calc_radix(engine, 2)), "11111111")
    }
    func testProgrammerAnd() {
        calc_mode(engine, 2); number("15"); send(86); number("6"); send(121)
        XCTAssertEqual(result, "6")
    }
    func testHistoryRevisionContinuesAfterBufferIsFull() {
        let initial = calc_history_revision(engine)
        for value in 1...25 {
            send(81); number(String(value)); send(93); number("1"); send(121)
        }
        XCTAssertEqual(calc_history_count(engine), 20)
        XCTAssertEqual(calc_history_revision(engine) - initial, 25)
        XCTAssertEqual(String(cString: calc_history_result(engine, 19)), "26")
    }
    func testHistoryRecordsAndClears() {
        number("2"); send(93); number("3"); send(121)
        XCTAssertEqual(calc_history_count(engine), 1)
        XCTAssertEqual(String(cString: calc_history_result(engine, 0)), "5")
        XCTAssertFalse(String(cString: calc_history_expression(engine, 0)).isEmpty)
        calc_history_clear(engine)
        XCTAssertEqual(calc_history_count(engine), 0)
    }
}
