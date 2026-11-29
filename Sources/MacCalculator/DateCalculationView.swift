import SwiftUI
import Foundation

struct DateDifference {
    let years: Int
    let months: Int
    let weeks: Int
    let days: Int
    let totalDays: Int
    let isReversed: Bool
}

enum DateCalculationModel {
    static let minimumYear = 1601
    static let maximumYear = 9999
    enum Direction: String, CaseIterable, Identifiable {
        case add, subtract
        var id: String { rawValue }
        var title: String { ui(self == .add ? "Add" : "Subtract") }
        var sign: Int { self == .add ? 1 : -1 }
    }

    static func difference(from firstDate: Date, to secondDate: Date, calendar: Calendar = .current) -> DateDifference {
        let first = calendar.startOfDay(for: firstDate)
        let second = calendar.startOfDay(for: secondDate)
        let isReversed = second < first
        let earlier = min(first, second)
        let later = max(first, second)
        let parts = calendar.dateComponents([.year, .month, .day], from: earlier, to: later)
        let totalDays = calendar.dateComponents([.day], from: earlier, to: later).day ?? 0
        let componentDays = parts.day ?? 0
        return DateDifference(years: parts.year ?? 0, months: parts.month ?? 0, weeks: componentDays / 7, days: componentDays % 7, totalDays: totalDays, isReversed: isReversed)
    }

    static func amount(_ text: String) -> Int? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return 0 }
        guard trimmed.range(of: #"^[0-9]{1,3}$"#, options: .regularExpression) != nil,
              let value = Int(trimmed), value <= 999 else { return nil }
        return value
    }

    static func calculate(from date: Date, years: Int, months: Int, days: Int, direction: Direction = .add, calendar: Calendar = .current) -> Date? {
        guard (0...999).contains(years), (0...999).contains(months), (0...999).contains(days), isInWindowsRange(date, timeZone: calendar.timeZone) else { return nil }
        let additions: [(Calendar.Component, Int)] = direction == .add
            ? [(.year, years), (.month, months), (.day, days)]
            : [(.day, days), (.month, months), (.year, years)]
        var result = calendar.startOfDay(for: date)
        for (component, amount) in additions where amount != 0 {
            guard let next = calendar.date(byAdding: component, value: amount * direction.sign, to: result) else { return nil }
            result = next
        }
        return isInWindowsRange(result, timeZone: calendar.timeZone) ? result : nil
    }

    static func dateRange(calendar sourceCalendar: Calendar = .current) -> ClosedRange<Date> {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = sourceCalendar.timeZone
        let lower = calendar.date(from: DateComponents(year: minimumYear, month: 1, day: 1))!
        let upper = calendar.date(from: DateComponents(year: maximumYear, month: 12, day: 31, hour: 23, minute: 59, second: 59))!
        return lower...upper
    }

    static func isInWindowsRange(_ date: Date, timeZone: TimeZone = .current) -> Bool {
        var calendar = Calendar(identifier: .gregorian); calendar.timeZone = timeZone
        return dateRange(calendar: calendar).contains(date)
    }
}

struct DateCalculationView: View {
    private enum Mode: String, CaseIterable, Identifiable {
        case difference = "Difference"
        case addSubtract = "Add or subtract"
        var id: String { rawValue }
    }

    @State private var mode: Mode = .difference
    @State private var startDate = Calendar.current.startOfDay(for: Date())
    @State private var endDate = Calendar.current.startOfDay(for: Date())
    @State private var direction: DateCalculationModel.Direction = .add
    @State private var years = "0"
    @State private var months = "0"
    @State private var days = "0"
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale

