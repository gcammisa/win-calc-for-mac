import SwiftUI
import AppKit
import EngineBridge

enum CalculatorMode: Int, CaseIterable, Identifiable, Codable {
    case standard, scientific, programmer
    var id: Int { rawValue }
    var title: String { ["Standard", "Scientific", "Programmer"][rawValue] }
    var symbol: String { ["plus.forwardslash.minus", "function", "number"][rawValue] }
}
struct HistoryEntry: Codable, Identifiable {
    var id = UUID()
    let expression: String
    let result: String
    var mode: CalculatorMode? = nil
    var commands: [Int]? = nil
    var angle: Int? = nil
}

struct CalculationSession: Codable {
    var mode: CalculatorMode
    var commands: [Int]
    var angle: Int
    var radix: Int
    var wordSize: Int
    var exponential: Bool
}
@MainActor final class CalculatorModel: ObservableObject {
    private let defaults: UserDefaults
    private let engine: UnsafeMutableRawPointer
    @Published private(set) var canUndo = false
    @Published private(set) var canRedo = false
    @Published private(set) var inputEmpty = true
    @Published var showKeyboardHelp = false
    @Published var page: WorkspacePage = .calculator(.standard)
    @Published var memory: [String] = []
    @Published var angleCommand = 321
    @Published var scientificSecond = false
    @Published var exponential = false
    @Published var bitEditing = false
    @Published var display = "0"
    @Published var expression = ""
    @Published var isError = false
    @Published var mode: CalculatorMode = .standard
    @Published var history: [HistoryEntry] = []
    @Published var showHistory = true { didSet { defaults.set(showHistory, forKey: "show-history") } }
    @Published var alwaysOnTop = false
    @Published var radix = 314
    @Published var degrees = true
    @Published var wordSize = 317
    @Published var pasteError: String?
    private var historyRevision: UInt32 = 0
    private var eventRevision: UInt32 = 0
    private var commandLog: [Int] = []
    private var undoStates: [CalculationSession] = []
    private var redoStates: [CalculationSession] = []
    private var batchInput = false
    private var restoring = false
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        engine = calc_create()!
        if let data = defaults.data(forKey: "history"),
           let saved = try? JSONDecoder().decode([HistoryEntry].self, from: data) { history = saved }
        if defaults.object(forKey: "show-history") != nil { showHistory = defaults.bool(forKey: "show-history") }
        if (defaults.object(forKey:"remember-memory") == nil || defaults.bool(forKey:"remember-memory")), let memory = defaults.string(forKey: "exact-memory") { memory.withCString { _ = calc_memory_import(engine, $0) } }
        if (defaults.object(forKey:"remember-calculation") == nil || defaults.bool(forKey:"remember-calculation")), let data = defaults.data(forKey: "calculation-session"), let saved = try? JSONDecoder().decode(CalculationSession.self, from: data) {
            apply(saved)
        }
        refresh()
    }
    deinit { calc_destroy(engine) }
    private var session: CalculationSession {
        CalculationSession(mode: mode, commands: commandLog, angle: angleCommand, radix: radix, wordSize: wordSize, exponential: exponential)
    }
    private func pushUndo() {
        guard !batchInput, !restoring else { return }
        undoStates.append(session); undoStates = Array(undoStates.suffix(100)); redoStates = []
        canUndo = true; canRedo = false
    }
    private func saveSession() {
        guard !restoring, !batchInput else { return }
        if defaults.object(forKey:"remember-calculation") != nil && !defaults.bool(forKey:"remember-calculation") { defaults.removeObject(forKey:"calculation-session");return }
        defaults.set(try? JSONEncoder().encode(session), forKey: "calculation-session")
    }
    private func apply(_ saved: CalculationSession) {
        guard saved.commands.count <= 8192, saved.commands.allSatisfy({ Int32(exactly: $0) != nil }), (321...323).contains(saved.angle), (313...316).contains(saved.radix), (317...320).contains(saved.wordSize) else { return }
        let commands = saved.commands.map(Int32.init)
        let success = commands.withUnsafeBufferPointer { calc_replay(engine, $0.baseAddress, UInt32($0.count), Int32(saved.mode.rawValue), Int32(saved.angle)) }
        guard success != 0 else { return }
        mode = saved.mode; page = .calculator(saved.mode); commandLog = saved.commands
        angleCommand = saved.angle; degrees = saved.angle == 321; radix = saved.radix; wordSize = saved.wordSize; exponential = saved.exponential
        historyRevision = calc_history_revision(engine)
        eventRevision = calc_event_revision(engine)
    }
    func undo() {
        guard let previous = undoStates.popLast() else { return }
        redoStates.append(session); restoring = true; apply(previous); refresh(); restoring = false
        canUndo = !undoStates.isEmpty; canRedo = !redoStates.isEmpty; saveSession()
    }
    func redo() {
        guard let next = redoStates.popLast() else { return }
        undoStates.append(session); restoring = true; apply(next); refresh(); restoring = false
        canUndo = !undoStates.isEmpty; canRedo = !redoStates.isEmpty; saveSession()
    }
    func send(_ command: Int) {
        if let action = [122:5, 123:1, 124:0, 125:2, 126:3][command] { memoryAction(action); return }
        if isError && command != 81 && command != 82 {
            let recovers = (130...145).contains(command) || (700...763).contains(command) || [83,84,127].contains(command)
            guard recovers else { return }
            pushUndo(); calc_send(engine, 81); commandLog = [81]
        } else { pushUndo() }
        if command == 81 { commandLog = [81] } else { commandLog.append(command) }
        calc_send(engine, Int32(command))
        // Random is replaced by the actual generated operand, never re-rolled by undo/relaunch.
        if command == 600 { commandLog = stateCommands() }
        if (321...323).contains(command) { angleCommand = command; degrees = command == 321 }
        if (313...316).contains(command) { radix = command }
        if (317...320).contains(command) { wordSize = command }
        if commandLog.count > 8192 { commandLog = stateCommands() }
        refresh(); saveSession()
    }
    private func stateCommands() -> [Int] { String(cString: calc_state_commands(engine)).split(separator: ",").compactMap { Int($0) } }
    func select(_ newMode: CalculatorMode) {
        if newMode == mode { page = .calculator(newMode); return }
        page = .calculator(newMode)
        mode = newMode
        commandLog = []; undoStates = []; redoStates = []; canUndo = false; canRedo = false
        calc_mode(engine, Int32(mode.rawValue))
        radix = 314; wordSize = 317
        angleCommand = 321; degrees = true; exponential = false; scientificSecond = false; bitEditing = false
        if newMode == .programmer { calc_send(engine, 317); commandLog = [317] }
        if newMode == .scientific { calc_send(engine, 321) }
        historyRevision = calc_history_revision(engine)
        refresh(); saveSession()
    }
    func refresh() {
        display = String(cString: calc_display(engine))
        expression = String(cString: calc_expression(engine))
        isError = calc_error(engine) != 0
        let count = Int(calc_history_count(engine))
        if calc_history_revision(engine) != historyRevision && count > 0 {
            let index = UInt32(count - 1)
            let expression = String(cString: calc_history_expression(engine, index))
            let result = String(cString: calc_history_result(engine, index))
            let codes = String(cString: calc_history_commands(engine, index)).split(separator: ",").compactMap { Int($0) }
            history.insert(HistoryEntry(expression: expression, result: result, mode: mode, commands: codes, angle: angleCommand), at: 0)
            history = Array(history.prefix(100))
            persist()
        }
        historyRevision = calc_history_revision(engine)
        memory = (0..<calc_memory_count(engine)).map { String(cString: calc_memory_value(engine, $0)) }
        inputEmpty = calc_input_empty(engine) != 0
        if calc_event_revision(engine) != eventRevision {
            eventRevision = calc_event_revision(engine)
            let message = [1:"Maximum digits reached", 2:"No matching opening parenthesis", 3:"Memory updated"][Int(calc_event_code(engine))]
            if let message, !restoring, let app = NSApp {
                NSAccessibility.post(element: app, notification: .announcementRequested,
                    userInfo: [.announcement: ui(message), .priority: NSAccessibilityPriorityLevel.high.rawValue])
            }
        }
    }
    func navigate(_ page: WorkspacePage) {
        if case .calculator(let selected) = page { select(selected) } else { self.page = page }
    }
    func memoryAction(_ action: Int, index: Int = 0) {
        if action == 1 { pushUndo() }
        calc_memory_action(engine, Int32(action), UInt32(index))
        if action == 1 { commandLog = stateCommands() }
        refresh()
        if defaults.object(forKey:"remember-memory") == nil || defaults.bool(forKey:"remember-memory") { defaults.set(String(cString: calc_memory_export(engine)), forKey: "exact-memory") }
        else { defaults.removeObject(forKey:"exact-memory") }
        saveSession()
    }
    func setRadix(_ command: Int) {
        send(command)
    }
    func cycleAngle() {
        angleCommand = angleCommand == 323 ? 321 : angleCommand + 1
        degrees = angleCommand == 321; send(angleCommand)
    }
    var wordBits: Int { [317:64,318:32,319:16,320:8][wordSize, default:64] }
    var bitValue: UInt64 { UInt64(baseValue(16), radix:16) ?? 0 }
    func toggleBit(_ bit: Int) { guard bit < wordBits else { return }; send(700 + bit) }
    var localizedDisplay: String { isError ? ui(display) : NumericText.localized(display) }
    var localizedExpression: String { NumericText.localized(expression) }
    var modeHistory: [HistoryEntry] { history.filter { ($0.mode ?? .standard) == mode } }
    func restoreHistory(_ entry: HistoryEntry) {
        guard var codes = entry.commands, !codes.isEmpty else { enterNumber(NumericText.localized(entry.result)); return }
        pushUndo()
        if codes.last != 121 { codes.append(121) }
        let saved = CalculationSession(mode: entry.mode ?? .standard, commands: codes, angle: entry.angle ?? 321, radix: 314, wordSize: 317, exponential: false)
        restoring = true; apply(saved); refresh(); restoring = false; saveSession()
    }
    func removeHistory(_ entry: HistoryEntry) { history.removeAll { $0.id == entry.id }; persist() }
    func exportHistory() {
        let panel = NSSavePanel(); panel.nameFieldStringValue = "Calculator History.txt"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let text = history.map { "\($0.expression) \($0.result)" }.joined(separator: "\n")
        do { try text.write(to: url, atomically: true, encoding: .utf8) } catch { pasteError = error.localizedDescription }
    }
    func persist() { defaults.set(try? JSONEncoder().encode(history), forKey: "history") }
    func clearHistory() { history.removeAll { ($0.mode ?? .standard) == mode }; calc_history_clear(engine); historyRevision = calc_history_revision(engine); persist() }
    func baseValue(_ base: UInt32) -> String { String(cString: calc_radix(engine, base)) }
    func copy() { NSPasteboard.general.clearContents(); NSPasteboard.general.setString(localizedDisplay, forType: .string) }
    func paste() {
        guard let text = NSPasteboard.general.string(forType: .string) else { return }
        enterNumber(text)
    }
    func enterNumber(_ input: String) {
        guard let text = mode == .programmer ? input.trimmingCharacters(in: .whitespacesAndNewlines) : NumericText.normalized(input) else {
            pasteError = "Invalid number or digit grouping."; return
        }
        let pattern = mode == .programmer ? (radix == 313 ? "^-?[0-9A-Fa-f]+$" : radix == 316 ? "^-?[01]+$" : radix == 315 ? "^-?[0-7]+$" : "^-?[0-9]+$") : "^-?(?:[0-9]+(?:\\.[0-9]*)?|\\.[0-9]+)(?:[eE][+-]?[0-9]+)?$"
        guard text.count <= 64, text.range(of: pattern, options: .regularExpression) != nil else {
            pasteError = "Paste a valid number using the current number format and base."
            return
        }
        if mode != .programmer {
            let limit = mode == .standard ? 16 : 32
            guard text.components(separatedBy: CharacterSet(charactersIn: "eE"))[0].filter({ $0.isNumber }).count <= limit else {
                pasteError = "This mode accepts up to \(limit) input digits. Switch to Scientific for longer numbers."
                return
            }
        } else {
            let base = [313:16, 314:10, 315:8, 316:2][radix, default: 10]
            let magnitude = text.hasPrefix("-") ? String(text.dropFirst()) : text
            let bits = [317:64, 318:32, 319:16, 320:8][wordSize, default: 64]
            guard let value = UInt64(magnitude, radix: base), bits == 64 || value < (UInt64(1) << bits) else {
                pasteError = "That number does not fit in the selected word size."
                return
            }
        }
        pushUndo(); batchInput = true
        defer { batchInput = false; saveSession() }
        pasteError = nil
        send(82)
        if mode != .programmer {
            let parts = text.lowercased().components(separatedBy: "e")
            let mantissa = parts[0]
            for ch in mantissa where ch != "-" {
                if ch == "." { send(84) } else if let n = ch.wholeNumberValue { send(130+n) }
            }
            if mantissa.hasPrefix("-") { send(80) }
            if parts.count == 2 {
                send(127)
                for ch in parts[1] where ch != "-" && ch != "+" { if let n = ch.wholeNumberValue { send(130+n) } }
                if parts[1].hasPrefix("-") { send(80) }
            }
            return
        }
        for ch in text.uppercased() where ch != "-" {
            if ch == "." { send(84) }
            else if let value = ch.hexDigitValue { send(130 + value) }
        }
        if text.hasPrefix("-") { send(80) }
    }
    func handleKey(_ event: NSEvent) -> Bool {
        guard case .calculator = page else { return false }
        if let command = CalculatorKeyboard.command(for: event, mode: mode, radix: radix, second: scientificSecond) {
            send(command); return true
        }
        return false
    }
}
