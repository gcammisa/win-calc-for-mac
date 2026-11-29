import XCTest
import Foundation
@testable import MacCalculator

private final class ECBURLProtocolFixture: URLProtocol {
    nonisolated(unsafe) static var payload = Data()
    nonisolated(unsafe) static var metadataPayload = Data()
    nonisolated(unsafe) static var shouldFail = false

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        if Self.shouldFail {
            client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
            return
        }
        let isMetadata = request.url?.path == "/v2/currencies"
        let type = request.url?.host == "api.frankfurter.dev" ? "application/json" : "application/xml"
        let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": type])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: isMetadata ? Self.metadataPayload : Self.payload)
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}

final class CurrencyTests: XCTestCase {
    private func xml(_ contents: String) -> Data { Data(contents.utf8) }

    func testParsesECBFixtureAndAddsEURBaseRate() throws {
        let data = xml("""
        <?xml version="1.0" encoding="UTF-8"?>
        <gesmes:Envelope xmlns:gesmes="http://www.gesmes.org/xml/2002-08-01" xmlns="http://www.ecb.int/vocabulary/2002-08-01/eurofxref">
          <Cube><Cube time="2026-11-10"><Cube currency="USD" rate="1.1584"/><Cube currency="JPY" rate="180.21"/></Cube></Cube>
        </gesmes:Envelope>
        """)
        let snapshot = try ECBRateParser.parse(data)
        XCTAssertEqual(snapshot.date, "2026-11-10")
        XCTAssertEqual(snapshot.rates["EUR"], 1)
        XCTAssertEqual(snapshot.rates["USD"], Decimal(string: "1.1584"))
    }

    func testRejectsMalformedXML() {
        XCTAssertThrowsError(try ECBRateParser.parse(xml("<Cube><Cube time='2026-01-01'>")))
    }

    func testRejectsBadRates() {
        for raw in ["0", "-1", "NaN", "oops"] {
            let data = xml("<Envelope><Cube time='2026-11-10'><Cube currency='USD' rate='\(raw)'/></Cube></Envelope>")
            XCTAssertThrowsError(try ECBRateParser.parse(data), "rate \(raw)")
        }
    }

    func testRejectsInvalidDateAndCurrencyNodes() {
        let invalidDate = xml("<Envelope><Cube time='2026-02-30'><Cube currency='USD' rate='1.2'/></Cube></Envelope>")
        XCTAssertThrowsError(try ECBRateParser.parse(invalidDate))
        let invalidCurrency = xml("<Envelope><Cube time='2026-11-10'><Cube currency='usd' rate='1.2'/></Cube></Envelope>")
        XCTAssertThrowsError(try ECBRateParser.parse(invalidCurrency))
        let partialNode = xml("<Envelope><Cube time='2026-11-10'><Cube currency='USD'/></Cube></Envelope>")
        XCTAssertThrowsError(try ECBRateParser.parse(partialNode))
    }

    func testRejectsDuplicateCurrencyRates() {
        let data = xml("<Envelope><Cube time='2026-11-10'><Cube currency='USD' rate='1.2'/><Cube currency='USD' rate='1.3'/></Cube></Envelope>")
        XCTAssertThrowsError(try ECBRateParser.parse(data))
    }

    func testParsesFrankfurterFixtureWithPerRateDatesAndISOOnly() throws {
        let data = Data("""
        [
          {"date":"2026-11-10","base":"EUR","quote":"USD","rate":1.15},
          {"date":"2026-11-09","base":"EUR","quote":"JPY","rate":180.2},
          {"date":"2026-11-10","base":"EUR","quote":"AAVE","rate":0.008}
        ]
        """.utf8)
        let snapshot = try FrankfurterRateParser.parse(data)
        XCTAssertEqual(snapshot.rates["EUR"], 1)
        XCTAssertEqual(snapshot.rates["USD"], Decimal(string: "1.15"))
        XCTAssertEqual(snapshot.referenceDates(from: "USD", to: "JPY").count, 2)
        XCTAssertNil(snapshot.rates["AAVE"])
    }

    func testFrankfurterParserRejectsDuplicateBadDateAndBadRates() {
        let duplicate = Data("[{\"date\":\"2026-11-10\",\"base\":\"EUR\",\"quote\":\"USD\",\"rate\":1.2},{\"date\":\"2026-11-10\",\"base\":\"EUR\",\"quote\":\"USD\",\"rate\":1.3}]".utf8)
        XCTAssertThrowsError(try FrankfurterRateParser.parse(duplicate))
        let invalidDate = Data("[{\"date\":\"2026-02-30\",\"base\":\"EUR\",\"quote\":\"USD\",\"rate\":1.2}]".utf8)
        XCTAssertThrowsError(try FrankfurterRateParser.parse(invalidDate))
        let invalidRate = Data("[{\"date\":\"2026-11-10\",\"base\":\"EUR\",\"quote\":\"USD\",\"rate\":0}]".utf8)
        XCTAssertThrowsError(try FrankfurterRateParser.parse(invalidRate))
    }

