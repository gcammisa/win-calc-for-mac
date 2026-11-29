import XCTest
import EngineBridge
@testable import MacCalculator

final class IntegrationTests: XCTestCase {
    func testLocaleInputPreservesDigitsAndRejectsBrokenGrouping() {
        let italian = Locale(identifier: "it_IT")
        let english = Locale(identifier: "en_US")
        XCTAssertEqual(NumericText.normalized("1.234,56", locale: italian), "1234.56")
        XCTAssertEqual(NumericText.normalized("0,1", locale: italian), "0.1")
        XCTAssertEqual(NumericText.normalized("0.25", locale: italian), "0.25")
        XCTAssertEqual(NumericText.normalized("1,234.56", locale: english), "1234.56")
        XCTAssertNil(NumericText.normalized("12,34.56", locale: english))
        XCTAssertNil(NumericText.normalized("1.2.3", locale: italian))
        XCTAssertEqual(NumericText.localized("1,234.56", locale: italian), "1.234,56")
    }
    @MainActor func testMultiMemorySlotsAndModeSwitch() async {
        let name = "CalculatorIntegration.\(UUID())"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        let model = CalculatorModel(defaults: defaults)
        model.enterNumber("12"); model.send(124)
        model.send(81); model.enterNumber("34"); model.send(124)
        XCTAssertEqual(model.memory, ["34", "12"])
        model.memoryAction(1, index: 1)
        XCTAssertEqual(model.display, "12")
        model.memoryAction(2, index: 0)
        XCTAssertEqual(model.memory, ["46", "12"])
        model.select(.scientific)
        XCTAssertEqual(model.memory, ["46", "12"])
        model.memoryAction(4, index: 0)
        XCTAssertEqual(model.memory, ["12"])
        model.send(122)
        XCTAssertTrue(model.memory.isEmpty)
    }
    @MainActor func testBitEditingAndDisabledHighBits() async {
        let name = "CalculatorIntegration.\(UUID())"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        let model = CalculatorModel(defaults: defaults)
        model.select(.programmer)
        model.toggleBit(0); model.toggleBit(7)
        XCTAssertEqual(model.bitValue, 129)
        model.wordSize = 320; model.send(320)
        model.toggleBit(8)
        XCTAssertEqual(model.bitValue, 129)
        model.toggleBit(0)
        XCTAssertEqual(model.bitValue, 128)
    }
    @MainActor func testExponentPasteAndScientificModeReset() async {
        let name = "CalculatorIntegration.\(UUID())"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        let model = CalculatorModel(defaults: defaults)
        model.enterNumber("1e-3"); model.send(93); model.enterNumber("1"); model.send(121)
        XCTAssertEqual(model.display, "1.001")
        model.select(.scientific)
        model.enterNumber("1e-3"); model.send(93); model.enterNumber("1"); model.send(121)
        XCTAssertEqual(model.display, "1.001")
        model.send(322); model.send(119)
        model.select(.standard); model.select(.scientific)
        model.enterNumber("30"); model.send(102)
        XCTAssertEqual(model.display, "0.5")
    }
    @MainActor func testHistoryClearsOnlySelectedMode() async {
        let name = "CalculatorIntegration.\(UUID())"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        let model = CalculatorModel(defaults: defaults)
        model.enterNumber("1"); model.send(93); model.enterNumber("2"); model.send(121)
        model.select(.scientific)
        model.enterNumber("3"); model.send(93); model.enterNumber("4"); model.send(121)
        XCTAssertEqual(model.history.count, 2)
        model.clearHistory()
        XCTAssertEqual(model.history.count, 1)
        XCTAssertEqual(model.history.first?.result, "3")
    }
}
