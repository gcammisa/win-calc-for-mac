import XCTest
@testable import MacCalculator

final class DateTests: XCTestCase {
    private func date(_ year: Int, _ month: Int, _ day: Int, calendar: Calendar) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }

    private func calendar(_ zone: String = "UTC") -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: zone)!
        return calendar
    }

    func testDifferenceAcrossLeapDayUsesCivilDays() {
        let cal = calendar()
        let result = DateCalculationModel.difference(from: date(2024, 2, 28, calendar: cal), to: date(2024, 3, 1, calendar: cal), calendar: cal)
        XCTAssertEqual(result.years, 0)
        XCTAssertEqual(result.months, 0)
        XCTAssertEqual(result.weeks, 0)
        XCTAssertEqual(result.days, 2)
        XCTAssertEqual(result.totalDays, 2)
        XCTAssertEqual(result.weeks, 0)
        XCTAssertEqual(result.days, 2)
        XCTAssertFalse(result.isReversed)
    }

    func testDifferenceAcrossDSTUsesCalendarDays() {
        let cal = calendar("America/Los_Angeles")
        let result = DateCalculationModel.difference(from: date(2024, 3, 9, calendar: cal), to: date(2024, 3, 11, calendar: cal), calendar: cal)
        XCTAssertEqual(result.totalDays, 2)
    }

    func testReverseDifferenceIsPositiveAndMarkedReversed() {
        let cal = calendar()
        let first = date(2025, 8, 1, calendar: cal)
        let second = date(2025, 5, 15, calendar: cal)
        let forward = DateCalculationModel.difference(from: second, to: first, calendar: cal)
        let reverse = DateCalculationModel.difference(from: first, to: second, calendar: cal)
        XCTAssertEqual(reverse.years, forward.years)
        XCTAssertEqual(reverse.months, forward.months)
        XCTAssertEqual(reverse.days, forward.days)
        XCTAssertEqual(reverse.totalDays, forward.totalDays)
        XCTAssertTrue(reverse.isReversed)
    }

    func testMonthEndDifferenceAndAddition() {
        let cal = calendar()
        let january31 = date(2025, 1, 31, calendar: cal)
        let february28 = date(2025, 2, 28, calendar: cal)
        let difference = DateCalculationModel.difference(from: january31, to: february28, calendar: cal)
        XCTAssertEqual(difference.totalDays, 28)
        let advanced = DateCalculationModel.calculate(from: january31, years: 0, months: 1, days: 0, calendar: cal)!
        XCTAssertEqual(advanced, february28)
    }

    func testAddYearToLeapDayClampsToValidCalendarDate() {
        let cal = calendar()
        let result = DateCalculationModel.calculate(from: date(2024, 2, 29, calendar: cal), years: 1, months: 0, days: 0, calendar: cal)!
        XCTAssertEqual(cal.component(.year, from: result), 2025)
        XCTAssertEqual(cal.component(.month, from: result), 2)
        XCTAssertEqual(cal.component(.day, from: result), 28)
    }

    func testSubtractMonthsAndDays() {
        let cal = calendar()
        let result = DateCalculationModel.calculate(from: date(2025, 3, 10, calendar: cal), years: 0, months: 1, days: 3, direction: .subtract, calendar: cal)!
        XCTAssertEqual(result, date(2025, 2, 7, calendar: cal))
    }

    func testAmountsAreBoundedAndBlankCountsAsZero() {
        XCTAssertEqual(DateCalculationModel.amount(""), 0)
        XCTAssertEqual(DateCalculationModel.amount("999"), 999)
        XCTAssertNil(DateCalculationModel.amount("1000"))
        XCTAssertNil(DateCalculationModel.amount("1.5"))
        XCTAssertNil(DateCalculationModel.calculate(from: Date(), years: Int.max, months: 0, days: 0))
    }

    func testDateRangeMatchesWindowsBoundsAndRejectsOverflow() {
        let range = DateCalculationModel.dateRange()
        XCTAssertEqual(Calendar(identifier: .gregorian).component(.year, from: range.lowerBound), 1601)
        XCTAssertEqual(Calendar(identifier: .gregorian).component(.year, from: range.upperBound), 9999)
        let cal = calendar()
        XCTAssertNil(DateCalculationModel.calculate(from: date(1601, 1, 1, calendar: cal), years: 1, months: 0, days: 0, direction: .subtract, calendar: cal))
        XCTAssertNil(DateCalculationModel.calculate(from: date(9999, 12, 31, calendar: cal), years: 1, months: 0, days: 0, calendar: cal))
        XCTAssertNil(DateCalculationModel.calculate(from: date(2025, 1, 1, calendar: cal), years: 1000, months: 0, days: 0, calendar: cal))
    }

    func testDifferenceIncludesWeeksAndRemainingDays() {
        let cal = calendar()
        let result = DateCalculationModel.difference(from: date(2025, 1, 1, calendar: cal), to: date(2025, 1, 17, calendar: cal), calendar: cal)
        XCTAssertEqual(result.totalDays, 16)
        XCTAssertEqual(result.weeks, 2)
        XCTAssertEqual(result.days, 2)
    }

    func testSubtractionAppliesDaysThenMonthsThenYears() {
        let cal = calendar()
        let start = date(2025, 3, 31, calendar: cal)
        let result = DateCalculationModel.calculate(from: start, years: 0, months: 1, days: 3, direction: .subtract, calendar: cal)
        XCTAssertEqual(result, date(2025, 2, 28, calendar: cal))
        let addResult = DateCalculationModel.calculate(from: start, years: 0, months: 1, days: 3, direction: .add, calendar: cal)
        XCTAssertEqual(addResult, date(2025, 5, 3, calendar: cal))
    }
}
