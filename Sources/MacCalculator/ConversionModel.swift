import Foundation

enum ConversionCategory: String, CaseIterable, Identifiable, Hashable {
    case length, area, volume, mass, temperature, energy, speed, time, power, pressure, angle, data

    var id: String { rawValue }
    var title: String {
        switch self {
        case .length: "Length"
        case .area: "Area"
        case .volume: "Volume"
        case .mass: "Weight and mass"
        case .temperature: "Temperature"
        case .energy: "Energy"
        case .speed: "Speed"
        case .time: "Time"
        case .power: "Power"
        case .pressure: "Pressure"
        case .angle: "Angle"
        case .data: "Data"
        }
    }
    var symbol: String {
        switch self {
        case .length: "ruler"
        case .area: "square.dashed"
        case .volume: "cube"
        case .mass: "scalemass"
        case .temperature: "thermometer.medium"
        case .energy: "bolt"
        case .speed: "speedometer"
        case .time: "clock"
        case .power: "powerplug"
        case .pressure: "gauge.with.dots.needle.33percent"
        case .angle: "angle"
        case .data: "internaldrive"
        }
    }
    var units: [ConversionUnit] { ConversionUnit.units(for: self) }
}

/// `scale` and `offset` map a unit value to the category's canonical unit.
struct ConversionUnit: Identifiable, Hashable {
    let name: String
    let abbreviation: String
    fileprivate let scale: Double
    fileprivate let offset: Double
    var id: String { name }

    fileprivate init(_ name: String, _ abbreviation: String, _ scale: Double, _ offset: Double = 0) {
        self.name = name
        self.abbreviation = abbreviation
        self.scale = scale
        self.offset = offset
    }

