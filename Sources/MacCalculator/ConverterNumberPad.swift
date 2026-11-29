import SwiftUI

/// Windows converters share the same three-column numeric pad.
struct ConverterNumberPad: View {
    @Binding var input: String
    @Environment(\.locale) private var locale
    var body: some View {
        let decimal = locale.decimalSeparator ?? "."
        let rows = [["", "CE", "⌫"], ["7","8","9"], ["4","5","6"], ["1","2","3"], ["±","0",decimal]]
        VStack(spacing: 2) {
            ForEach(rows.indices, id: \.self) { row in
                HStack(spacing: 2) {
                    ForEach(rows[row].indices, id: \.self) { column in
                        let key = rows[row][column]
                        if key.isEmpty { Color.clear.frame(maxWidth: .infinity, maxHeight: .infinity) }
                        else {
                            Button { press(key, decimal: decimal) } label: {
                                Text(key).font(.system(size: 23)).frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle())
                            }.buttonStyle(WindowsKeyStyle(numeric: key != "CE" && key != "⌫"))
                                .accessibilityLabel(ui(key == "⌫" ? "Backspace" : key == "CE" ? "Clear input" : key == "±" ? "Change sign" : key))
                        }
                    }
                }.frame(maxHeight: .infinity)
            }
        }.frame(minHeight: 170, maxHeight: .infinity)
    }
    private func press(_ key: String, decimal: String) {
        switch key {
        case "CE": input = "0"
        case "⌫": input = input.count > 1 ? String(input.dropLast()) : "0"; if input == "-" { input = "0" }
        case "±": input = input.hasPrefix("-") ? String(input.dropFirst()) : "-" + input
        case decimal: if !input.contains(decimal) { input += decimal }
        default:
            if input == "0" { input = key } else if input == "-0" { input = "-" + key } else if input.count < 64 { input += key }
        }
    }
}
