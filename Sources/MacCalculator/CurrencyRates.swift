import Foundation
import Combine

enum CurrencyRateProvider: String, CaseIterable, Identifiable, Codable {
    case frankfurter, ecb
    var id: String { rawValue }
    var title: String { self == .frankfurter ? "Frankfurter · broad reference rates" : "European Central Bank" }
    var endpoint: URL {
        switch self {
        case .frankfurter: URL(string: "https://api.frankfurter.dev/v2/rates?base=EUR")!
        case .ecb: URL(string: "https://www.ecb.europa.eu/stats/eurofxref/eurofxref-daily.xml")!
        }
    }
    fileprivate var currencyMetadataEndpoint: URL { URL(string: "https://api.frankfurter.dev/v2/currencies")! }
    fileprivate var cacheSuffix: String { ".\(rawValue)" }
}

struct ECBRateSnapshot: Codable, Equatable {
    let date: String
    let rates: [String: Decimal]
    var rateDates: [String: String]? = nil
    var provider: CurrencyRateProvider? = nil

    func rate(from source: String, to target: String, amount: Decimal) -> Decimal? {
        guard let sourceRate = rates[source], let targetRate = rates[target], sourceRate > 0, targetRate > 0 else { return nil }
        let result = amount / sourceRate * targetRate
        return result.isNaN || !NSDecimalNumber(decimal: result).doubleValue.isFinite ? nil : result
    }

    func referenceDates(from source: String, to target: String) -> [(String, String)] {
        let dates = rateDates ?? [:]
        if source == "EUR", target != "EUR" { return [(target, dates[target] ?? date)] }
        if target == "EUR", source != "EUR" { return [(source, dates[source] ?? date)] }
        let sourceDate = dates[source] ?? date
        let targetDate = dates[target] ?? date
        if sourceDate == targetDate { return [(source == target ? source : "\(source)/\(target)", sourceDate)] }
        return [(source, sourceDate), (target, targetDate)]
    }

    var isValid: Bool {
        guard ECBRateParser.isValidDate(date), rates["EUR"] == 1, rates.count > 1 else { return false }
        guard rates.allSatisfy({ code, value in
            ECBRateParser.isValidCurrencyCode(code) && value > 0 && NSDecimalNumber(decimal: value).doubleValue.isFinite
        }) else { return false }
        return (rateDates ?? [:]).allSatisfy { ECBRateParser.isValidCurrencyCode($0.key) && ECBRateParser.isValidDate($0.value) }
    }
}

enum ECBRateError: LocalizedError {
    case invalidXML, missingDate, missingRates, invalidRate, responseTooLarge, badResponse
    var errorDescription: String? {
        switch self {
        case .invalidXML: "The rate response could not be read."
        case .missingDate: "The rate response did not include a valid reference date."
        case .missingRates: "The rate response did not include currency rates."
        case .invalidRate: "The rate response included an invalid currency rate."
        case .responseTooLarge: "The rate response exceeded the 1 MB limit."
        case .badResponse: "The rate server returned an unsuccessful response."
        }
    }
}

enum ECBRateParser {
    static func parse(_ data: Data) throws -> ECBRateSnapshot {
        guard data.count <= 1_000_000 else { throw ECBRateError.responseTooLarge }
        let delegate = CubeParser()
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        guard parser.parse() else { throw ECBRateError.invalidXML }
        guard let date = delegate.date, isValidDate(date) else { throw ECBRateError.missingDate }
        guard !delegate.rates.isEmpty else { throw ECBRateError.missingRates }
        guard delegate.valid else { throw ECBRateError.invalidRate }
        var rates = delegate.rates
        if let explicitEUR = rates["EUR"], explicitEUR != 1 { throw ECBRateError.invalidRate }
        rates["EUR"] = 1
        let snapshot = ECBRateSnapshot(date: date, rates: rates, rateDates: Dictionary(uniqueKeysWithValues: rates.keys.map { ($0, date) }), provider: .ecb)
        guard snapshot.isValid else { throw ECBRateError.invalidRate }
        return snapshot
    }

