import SwiftUI

struct ConversionView: View {
    let category: ConversionCategory
    @State private var input = "1"
    @State private var sourceIndex = 0
    @State private var targetIndex = 1
    @State private var copied = false
    @FocusState private var inputFocused: Bool
    @Environment(\.locale) private var locale

    private var units: [ConversionUnit] { category.units }
    private var parsedValue: Double? { ConversionModel.parse(input, locale: locale) }
    private var result: String {
        guard let value = parsedValue, units.indices.contains(sourceIndex), units.indices.contains(targetIndex) else { return "—" }
        return ConversionModel.format(ConversionModel.convert(value, from: units[sourceIndex], to: units[targetIndex]), locale: locale)
    }
    private var convertedValue: Double? {
        guard let value = parsedValue, units.indices.contains(sourceIndex), units.indices.contains(targetIndex) else { return nil }
        return ConversionModel.convert(value, from: units[sourceIndex], to: units[targetIndex])
    }

    var body: some View {
        VStack(spacing: 0) {
            valuePanel(title: "From", value: $input, unitIndex: $sourceIndex, editable: true)
            HStack {
                Spacer()
                Button(action: swapUnits) {
                    Image(systemName: "arrow.up.arrow.down")
                        .font(.system(size: 14, weight: .semibold))
                        .frame(width: 40, height: 32)
                        .contentShape(Rectangle())
                }
                .buttonStyle(ControlButtonStyle()).help(ui("Swap units")).accessibilityLabel(ui("Swap units"))
                Spacer()
            }.frame(height: 34)
            valuePanel(title: "To", value: .constant(result), unitIndex: $targetIndex, editable: false)
            keypad.frame(maxHeight: .infinity, alignment: .bottom).padding(.top, 10)
        }
        .padding(.horizontal, 12)
        .padding(.top, 6)
        .padding(.bottom, 8)
        .background(Color(nsColor: .windowBackgroundColor))
        .onChange(of: category) { oldCategory, newCategory in
            saveSelection(for: oldCategory)
            restoreSelection(for: newCategory)
        }
        .onChange(of: input) { _, _ in saveSelection(for: category); copied = false }
        .onChange(of: sourceIndex) { _, _ in saveSelection(for: category); copied = false }
        .onChange(of: targetIndex) { _, _ in saveSelection(for: category); copied = false }
        .onAppear { restoreSelection(for: category) }
    }

    private func valuePanel(title: String, value: Binding<String>, unitIndex: Binding<Int>, editable: Bool) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(ui(title)).font(.system(size: 12)).foregroundStyle(.secondary)
            Group {
                if editable {
                    TextField(ui("Value to convert"), text: value)
                        .focused($inputFocused)
                        .accessibilityLabel(ui("Value to convert"))
                } else {
                    HStack(spacing: 4) {
                        Text(value.wrappedValue).textSelection(.enabled)
                            .accessibilityLabel(ui("Converted value")).accessibilityValue(value.wrappedValue)
                        Spacer(minLength: 2)
                        Button { copyResult() } label: {
                            Image(systemName: copied ? "checkmark" : "doc.on.doc")
                                .frame(minWidth: 36, minHeight: 36).contentShape(Rectangle())
                        }
                        .buttonStyle(ControlButtonStyle()).disabled(convertedValue == nil)
                        .help(ui("Copy result")).accessibilityLabel(ui("Copy result"))
                    }
                }
            }
            .font(.system(size: 34, weight: .medium, design: .rounded))
            .textFieldStyle(.plain)
            .lineLimit(1).minimumScaleFactor(0.55)
            Picker(ui(editable ? "From unit" : "To unit"), selection: unitIndex) {
                ForEach(units.indices, id: \.self) { index in
                    Text(ui(units[index].name)).tag(index)
                }
            }
            .pickerStyle(.menu)
            .labelsHidden()
            .font(.system(size: 13))
            .accessibilityLabel(ui(editable ? "From unit" : "To unit"))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 6)
        .overlay(alignment: .bottom) { Rectangle().fill(Color.primary.opacity(0.12)).frame(height: 0.5) }
    }

    private var keypad: some View { ConverterNumberPad(input: $input) }
    private func swapUnits() {
        let convertedValue = self.convertedValue
        swap(&sourceIndex, &targetIndex)
        if let convertedValue { input = ConversionModel.swapFormat(convertedValue, locale: locale) }
    }
    private func copyResult() {
        guard let convertedValue else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(ConversionModel.format(convertedValue, locale: locale), forType: .string)
        copied = true
    }
    private func restoreSelection(for category: ConversionCategory) {
        let units = category.units
        let saved = ConversionPreferences.load(category)
        input = saved?.input ?? "1"
        sourceIndex = saved.flatMap { saved in units.firstIndex { $0.name == saved.sourceName } } ?? 0
        targetIndex = saved.flatMap { saved in units.firstIndex { $0.name == saved.targetName } } ?? min(1, max(0, units.count - 1))
    }
    private func saveSelection(for category: ConversionCategory) {
        let units = category.units
        guard units.indices.contains(sourceIndex), units.indices.contains(targetIndex) else { return }
        ConversionPreferences.save(.init(input: input, sourceName: units[sourceIndex].name, targetName: units[targetIndex].name), for: category)
    }
}