    static func units(for category: ConversionCategory) -> [ConversionUnit] {
        // Windows-specific units/factors follow microsoft/calculator UnitConverterDataLoader.cpp at e9a974d1; existing additional units remain available.
        switch category {
        case .length: [
            .init("Kilometers", "km", 1_000), .init("Meters", "m", 1), .init("Centimeters", "cm", 0.01),
            .init("Millimeters", "mm", 0.001), .init("Micrometers", "μm", 0.000001), .init("Nanometers", "nm", 0.000000001),
            .init("Miles", "mi", 1609.344), .init("Yards", "yd", 0.9144), .init("Feet", "ft", 0.3048),
            .init("Inches", "in", 0.0254), .init("Nautical miles", "nmi", 1852),
            .init("Paperclip", "paperclip", 0.035052), .init("Hand", "hand", 0.18669), .init("Jumbo jet", "jumbo jet", 76)
        ]
        case .area: [
            .init("Square kilometers", "km²", 1_000_000), .init("Square meters", "m²", 1), .init("Square centimeters", "cm²", 0.0001),
            .init("Square millimeters", "mm²", 0.000001), .init("Hectares", "ha", 10_000), .init("Acres", "ac", 4046.8564224),
            .init("Square miles", "mi²", 2_589_988.110336), .init("Square yards", "yd²", 0.83612736),
            .init("Square feet", "ft²", 0.09290304), .init("Square inches", "in²", 0.00064516),
            .init("Hand (area)", "hand²", 0.012516104), .init("Sheet of paper", "paper", 0.06032246),
            .init("Soccer field", "field", 10_869.66), .init("Castle", "castle", 100_000),
            .init("Pyeong", "평", 400.0 / 121.0)
        ]
        case .volume: [
            .init("Liters", "L", 1), .init("Milliliters", "mL", 0.001), .init("Cubic meters", "m³", 1000),
            .init("Cubic centimeters", "cm³", 0.001), .init("Cubic inches", "in³", 0.016387064), .init("Cubic feet", "ft³", 28.316846592),
            .init("Gallons (US)", "gal", 3.785411784), .init("Quarts (US)", "qt", 0.946352946), .init("Pints (US)", "pt", 0.473176473),
            .init("Cups (US)", "cup", 0.2365882365), .init("Fluid ounces (US)", "fl oz", 0.0295735295625),
            .init("Teaspoons (US)", "tsp", 0.00492892159375), .init("Tablespoons (US)", "tbsp", 0.01478676478125),
            .init("Cubic yards", "yd³", 764.554857984), .init("Pints (UK)", "Imp pt", 0.56826125),
            .init("Quarts (UK)", "Imp qt", 1.1365225), .init("Fluid ounces (UK)", "Imp fl oz", 0.0284130625),
            .init("Gallons (UK)", "Imp gal", 4.54609), .init("Teaspoons (UK)", "Imp tsp", 0.005919388020833333),
            .init("Tablespoons (UK)", "Imp tbsp", 0.0177581640625), .init("Coffee cup", "coffee cup", 0.2365882),
            .init("Bathtub", "bathtub", 378.5412), .init("Swimming pool", "pool", 3_750_000)
        ]
        case .mass: [
            .init("Metric tons", "t", 1000), .init("Kilograms", "kg", 1), .init("Hectograms", "hg", 0.1), .init("Decagrams", "dag", 0.01), .init("Grams", "g", 0.001),
            .init("Decigrams", "dg", 0.0001), .init("Centigrams", "cg", 0.00001), .init("Milligrams", "mg", 0.000001), .init("Micrograms", "μg", 0.000000001), .init("Pounds", "lb", 0.45359237),
            .init("Ounces", "oz", 0.028349523125), .init("Stones", "st", 6.35029318),
            .init("Carats", "ct", 0.0002), .init("Short tons (US)", "ton", 907.18474), .init("Long tons (UK)", "long ton", 1016.0469088),
            .init("Snowflake", "snowflake", 0.000002), .init("Soccer ball", "ball", 0.4325), .init("Elephant", "elephant", 4000), .init("Whale", "whale", 90_000)
        ]
        case .temperature: [
            .init("Celsius", "°C", 1), .init("Fahrenheit", "°F", 5.0 / 9.0, -32.0 * 5.0 / 9.0),
            .init("Kelvin", "K", 1, -273.15)
        ]
        case .energy: [
            .init("Kilojoules", "kJ", 1000), .init("Joules", "J", 1), .init("Calories", "cal", 4.184),
            .init("Kilocalories", "kcal", 4184), .init("Kilowatt-hours", "kWh", 3_600_000),
            .init("Electronvolts", "eV", 1.602176565e-19), .init("British thermal units", "BTU", 1055.056),
            .init("Foot-pounds", "ft·lbf", 1.3558179483314), .init("AA battery", "battery", 9_000),
            .init("Banana", "banana", 439_614), .init("Slice of cake", "slice", 1_046_700)
        ]
        case .speed: [
            .init("Centimeters per second", "cm/s", 0.01), .init("Meters per second", "m/s", 1), .init("Kilometers per hour", "km/h", 1 / 3.6),
            .init("Miles per hour", "mph", 0.44704), .init("Feet per second", "ft/s", 0.3048),
            .init("Knots", "kn", 0.5144), .init("Mach", "Ma", 340.3), .init("Turtle", "turtle", 0.0894),
            .init("Horse", "horse", 20.115), .init("Jet", "jet", 245.85)
        ]
        case .time: [
            .init("Seconds", "s", 1), .init("Milliseconds", "ms", 0.001), .init("Microseconds", "μs", 0.000001),
            .init("Minutes", "min", 60), .init("Hours", "h", 3600), .init("Days", "d", 86400),
            .init("Weeks", "wk", 604800), .init("Years (365 days)", "yr", 31_536_000),
            .init("Years (365.25 days)", "yr", 31_557_600)
        ]
        case .power: [
            .init("Watts", "W", 1), .init("Kilowatts", "kW", 1000), .init("Megawatts", "MW", 1_000_000),
            .init("Horsepower", "hp", 745.69987158227022), .init("Metric horsepower", "PS", 735.49875), .init("BTU per hour", "BTU/h", 0.293071070172),
            .init("BTU per minute", "BTU/min", 17.58426666666667), .init("Foot-pounds per minute", "ft·lbf/min", 0.0225969658055233),
            .init("Light bulb", "bulb", 60), .init("Horse", "horse", 745.7), .init("Train engine", "train", 2_982_799.486329081)
        ]
        case .pressure: [
            .init("Pascals", "Pa", 1), .init("Kilopascals", "kPa", 1000), .init("Bars", "bar", 100_000),
            .init("Atmospheres", "atm", 101_325), .init("Pounds per square inch", "psi", 6894.757293168),
            .init("Millimeters of mercury", "mmHg", 133.322387415), .init("Torr", "Torr", 133.322368421)
        ]
        case .angle: [
            .init("Degrees", "°", 1), .init("Radians", "rad", 180 / Double.pi), .init("Gradians", "gon", 0.9),
            .init("Arcminutes", "′", 1.0 / 60), .init("Arcseconds", "″", 1.0 / 3600), .init("Revolutions", "rev", 360)
        ]
        case .data: [
            .init("Bits", "bit", 0.125), .init("Bytes", "B", 1), .init("Kilobytes", "KB", 1000),
            .init("Megabytes", "MB", 1_000_000), .init("Gigabytes", "GB", 1_000_000_000), .init("Terabytes", "TB", 1_000_000_000_000),
            .init("Kibibytes", "KiB", 1024), .init("Mebibytes", "MiB", 1_048_576), .init("Gibibytes", "GiB", 1_073_741_824),
            .init("Tebibytes", "TiB", 1_099_511_627_776),
            .init("Kilobits", "Kb", 125), .init("Megabits", "Mb", 125_000), .init("Gigabits", "Gb", 125_000_000),
            .init("Terabits", "Tb", 125_000_000_000), .init("Petabits", "Pb", 125_000_000_000_000),
            .init("Petabytes", "PB", 1_000_000_000_000_000), .init("Exabits", "Eb", 125_000_000_000_000_000),
            .init("Exabytes", "EB", 1e18), .init("Zetabits", "Zb", 1.25e20), .init("Zetabytes", "ZB", 1e21),
            .init("Yottabits", "Yb", 1.25e23), .init("Yottabytes", "YB", 1e24),
            .init("Kibibits", "Kib", 128), .init("Mebibits", "Mib", 131_072), .init("Gibibits", "Gib", 134_217_728),
            .init("Tebibits", "Tib", 137_438_953_472), .init("Pebibits", "Pib", 140_737_488_355_328), .init("Pebibytes", "PiB", 1_125_899_906_842_624),
            .init("Exbibits", "Eib", 1.4411518807585587e17), .init("Exbibytes", "EiB", 1.152921504606847e18),
            .init("Zebibits", "Zib", 1.475739525896764e20), .init("Zebibytes", "ZiB", 1.1805916207174113e21),
            .init("Yobibits", "Yib", 1.5111572745182865e23), .init("Yobibytes", "YiB", 1.2089258196146292e24),
            .init("Floppy disk", "floppy", 1_474_560), .init("CD", "CD", 734_003_200), .init("DVD", "DVD", 5_046_586_573)
        ]
        }
    }
}