    static func isValidDate(_ string: String) -> Bool {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.isLenient = false
        guard let date = formatter.date(from: string) else { return false }
        return formatter.string(from: date) == string
    }

    static func isValidCurrencyCode(_ code: String) -> Bool {
        code.range(of: "^[A-Z]{3}$", options: .regularExpression) != nil &&
            Locale.Currency.isoCurrencies.contains(where: { $0.identifier == code })
    }
}

enum FrankfurterRateParser {
    private struct Row: Decodable {
        let date: String
        let base: String
        let quote: String
        let rate: Decimal
    }

    static func parse(_ data: Data, allowedCurrencyCodes: Set<String>? = nil) throws -> ECBRateSnapshot {
        guard data.count <= 1_000_000 else { throw ECBRateError.responseTooLarge }
        guard let rows = try? JSONDecoder().decode([Row].self, from: data), !rows.isEmpty else { throw ECBRateError.invalidXML }
        var rates: [String: Decimal] = ["EUR": 1]
        var dates: [String: String] = [:]
        var seenCodes = Set<String>()
        for row in rows {
            guard ECBRateParser.isValidDate(row.date), row.base == "EUR",
                  row.quote != "EUR", row.quote.range(of: "^[A-Z0-9]{2,10}$", options: .regularExpression) != nil,
                  row.rate > 0, NSDecimalNumber(decimal: row.rate).doubleValue.isFinite,
                  seenCodes.insert(row.quote).inserted else { throw ECBRateError.invalidRate }
            // Frankfurter also returns non-currency assets such as crypto and metals; expose only ISO currencies.
            guard allowedCurrencyCodes?.contains(row.quote) ?? Locale.Currency.isoCurrencies.contains(where: { $0.identifier == row.quote }) else { continue }
            guard rates[row.quote] == nil else { throw ECBRateError.invalidRate }
            rates[row.quote] = row.rate
            dates[row.quote] = row.date
        }
        guard !dates.isEmpty else { throw ECBRateError.missingRates }
        let latestDate = dates.values.max()!
        dates["EUR"] = latestDate
        let snapshot = ECBRateSnapshot(date: latestDate, rates: rates, rateDates: dates, provider: .frankfurter)
        guard snapshot.isValid else { throw ECBRateError.invalidRate }
        return snapshot
    }
}

enum FrankfurterCurrencyParser {
    private struct Row: Decodable {
        let iso_code: String
        let type: String
        let end_date: String?
    }

    static func parse(_ data: Data) throws -> Set<String> {
        guard data.count <= 1_000_000,
              let rows = try? JSONDecoder().decode([Row].self, from: data), !rows.isEmpty else { throw ECBRateError.invalidXML }
        var codes = Set<String>()
        for row in rows where row.iso_code.range(of: "^[A-Z0-9]{2,10}$", options: .regularExpression) == nil {
            throw ECBRateError.invalidRate
        }
        let currencyRows = rows.filter { $0.type == "currency" }
        let newestCurrencyDate = currencyRows.compactMap(\.end_date).filter(ECBRateParser.isValidDate).max()
        let cutoff = newestCurrencyDate.flatMap { isoDateOffset($0, days: -7) }
        for row in currencyRows {
            if let endDate = row.end_date {
                guard ECBRateParser.isValidDate(endDate) else { throw ECBRateError.missingDate }
                if let cutoff, endDate < cutoff { continue }
            }
            guard row.iso_code.range(of: "^[A-Z]{3}$", options: .regularExpression) != nil,
                  codes.insert(row.iso_code).inserted else { throw ECBRateError.invalidRate }
        }
        return codes
    }

    private static func isoDateOffset(_ string: String, days: Int) -> String? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd"
        guard let date = formatter.date(from: string),
              let adjusted = formatter.calendar.date(byAdding: .day, value: days, to: date) else { return nil }
        return formatter.string(from: adjusted)
    }
}

