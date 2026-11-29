import SwiftUI

struct CurrencyView: View {
    private enum EditedSide { case source, target }
    @StateObject private var rates: CurrencyRates
    @State private var amount = "1"
    @State private var targetAmount = ""
    @State private var editedSide: EditedSide = .source
    @State private var source = "EUR"
    @State private var target = "USD"
    @State private var copied = false

    init() { _rates = StateObject(wrappedValue: CurrencyRates()) }
    init(rates: CurrencyRates) { _rates = StateObject(wrappedValue: rates) }

    private var currencies: [String] { (rates.snapshot?.rates.keys.map { $0 } ?? ["EUR", "USD"]).sorted() }
    private var sourceBinding: Binding<String> {
        Binding(get: { amount }, set: { amount = $0; editedSide = .source; syncTarget() })
    }
    private var targetBinding: Binding<String> {
        Binding(get: { targetAmount }, set: { targetAmount = $0; editedSide = .target; syncSource() })
    }
    private var converted: Decimal? {
        guard let value = Self.decimal(from: amount) else { return nil }
        return rates.snapshot?.rate(from: source, to: target, amount: value)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            sourcePanel
            swapButton
            targetPanel
            copyButton
            ConverterNumberPad(input: sourceBinding)
            rateSourcePicker
            referenceStatus
            errorStatus
            sourceLink
        }
        .padding(.horizontal, 12).padding(.top, 6).padding(.bottom, 8)
        .onAppear { validateSelections(); updateActiveSideValue() }
        .onChange(of: rates.snapshot) { _, _ in validateSelections(); updateActiveSideValue() }
        .onChange(of: amount) { _, _ in copied = false }
        .onChange(of: source) { _, _ in copied = false; updateActiveSideValue() }
        .onChange(of: target) { _, _ in copied = false; updateActiveSideValue() }
        .onChange(of: targetAmount) { _, _ in copied = false }
        .task { await rates.refresh() }
    }

    private var sourcePanel: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(ui("From")).font(.caption).foregroundStyle(.secondary)
            TextField(ui("Amount"), text: sourceBinding).textFieldStyle(.plain)
                .font(.system(size: 30, weight: .medium)).accessibilityLabel(ui("Amount"))
            currencyPicker("From", selection: $source)
        }
    }

    private var swapButton: some View {
        Button { swapCurrencies() } label: {
            Image(systemName: "arrow.up.arrow.down").frame(maxWidth: .infinity).frame(height: 36).contentShape(Rectangle())
        }.buttonStyle(ControlButtonStyle()).help(ui("Swap currencies")).accessibilityLabel(ui("Swap currencies"))
    }

    private var targetPanel: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(ui("To")).font(.caption).foregroundStyle(.secondary)
            TextField(ui("Converted amount"), text: targetBinding)
                .font(.system(size: 30, weight: .medium)).lineLimit(1).minimumScaleFactor(0.5)
                .textFieldStyle(.plain).accessibilityLabel(ui("Converted amount"))
            currencyPicker("To", selection: $target)
        }
    }

    private var copyButton: some View {
        Button { copyTargetResult() } label: {
            Label(ui(copied ? "Copied" : "Copy result"), systemImage: copied ? "checkmark" : "doc.on.doc")
                .frame(maxWidth: .infinity, minHeight: 40).contentShape(Rectangle())
        }.buttonStyle(ControlButtonStyle()).disabled(Self.decimal(from: targetAmount) == nil)
            .accessibilityLabel(ui("Copy result"))
    }

    private var rateSourcePicker: some View {
        Picker(ui("Rate source"), selection: Binding(get: { rates.provider }, set: changeProvider)) {
            ForEach(CurrencyRateProvider.allCases) { provider in Text(ui(provider.title)).tag(provider) }
        }.pickerStyle(.menu)
    }

    private var referenceStatus: some View {
        HStack {
            Text(ui("Reference rates") + ": " + (rates.snapshot.map { dateDescription($0) } ?? ui("Rates not loaded")))
                .font(.system(size: 11)).foregroundStyle(.secondary)
            Spacer(minLength: 2)
            Button { Task { await rates.refresh() } } label: {
                Group {
                    if rates.isRefreshing { ProgressView().controlSize(.mini) }
                    else { Image(systemName: "arrow.clockwise") }
                }.frame(width: 36, height: 36).contentShape(Rectangle())
            }.buttonStyle(ControlButtonStyle()).disabled(rates.isRefreshing).help(ui("Refresh"))
                .accessibilityLabel(ui("Refresh"))
        }
    }

    @ViewBuilder private var errorStatus: some View {
        if let error = rates.error {
            Text(ui(rates.snapshot == nil ? "Rates are unavailable. Check your connection and retry." : "Showing cached rates; refresh failed."))
                .font(.system(size: 10)).foregroundStyle(.orange).help(error)
        }
    }

    private var sourceLink: some View {
        Link(ui(rates.provider == .ecb ? "Source: European Central Bank · daily reference rates" : "Source: Frankfurter · blended central-bank reference rates"), destination: rates.provider.endpoint)
            .font(.system(size: 10))
            .help(ui(rates.provider == .ecb ? "ECB reference rates are published on working days and are not live trading rates." : "Frankfurter aggregates published reference rates from central banks and official sources; these are not live trading rates."))
    }
    private func currencyPicker(_ title: String, selection: Binding<String>) -> some View {
        Picker(ui(title), selection: selection) {
            ForEach(currencies, id: \.self) { code in
                Text(code + " — " + (Locale.current.localizedString(forCurrencyCode: code) ?? code)).tag(code)
            }
        }.labelsHidden().pickerStyle(.menu)
    }

    private func validateSelections() {
        let available = Set(currencies)
        if !available.contains(source) { source = "EUR" }
        if !available.contains(target) { target = available.contains("USD") ? "USD" : (currencies.first ?? "EUR") }
    }
    private func changeProvider(_ value: CurrencyRateProvider) {
        rates.selectProvider(value)
        validateSelections()
        updateActiveSideValue()
        Task { await rates.refresh() }
    }
    private func syncTarget() {
        guard editedSide == .source, let converted else { targetAmount = ""; return }
        targetAmount = Self.preciseFormatted(converted)
    }
    private func syncSource() {
        guard editedSide == .target, let value = Self.decimal(from: targetAmount),
              let sourceValue = rates.snapshot?.rate(from: target, to: source, amount: value) else { return }
        amount = Self.preciseFormatted(sourceValue)
    }
    private func updateActiveSideValue() {
        if editedSide == .source { syncTarget() } else { syncSource() }
    }
    private func swapCurrencies() {
        let oldSourceAmount = amount
        let oldTargetAmount = targetAmount
        let previousSource = source
        source = target; target = previousSource
        amount = oldTargetAmount.isEmpty ? oldSourceAmount : oldTargetAmount
        targetAmount = oldSourceAmount
        editedSide = .source
    }
    private func dateDescription(_ snapshot: ECBRateSnapshot) -> String {
        let values = snapshot.referenceDates(from: source, to: target)
        return values.map { "\($0.0) \($0.1)" }.joined(separator: " · ")
    }
    private func copyTargetResult() {
        guard let result = Self.decimal(from: targetAmount) else { return }
        NSPasteboard.general.clearContents(); NSPasteboard.general.setString("\(Self.formatted(result)) \(target)", forType: .string)
        copied = true
    }
    static func decimal(from input: String) -> Decimal? {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: " ", with: "")
        guard !text.isEmpty else { return nil }
        // When both marks occur, the last one is the decimal separator; otherwise accept either.
        let normalized: String
        if let comma = text.lastIndex(of: ","), let dot = text.lastIndex(of: ".") {
            let decimalMark = comma > dot ? "," : "."
            let groupingMark = decimalMark == "," ? "." : ","
            let escapedGroupingMark = groupingMark == "." ? "\\." : ","
            let parts = text.components(separatedBy: decimalMark)
            guard parts.count == 2, parts[1].allSatisfy(\.isNumber),
                  parts[0].range(of: "^[+-]?[0-9]{1,3}(?:\(escapedGroupingMark)[0-9]{3})+$", options: .regularExpression) != nil else { return nil }
            normalized = text.replacingOccurrences(of: groupingMark, with: "").replacingOccurrences(of: decimalMark, with: ".")
        } else { normalized = text.replacingOccurrences(of: ",", with: ".") }
        guard normalized.range(of: "^[+-]?(?:[0-9]+(?:\\.[0-9]*)?|\\.[0-9]+)$", options: .regularExpression) != nil else { return nil }
        guard let value = Decimal(string: normalized, locale: Locale(identifier: "en_US_POSIX")), NSDecimalNumber(decimal: value).doubleValue.isFinite else { return nil }
        return value
    }
    static func formatted(_ value: Decimal) -> String {
        let formatter = NumberFormatter(); formatter.numberStyle = .decimal; formatter.maximumFractionDigits = 8
        formatter.minimumFractionDigits = 0
        return formatter.string(from: NSDecimalNumber(decimal: value)) ?? NSDecimalNumber(decimal: value).stringValue
    }
    private static func preciseFormatted(_ value: Decimal) -> String {
        let formatter = NumberFormatter(); formatter.numberStyle = .decimal; formatter.maximumFractionDigits = 15
        formatter.minimumFractionDigits = 0; formatter.usesGroupingSeparator = false
        return formatter.string(from: NSDecimalNumber(decimal: value)) ?? NSDecimalNumber(decimal: value).stringValue
    }
}
