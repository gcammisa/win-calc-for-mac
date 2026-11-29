import XCTest
@testable import MacCalculator

final class ConversionTests: XCTestCase {
    func testTemperatureConversionsIncludeOffsets() {
        let units = ConversionCategory.temperature.units
        let celsius = units.first { $0.name == "Celsius" }!
        let fahrenheit = units.first { $0.name == "Fahrenheit" }!
        let kelvin = units.first { $0.name == "Kelvin" }!
        XCTAssertEqual(ConversionModel.convert(0, from: celsius, to: fahrenheit), 32, accuracy: 1e-10)
        XCTAssertEqual(ConversionModel.convert(32, from: fahrenheit, to: celsius), 0, accuracy: 1e-10)
        XCTAssertEqual(ConversionModel.convert(0, from: celsius, to: kelvin), 273.15, accuracy: 1e-10)
    }

    func testLengthAndDataConversions() {
        let meters = ConversionCategory.length.units.first { $0.name == "Meters" }!
        let feet = ConversionCategory.length.units.first { $0.name == "Feet" }!
        XCTAssertEqual(ConversionModel.convert(1, from: meters, to: feet), 3.280839895, accuracy: 1e-8)
        let bits = ConversionCategory.data.units.first { $0.name == "Bits" }!
        let bytes = ConversionCategory.data.units.first { $0.name == "Bytes" }!
        XCTAssertEqual(ConversionModel.convert(8, from: bits, to: bytes), 1, accuracy: 1e-12)
    }

    func testLocaleAwareParsingAndStrictGrouping() {
        let italian = Locale(identifier: "it_IT")
        XCTAssertEqual(ConversionModel.parse("1.234,5", locale: italian), 1234.5)
        XCTAssertEqual(ConversionModel.parse("1,5", locale: italian), 1.5)
        XCTAssertEqual(ConversionModel.parse("1.5", locale: italian), 1.5)
        XCTAssertNil(ConversionModel.parse("12.34,5", locale: italian))
        XCTAssertNil(ConversionModel.parse("not a number", locale: italian))
    }

    func testTinyNonzeroResultUsesScientificNotation() {
        let rendered = ConversionModel.format(0.000000000001)
        XCTAssertNotEqual(rendered, "0")
        XCTAssertTrue(rendered.contains("E") || rendered.contains("e"))
    }

    func testCategoriesHaveAtLeastTwoUnits() {
        for category in ConversionCategory.allCases { XCTAssertGreaterThanOrEqual(category.units.count, 2, category.title) }
    }

    func testIncludesWindowsUnitConverterUnitsAndExactFactors() {
        let expected: [ConversionCategory: [String]] = [
            .area: ["Hand (area)", "Sheet of paper", "Soccer field", "Castle", "Pyeong"],
            .data: ["Exabits", "Exabytes", "Exbibits", "Exbibytes", "Pebibits", "Pebibytes", "Yobibits", "Yobibytes", "Floppy disk", "CD", "DVD"],
            .energy: ["AA battery", "Banana", "Slice of cake"],
            .length: ["Paperclip", "Hand", "Jumbo jet"],
            .power: ["BTU per minute", "Foot-pounds per minute", "Light bulb", "Horse", "Train engine"],
            .speed: ["Centimeters per second", "Mach", "Turtle", "Horse", "Jet"],
            .volume: ["Teaspoons (UK)", "Tablespoons (UK)", "Coffee cup", "Bathtub", "Swimming pool"],
            .mass: ["Hectograms", "Decagrams", "Decigrams", "Centigrams", "Snowflake", "Soccer ball", "Elephant", "Whale"],
            .time: ["Years (365.25 days)"]
        ]
        for (category, names) in expected {
            let available = Set(category.units.map(\.name))
            for name in names { XCTAssertTrue(available.contains(name), "Missing Windows \(category.title) unit: \(name)") }
        }
        let dataUnits = ConversionCategory.data.units
        let byte = dataUnits.first { $0.name == "Bytes" }!
        let yottabyte = dataUnits.first { $0.name == "Yottabytes" }!
        XCTAssertEqual(ConversionModel.convert(1, from: yottabyte, to: byte), 1e24, accuracy: 1e9)
        let volumeUnits = ConversionCategory.volume.units
        XCTAssertEqual(ConversionModel.convert(1, from: volumeUnits.first { $0.name == "Swimming pool" }!, to: volumeUnits.first { $0.name == "Liters" }!), 3_750_000, accuracy: 1e-6)
    }

    func testSwapFormattingRoundTripsDoubleValue() {
        let value = 1.0 / 3.0
        let text = ConversionModel.swapFormat(value)
        XCTAssertEqual(ConversionModel.parse(text), value)
    }

    func testCategorySelectionPersistenceUsesUnitNames() {
        let suite = "ConversionTests.\(UUID())"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let selection = ConversionSelection(input: "12,5", sourceName: "Meters", targetName: "Feet")
        ConversionPreferences.save(selection, for: .length, defaults: defaults)
        XCTAssertEqual(ConversionPreferences.load(.length, defaults: defaults), selection)
        XCTAssertNil(ConversionPreferences.load(.mass, defaults: defaults))
    }
}