private final class CubeParser: NSObject, XMLParserDelegate {
    var date: String?
    var rates: [String: Decimal] = [:]
    var valid = true
    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributesDict: [String: String] = [:]) {
        guard elementName == "Cube" else { return }
        if let time = attributesDict["time"] {
            if date != nil { valid = false }
            date = time
        }
        let code = attributesDict["currency"]
        let raw = attributesDict["rate"]
        if code == nil && raw == nil { return }
        guard let code, let raw, ECBRateParser.isValidCurrencyCode(code), rates[code] == nil,
              raw.range(of: "^[0-9]+(?:\\.[0-9]+)?$", options: .regularExpression) != nil,
              let value = Decimal(string: raw, locale: Locale(identifier: "en_US_POSIX")), value > 0,
              NSDecimalNumber(decimal: value).doubleValue.isFinite else { valid = false; return }
        rates[code] = value
    }
}

@MainActor final class CurrencyRates: ObservableObject {
    @Published private(set) var snapshot: ECBRateSnapshot?
    @Published private(set) var isRefreshing = false
    @Published private(set) var provider: CurrencyRateProvider
    @Published var error: String?
    private let defaults: UserDefaults
    private let cacheKey: String
    private let session: URLSession

    init(defaults: UserDefaults = .standard, cacheKey: String = "ecb-rate-snapshot", provider: CurrencyRateProvider = .frankfurter, session: URLSession? = nil) {
        self.defaults = defaults; self.cacheKey = cacheKey
        let activeProvider = CurrencyRateProvider(rawValue: defaults.string(forKey: cacheKey + ".provider") ?? "") ?? provider
        self.provider = activeProvider
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 12
        config.timeoutIntervalForResource = 20
        self.session = session ?? URLSession(configuration: config)
        if let saved = load(activeProvider) { snapshot = saved }
    }

    func selectProvider(_ newProvider: CurrencyRateProvider) {
        guard provider != newProvider else { return }
        provider = newProvider
        defaults.set(newProvider.rawValue, forKey: cacheKey + ".provider")
        snapshot = load(newProvider)
        error = nil
    }

    func refresh() async {
        guard !isRefreshing else { return }
        isRefreshing = true; defer { isRefreshing = false }
        let requestedProvider = provider
        do {
            let rateData = try await fetch(requestedProvider.endpoint)
            let parsed: ECBRateSnapshot
            if requestedProvider == .ecb {
                parsed = try ECBRateParser.parse(rateData)
            } else {
                let currencyData = try await fetch(requestedProvider.currencyMetadataEndpoint)
                let allowedCodes = try FrankfurterCurrencyParser.parse(currencyData)
                parsed = try FrankfurterRateParser.parse(rateData, allowedCurrencyCodes: allowedCodes)
            }
            guard provider == requestedProvider else { return }
            snapshot = parsed; error = nil
            if let encoded = try? JSONEncoder().encode(parsed) { defaults.set(encoded, forKey: key(for: requestedProvider)) }
        } catch {
            if provider == requestedProvider { self.error = error.localizedDescription }
        }
    }

    private func key(for provider: CurrencyRateProvider) -> String { cacheKey + provider.cacheSuffix }
    private func fetch(_ url: URL) async throws -> Data {
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 12)
        request.httpMethod = "GET"
        let (bytes, response) = try await session.bytes(for: request)
        guard let response = response as? HTTPURLResponse, (200...299).contains(response.statusCode) else { throw ECBRateError.badResponse }
        if response.expectedContentLength > 1_000_000 { throw ECBRateError.responseTooLarge }
        var data = Data()
        for try await byte in bytes {
            guard data.count < 1_000_000 else { throw ECBRateError.responseTooLarge }
            data.append(byte)
        }
        return data
    }
    private func load(_ provider: CurrencyRateProvider) -> ECBRateSnapshot? {
        if let data = defaults.data(forKey: key(for: provider)),
           let saved = try? JSONDecoder().decode(ECBRateSnapshot.self, from: data), saved.isValid,
           saved.provider == provider { return saved }
        // Migrate the prior app's single ECB cache without assigning it to the blended provider.
        guard provider == .ecb, let legacy = defaults.data(forKey: cacheKey),
              let saved = try? JSONDecoder().decode(ECBRateSnapshot.self, from: legacy), saved.isValid else { return nil }
        if let encoded = try? JSONEncoder().encode(saved) { defaults.set(encoded, forKey: key(for: .ecb)) }
        return saved
    }
}
