import XCTest
@testable import MacCalculator

final class ModelTests: XCTestCase {
    @MainActor func testOversizedPastePreservesCurrentValue() async {
        let name = "CalculatorTests.\(UUID())"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        let model = CalculatorModel(defaults: defaults)
        model.enterNumber("42")
        model.enterNumber("12345678901234567")
        XCTAssertEqual(model.display, "42")
        XCTAssertNotNil(model.pasteError)
    }
    @MainActor func testProgrammerPasteChecksWordSize() async {
        let name = "CalculatorTests.\(UUID())"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        let model = CalculatorModel(defaults: defaults)
        model.select(.programmer)
        model.wordSize = 320; model.send(320)
        model.enterNumber("255")
        let original = model.display
        model.enterNumber("256")
        XCTAssertEqual(model.display, original)
        XCTAssertNotNil(model.pasteError)
    }
    @MainActor func testHistoryPersistsBeyondEngineBuffer() async {
        let name = "CalculatorTests.\(UUID())"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        let model = CalculatorModel(defaults: defaults)
        for value in 1...25 {
            model.send(81); model.enterNumber(String(value)); model.send(93); model.enterNumber("1"); model.send(121)
        }
        XCTAssertEqual(model.history.count, 25)
        XCTAssertEqual(model.history.first?.result, "26")
        let data = defaults.data(forKey: "history")!
        let restored = try! JSONDecoder().decode([HistoryEntry].self, from: data)
        XCTAssertEqual(restored.count, 25)
        XCTAssertEqual(restored.first?.result, "26")
    }
}