enum ConversionModel {
    static func convert(_ value: Double, from source: ConversionUnit, to target: ConversionUnit) -> Double {
        let canonical = value * source.scale + source.offset
        return (canonical - target.offset) / target.scale
    }

    static func parse(_ text: String, locale: Locale = .current) -> Double? {
        guard let normalized = NumericText.normalized(text, locale: locale) else { return nil }
        return Double(normalized)
    }

    static func format(_ value: Double, locale: Locale = .current, maximumFractionDigits: Int = 8) -> String {
        guard value.isFinite else { return "—" }
        if value != 0, abs(value) < pow(10, Double(-maximumFractionDigits)) {
            let scientific = NumberFormatter()
            scientific.locale = locale
            scientific.numberStyle = .scientific
            scientific.maximumFractionDigits = maximumFractionDigits
            scientific.minimumFractionDigits = 0
            return scientific.string(from: NSNumber(value: value)) ?? String(value)
        }
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = maximumFractionDigits
        formatter.usesGroupingSeparator = true
        return formatter.string(from: NSNumber(value: value)) ?? String(value)
    }

    static func swapFormat(_ value: Double, locale: Locale = .current) -> String {
        guard value.isFinite else { return "" }
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false
        formatter.maximumSignificantDigits = 17
        formatter.minimumSignificantDigits = 1
        return formatter.string(from: NSNumber(value: value)) ?? String(value)
    }
}

struct ConversionSelection: Codable, Equatable {
    var input: String
    var sourceName: String
    var targetName: String
}

enum ConversionPreferences {
    private static let key = "conversion-selections"

    static func load(_ category: ConversionCategory, defaults: UserDefaults = .standard) -> ConversionSelection? {
        guard let data = defaults.data(forKey: key),
              let values = try? JSONDecoder().decode([String: ConversionSelection].self, from: data) else { return nil }
        return values[category.rawValue]
    }

    static func save(_ selection: ConversionSelection, for category: ConversionCategory, defaults: UserDefaults = .standard) {
        var values = (defaults.data(forKey: key).flatMap { try? JSONDecoder().decode([String: ConversionSelection].self, from: $0) }) ?? [:]
        values[category.rawValue] = selection
        if let data = try? JSONEncoder().encode(values) { defaults.set(data, forKey: key) }
    }
}