    func testFrankfurterMetadataKeepsOnlyCurrentCurrencies() throws {
        let data = Data("""
        [
          {"iso_code":"USD","type":"currency","end_date":"2026-11-11"},
          {"iso_code":"ADA","type":"crypto","end_date":"2026-11-11"},
          {"iso_code":"DEM","type":"currency","end_date":"2001-12-31"}
        ]
        """.utf8)
        XCTAssertEqual(try FrankfurterCurrencyParser.parse(data), ["USD"])
    }

    func testCrossConversionUsesEURBaseRates() throws {
        let snapshot = try ECBRateParser.parse(xml("<Envelope><Cube time='2026-11-10'><Cube currency='USD' rate='2'/><Cube currency='JPY' rate='3'/></Cube></Envelope>"))
        XCTAssertEqual(snapshot.rate(from: "USD", to: "JPY", amount: 10), Decimal(string: "15"))
        XCTAssertEqual(snapshot.rate(from: "EUR", to: "USD", amount: 2), Decimal(string: "4"))
    }

    func testAcceptsCommaOrDotDecimalInput() {
        XCTAssertEqual(CurrencyView.decimal(from: "12,50"), Decimal(string: "12.50"))
        XCTAssertEqual(CurrencyView.decimal(from: "12.50"), Decimal(string: "12.50"))
        XCTAssertEqual(CurrencyView.decimal(from: "1.234,50"), Decimal(string: "1234.50"))
        XCTAssertEqual(CurrencyView.decimal(from: "1,234.50"), Decimal(string: "1234.50"))
        XCTAssertNil(CurrencyView.decimal(from: "12abc"))
        XCTAssertNil(CurrencyView.decimal(from: "1,23,4"))
        XCTAssertNil(CurrencyView.decimal(from: "1.2.3"))
    }

    func testRateParserRejectsTrailingJunkAndConflictingEUR() {
        let trailing = xml("<Envelope><Cube time='2026-11-10'><Cube currency='USD' rate='1.2oops'/></Cube></Envelope>")
        XCTAssertThrowsError(try ECBRateParser.parse(trailing))
        let conflict = xml("<Envelope><Cube time='2026-11-10'><Cube currency='EUR' rate='1.1'/><Cube currency='USD' rate='1.2'/></Cube></Envelope>")
        XCTAssertThrowsError(try ECBRateParser.parse(conflict))
    }

    @MainActor func testRefreshCachesSuccessfulResponseAndRetainsCacheOnFailure() async {
        let suiteName = "CurrencyTests.\(UUID())"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }
        ECBURLProtocolFixture.payload = xml("<Envelope><Cube time='2026-11-10'><Cube currency='USD' rate='1.2'/></Cube></Envelope>")
        ECBURLProtocolFixture.shouldFail = false
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [ECBURLProtocolFixture.self]
        let successSession = URLSession(configuration: config)
        let model = CurrencyRates(defaults: defaults, cacheKey: "test-rates", provider: .ecb, session: successSession)
        await model.refresh()
        XCTAssertEqual(model.snapshot?.date, "2026-11-10")
        XCTAssertNotNil(defaults.data(forKey: "test-rates.ecb"))

        ECBURLProtocolFixture.shouldFail = true
        let failedSession = URLSession(configuration: config)
        let cachedModel = CurrencyRates(defaults: defaults, cacheKey: "test-rates", provider: .ecb, session: failedSession)
        await cachedModel.refresh()
        XCTAssertEqual(cachedModel.snapshot?.date, "2026-11-10")
        XCTAssertNotNil(cachedModel.error)
        ECBURLProtocolFixture.shouldFail = false
    }

    @MainActor func testFrankfurterCacheIsSeparateAndFailureKeepsItsSnapshot() async {
        let suiteName = "CurrencyTests.Frankfurter.\(UUID())"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }
        ECBURLProtocolFixture.payload = Data("[{\"date\":\"2026-11-10\",\"base\":\"EUR\",\"quote\":\"USD\",\"rate\":1.2}]".utf8)
        ECBURLProtocolFixture.metadataPayload = Data("[{\"iso_code\":\"USD\",\"type\":\"currency\",\"end_date\":\"2026-11-11\"}]".utf8)
        ECBURLProtocolFixture.shouldFail = false
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [ECBURLProtocolFixture.self]
        let model = CurrencyRates(defaults: defaults, cacheKey: "rates", session: URLSession(configuration: config))
        await model.refresh()
        XCTAssertEqual(model.provider, .frankfurter)
        XCTAssertNotNil(defaults.data(forKey: "rates.frankfurter"))
        XCTAssertNil(defaults.data(forKey: "rates.ecb"))

        model.selectProvider(.ecb)
        XCTAssertNil(model.snapshot)
        model.selectProvider(.frankfurter)
        XCTAssertEqual(model.snapshot?.date, "2026-11-10")
        ECBURLProtocolFixture.shouldFail = true
        await model.refresh()
        XCTAssertEqual(model.snapshot?.date, "2026-11-10")
        XCTAssertNotNil(model.error)
        ECBURLProtocolFixture.shouldFail = false
    }
}