    private var difference: DateDifference { DateCalculationModel.difference(from: startDate, to: endDate, calendar: calendar) }
    private var calculatedDate: Date? {
        guard let years = DateCalculationModel.amount(years), let months = DateCalculationModel.amount(months), let days = DateCalculationModel.amount(days) else { return nil }
        return DateCalculationModel.calculate(from: startDate, years: years, months: months, days: days, direction: direction, calendar: calendar)
    }
    private var dateFormatter: DateFormatter {
        let formatter = DateFormatter(); formatter.locale = locale; formatter.calendar = calendar
        formatter.dateStyle = .full; formatter.timeStyle = .none
        return formatter
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Picker(ui("Calculation"), selection: $mode) {
                    ForEach(Mode.allCases) { item in Text(ui(item.rawValue)).tag(item) }
                }.pickerStyle(.segmented)

                if mode == .difference { differenceForm }
                else { addSubtractForm }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var differenceForm: some View {
        VStack(alignment: .leading, spacing: 10) {
            dateField(title: "From date", date: $startDate)
            dateField(title: "To date", date: $endDate)
            VStack(alignment: .leading, spacing: 8) {
                Text(ui("Difference")).font(.system(size: 13, weight: .semibold))
                HStack(spacing: 0) {
                    componentValue(difference.totalDays, label: "total days")
                    componentValue(difference.years, label: "years")
                    componentValue(difference.months, label: "months")
                    componentValue(difference.days, label: "days")
                }
                HStack(spacing: 0) {
                    componentValue(difference.weeks, label: "weeks")
                    componentValue(difference.days, label: "remaining days")
                    Spacer(minLength: 0)
                    Button { copyDifference() } label: {
                        Label(ui("Copy result"), systemImage: "doc.on.doc").frame(minHeight: 40).contentShape(Rectangle())
                    }.buttonStyle(ControlButtonStyle()).accessibilityLabel(ui("Copy result"))
                }
                if difference.isReversed {
                    Text(ui("Dates are shown in chronological order.")).font(.caption).foregroundStyle(.secondary)
                }
            }.padding(.top, 5)
        }
    }

    private var addSubtractForm: some View {
        VStack(alignment: .leading, spacing: 12) {
            dateField(title: "Start date", date: $startDate)
            VStack(alignment: .leading, spacing: 10) {
                Text(ui("Amount")).font(.system(size: 13, weight: .semibold))
                Picker(ui("Direction"), selection: $direction) {
                    ForEach(DateCalculationModel.Direction.allCases) { item in Text(item.title).tag(item) }
                }.pickerStyle(.segmented)
                HStack(spacing: 8) {
                    amountField("Years", value: $years)
                    amountField("Months", value: $months)
                    amountField("Days", value: $days)
                }
            }.padding(.vertical, 8)
            VStack(alignment: .leading, spacing: 6) {
                Text(ui("Resulting date")).font(.system(size: 13, weight: .semibold))
                HStack {
                    Text(calculatedDate.map { dateFormatter.string(from: $0) } ?? ui("Enter valid amounts (0–999)"))
                        .font(.system(size: 19, weight: .medium, design: .rounded)).lineLimit(2).minimumScaleFactor(0.75)
                        .accessibilityLabel(ui("Resulting date"))
                    Spacer(minLength: 0)
                    Button { copyCalculatedDate() } label: {
                        Image(systemName: "doc.on.doc").frame(minWidth: 40, minHeight: 40).contentShape(Rectangle())
                    }.buttonStyle(ControlButtonStyle()).disabled(calculatedDate == nil)
                        .help(ui("Copy result")).accessibilityLabel(ui("Copy result"))
                }
            }.padding(.top, 6)
        }
    }

    private func dateField(title: String, date: Binding<Date>) -> some View {
        HStack(spacing: 8) {
            Text(ui(title)).font(.system(size: 13)).foregroundStyle(.secondary)
            Spacer(minLength: 4)
            DatePicker(ui(title), selection: date, in: DateCalculationModel.dateRange(calendar: calendar), displayedComponents: .date).labelsHidden().datePickerStyle(.compact)
                .fixedSize()
        }
        .padding(.vertical, 5)
        .overlay(alignment: .bottom) { Rectangle().fill(Color.primary.opacity(0.12)).frame(height: 0.5) }
    }

    private func amountField(_ title: String, value: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(ui(title)).font(.caption).foregroundStyle(.secondary)
            TextField("0", text: value).textFieldStyle(.roundedBorder)
                .font(.system(.body, design: .rounded)).accessibilityLabel(ui(title))
                .onChange(of: value.wrappedValue) { _, newValue in
                    let filtered = String(newValue.filter { $0 >= "0" && $0 <= "9" }.prefix(3))
                    if filtered != newValue { value.wrappedValue = filtered }
                }
        }.frame(maxWidth: .infinity)
    }

    private func componentValue(_ value: Int, label: String) -> some View {
        VStack(spacing: 3) {
            Text("\(value)").font(.system(size: 22, weight: .semibold, design: .rounded)).contentTransition(.numericText())
            Text(ui(label)).font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7)
        }.frame(maxWidth: .infinity)
    }

    private func copyDifference() {
        let text = "\(difference.years) years, \(difference.months) months, \(difference.weeks) weeks, \(difference.days) days (\(difference.totalDays) total days)"
        NSPasteboard.general.clearContents(); NSPasteboard.general.setString(text, forType: .string)
    }

    private func copyCalculatedDate() {
        guard let calculatedDate else { return }
        NSPasteboard.general.clearContents(); NSPasteboard.general.setString(dateFormatter.string(from: calculatedDate), forType: .string)
    }
}
