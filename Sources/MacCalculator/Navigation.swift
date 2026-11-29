import SwiftUI

enum WorkspacePage: Hashable {
    case calculator(CalculatorMode), graphing, date, currency, conversion(ConversionCategory)
    var title: String {
        switch self {
        case .calculator(let mode): return ui(mode.title)
        case .graphing: return ui("Graphing")
        case .date: return ui("Date calculation")
        case .currency: return ui("Currency")
        case .conversion(let category): return ui(category.title)
        }
    }
    var symbol: String {
        switch self {
        case .calculator(let mode): return mode.symbol
        case .graphing: return "chart.xyaxis.line"
        case .date: return "calendar"
        case .currency: return "dollarsign.arrow.circlepath"
        case .conversion(let category): return category.symbol
        }
    }
    static var calculators: [Self] { [.calculator(.standard), .calculator(.scientific), .graphing, .calculator(.programmer), .date] }
}
func ui(_ text: String) -> String {
    let preference=UserDefaults.standard.string(forKey:"interface-language") ?? "system"
    let italian=preference == "it" || (preference == "system" && Locale.preferredLanguages.first?.hasPrefix("it") == true)
    guard italian else { return text }
    return ItalianStrings.values[text] ?? ["Standard":"Standard", "Scientific":"Scientifica", "Programmer":"Programmatore", "Graphing":"Grafici", "Date calculation":"Calcolo della data", "Currency":"Valuta", "Calculator":"Calcolatrice", "Converter":"Convertitore", "History":"Cronologia", "Memory":"Memoria", "No history yet":"Non c’è ancora una cronologia", "There’s nothing saved in memory":"Non c’è nulla salvato in memoria", "Clear history":"Cancella cronologia", "Clear memory":"Cancella memoria", "Copy result":"Copia risultato", "Paste number":"Incolla numero", "Keep on top":"Sempre in primo piano", "Navigation":"Navigazione", "Trigonometry":"Trigonometria", "Function":"Funzione", "Bitwise":"Bit per bit", "Bit shift":"Spostamento bit", "Bit editing":"Modifica bit", "Keypad":"Tastierino", "Use result":"Usa risultato", "Unable to paste":"Impossibile incollare", "Show history":"Mostra cronologia", "Settings":"Impostazioni"][text] ?? text
}

enum NumericText {
    /// The C++ engine uses invariant text. The boundary converts once, preserving every digit.
    static func localized(_ invariant: String, locale: Locale = .current) -> String {
        let decimal = locale.decimalSeparator ?? "."
        let group = locale.groupingSeparator ?? ","
        return invariant.replacingOccurrences(of: ",", with: "\u{1F}")
            .replacingOccurrences(of: ".", with: decimal).replacingOccurrences(of: "\u{1F}", with: group)
    }
    static func normalized(_ input: String, locale: Locale = .current) -> String? {
        var text = input.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "−", with: "-")
        let decimal = locale.decimalSeparator ?? "."
        let grouping = locale.groupingSeparator ?? ","
        // A period remains accepted for ungrouped decimal text copied from developer tools.
        if decimal != ".", !text.contains(decimal), text.contains(".") {
            let unsigned = text.hasPrefix("-") || text.hasPrefix("+") ? String(text.dropFirst()) : text
            if unsigned.range(of: "^[0-9]{1,3}(?:\\.[0-9]{3})+$", options: .regularExpression) == nil {
                text = text.replacingOccurrences(of: ".", with: decimal)
            }
        }
        let parts = text.components(separatedBy: decimal)
        guard parts.count <= 2 else { return nil }
        var whole = parts[0]
        if whole.contains(grouping) {
            let escaped = NSRegularExpression.escapedPattern(for: grouping)
            guard whole.range(of: "^[+-]?[0-9]{1,3}(?:" + escaped + "[0-9]{3})+$", options: .regularExpression) != nil else { return nil }
            whole = whole.replacingOccurrences(of: grouping, with: "")
        }
        let result = whole + (parts.count == 2 ? "." + parts[1] : "")
        guard result.range(of: "^[+-]?(?:[0-9]+(?:\\.[0-9]*)?|\\.[0-9]+)(?:[eE][+-]?[0-9]+)?$", options: .regularExpression) != nil else { return nil }
        return result.hasPrefix("+") ? String(result.dropFirst()) : result
    }
}

struct GraphUndoActions {
    let undo: () -> Void
    let redo: () -> Void
}
private struct GraphUndoKey: FocusedValueKey { typealias Value = GraphUndoActions }
extension FocusedValues {
    var graphUndo: GraphUndoActions? {
        get { self[GraphUndoKey.self] }
        set { self[GraphUndoKey.self] = newValue }
    }
}
