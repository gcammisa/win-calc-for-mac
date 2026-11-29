import SwiftUI
import AppKit

struct CalculatorView: View {
    @ObservedObject var model: CalculatorModel
    @State private var navigation = false
    @StateObject private var windowLayout = HistoryWindowLayout()
    @State private var memoryTab = false
    var body: some View {
        GeometryReader { _ in
            ZStack(alignment: .leading) {
                HStack(spacing: 0) {
                    VStack(spacing: 0) {
                        header
                        switch model.page {
                        case .calculator: calculator
                        case .graphing: GraphingView()
                        case .date: DateCalculationView()
                        case .currency: CurrencyView()
                        case .conversion(let category): ConversionView(category: category).id(category)
                        }
                    }.frame(width: windowLayout.calculatorWidth)
                        .frame(maxHeight: .infinity)
                    if windowLayout.presentation == .docked {
                        historyPanel.frame(width: HistoryWindowLayout.panelWidth)
                    }
                }
                .disabled(navigation)
                .accessibilityHidden(navigation)
                if navigation {
                    Color.black.opacity(0.18).onTapGesture { navigation = false }
                    navigationPanel.frame(width: 280).shadow(color: .black.opacity(0.2), radius: 15, x: 5)
                }
            }
            .animation(.easeInOut(duration: 0.15), value: navigation)
        }
        .background(HistoryWindowAttachment(layout: windowLayout, showHistory: model.showHistory && isCalculator).frame(width: 0, height: 0))
        .background(Color(nsColor: .windowBackgroundColor))
        .background(KeyHandler(model: model, navigationOpen: navigation, onEscape: {
            if navigation { navigation = false; return true }
            return false
        }).frame(width: 0, height: 0))
        .sheet(isPresented:$model.showKeyboardHelp) { KeyboardHelpView() }
        .alert(ui("Unable to paste"), isPresented: Binding(get: { model.pasteError != nil }, set: { if !$0 { model.pasteError = nil } })) {
            Button("OK") { model.pasteError = nil }
        } message: { Text(model.pasteError ?? "") }
    }
    private var isCalculator: Bool { if case .calculator = model.page { return true }; return false }
    private var header: some View {
        HStack(spacing: 8) {
            Button { navigation.toggle() } label: { Image(systemName: "line.3.horizontal").frame(width: 44, height: 44) }
                .accessibilityLabel(ui("Navigation"))
            Text(model.page.title).font(.system(size: 21, weight: .semibold)).lineLimit(1)
            if isCalculator && model.mode == .standard {
                Button { model.alwaysOnTop.toggle() } label: { Image(systemName: model.alwaysOnTop ? "pin.fill" : "pin").frame(width: 44, height: 44) }
                    .accessibilityLabel(ui("Keep on top")).foregroundStyle(model.alwaysOnTop ? Color.accentColor : .primary).help(ui("Keep on top"))
            }
            Spacer(minLength: 0)
            if isCalculator {
                Button {
                    model.showHistory.toggle()
                } label: { Image(systemName: "clock.arrow.circlepath").frame(width: 44, height: 44) }
                .accessibilityLabel(ui("History")).help(ui("History"))
                .popover(isPresented: Binding(get: { windowLayout.presentation == .popover }, set: { if !$0 { model.showHistory = false } })) { historyPanel.frame(width: 300, height: 440) }
            }
        }.buttonStyle(ControlButtonStyle()).padding(.horizontal, 8).frame(height: 48)
    }
    private var navigationPanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Button { navigation = false } label: { Image(systemName: "line.3.horizontal").frame(width: 44, height: 44) }
                    .accessibilityLabel(ui("Navigation"))
                Text(ui("Calculator")).font(.headline)
                Spacer()
            }.buttonStyle(ControlButtonStyle()).padding(.horizontal, 8).frame(height: 48)
            ScrollView {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(WorkspacePage.calculators, id: \.self) { navigationItem($0) }
                    Text(ui("Converter")).font(.system(size: 13, weight: .semibold)).padding(.horizontal, 18).padding(.top, 20).padding(.bottom, 8)
                    navigationItem(.currency)
                    ForEach(ConversionCategory.allCases) { navigationItem(.conversion($0)) }
                }.padding(.bottom, 12)
            }
        }.background(.regularMaterial)
    }
    private func navigationItem(_ page: WorkspacePage) -> some View {
        Button {
            model.navigate(page); navigation = false
        } label: {
            HStack(spacing: 15) {
                Capsule().fill(model.page == page ? Color.accentColor : .clear).frame(width: 3, height: 18)
                Image(systemName: page.symbol).frame(width: 20)
                Text(page.title).font(.system(size: 14))
                Spacer()
            }.padding(.trailing, 12).padding(.leading, 8)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
        }.buttonStyle(ControlButtonStyle(selected: model.page == page)).padding(.horizontal, 5)
    }
    private var calculator: some View {
        VStack(spacing: 5) {
            VStack(alignment: .trailing, spacing: 4) {
                Text(model.localizedExpression.isEmpty ? " " : model.localizedExpression)
                    .font(.system(size: 14)).foregroundStyle(.secondary).lineLimit(1)
                Text(model.localizedDisplay)
                    .font(.system(size: model.isError ? 25 : 45, weight: .semibold))
                    .foregroundStyle(model.isError ? .red : Color.primary)
                    .lineLimit(1).minimumScaleFactor(0.28).textSelection(.enabled)
                    .accessibilityLabel(ui("Result")).accessibilityValue(model.localizedDisplay)
                    .contextMenu { Button(ui("Copy result")) { model.copy() } }
            }.frame(maxWidth: .infinity, alignment: .trailing).frame(height: model.mode == .programmer ? 72 : 95).padding(.horizontal, 14)
            if model.mode == .programmer { programmerDisplay }
            if model.mode == .scientific {
                HStack(spacing: 22) {
                    Button { model.cycleAngle() } label: { Text([321:"DEG",322:"RAD",323:"GRAD"][model.angleCommand]!).frame(minWidth: 52, maxHeight: .infinity) }
                    Button { model.exponential.toggle(); model.send(119) } label: { Text("F-E").frame(width: 52).frame(maxHeight: .infinity) }.foregroundStyle(model.exponential ? Color.accentColor : .primary)
                    Spacer()
                }.font(.system(size: 13, weight: .medium)).buttonStyle(ControlButtonStyle()).frame(height: 32).padding(.horizontal, 4)
            }
            memoryControls
            if model.mode == .scientific { scientificMenus }
            if model.mode == .programmer { programmerMenus }
            if model.mode == .programmer && model.bitEditing { bitGrid } else { keypad }
        }.padding(.horizontal, 4).padding(.bottom, 4)
    }
    private var memoryControls: some View {
        HStack(spacing: 0) {
            ForEach([("MC",122),("MR",123),("M+",125),("M−",126),("MS",124)], id: \.0) { title, command in
                Button { model.send(command) } label: { Text(ui(title)).frame(maxWidth: .infinity, maxHeight: .infinity) }
                    .disabled((command == 122 || command == 123) && model.memory.isEmpty)
                    .accessibilityLabel([122:ui("Clear memory"),123:ui("Recall memory"),124:ui("Store in memory"),125:ui("Add to memory"),126:ui("Subtract from memory")][command]!)
            }
            Button { memoryTab = true; model.showHistory = true } label: { Text("M⌄").frame(maxWidth: .infinity, maxHeight: .infinity) }
                .disabled(model.memory.isEmpty).help(ui("Memory"))
        }.buttonStyle(ControlButtonStyle()).font(.system(size: 12, weight: .semibold)).frame(height: 32)
    }
    private var scientificMenus: some View {
        HStack(spacing: 18) {
            Menu {
                Section(ui("Trigonometry")) { functionButtons([("sin",102),("cos",103),("tan",104),("sec",400),("csc",402),("cot",404)]) }
                Section(ui("Inverse")) { functionButtons([("sin⁻¹",202),("cos⁻¹",203),("tan⁻¹",204),("sec⁻¹",401),("csc⁻¹",403),("cot⁻¹",405)]) }
                Section(ui("Hyperbolic")) { functionButtons([("sinh",105),("cosh",106),("tanh",107),("sech",406),("csch",408),("coth",410)]) }
                Section(ui("Inverse hyperbolic")) { functionButtons([("sinh⁻¹",206),("cosh⁻¹",207),("tanh⁻¹",208),("sech⁻¹",407),("csch⁻¹",409),("coth⁻¹",411)]) }
            } label: { Label(ui("Trigonometry"), systemImage: "triangle").padding(.horizontal, 6).frame(minHeight: 30).contentShape(Rectangle()) }
            Menu {
                functionButtons([("⌊x⌋",414),("⌈x⌉",415),("|x|",413),("rand",600),("→ dms",115),("→ deg",324),("Integer",98)])
            } label: { Label(ui("Function"), systemImage: "function").padding(.horizontal, 6).frame(minHeight: 30).contentShape(Rectangle()) }
            Spacer(minLength: 0)
        }.menuStyle(.borderlessButton).fixedSize(horizontal: true, vertical: true).font(.system(size: 12)).frame(height: 30).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 10)
    }
    private var programmerDisplay: some View {
        VStack(spacing: 1) {
            ForEach([("HEX",313,16),("DEC",314,10),("OCT",315,8),("BIN",316,2)], id: \.0) { name, command, base in
                Button { model.setRadix(command) } label: {
                    HStack(spacing: 12) {
                        Capsule().fill(model.radix == command ? Color.accentColor : .clear).frame(width: 3, height: 15)
                        Text(name).frame(width: 31, alignment: .leading)
                        Text(model.baseValue(UInt32(base))).lineLimit(1).minimumScaleFactor(0.4)
                        Spacer(minLength: 0)
                    }.font(.system(size: 12, design: .monospaced)).padding(.horizontal, 7).frame(height: 26).contentShape(Rectangle())
                        .background(model.radix == command ? Color.primary.opacity(0.045) : .clear, in: RoundedRectangle(cornerRadius: 3))
                }.buttonStyle(ControlButtonStyle())
            }
        }.padding(.vertical, 3)
    }
    private var programmerMenus: some View {
        VStack(spacing: 3) {
            HStack(spacing: 15) {
                Button { model.bitEditing = false } label: { Image(systemName: "square.grid.3x3").frame(width: 36, height: 32) }.foregroundStyle(!model.bitEditing ? Color.accentColor : .primary).help(ui("Keypad"))
                Button { model.bitEditing = true } label: { Image(systemName: "square.grid.4x3.fill").frame(width: 36, height: 32) }.foregroundStyle(model.bitEditing ? Color.accentColor : .primary).help(ui("Bit editing"))
                Menu {
                    ForEach([("QWORD",317),("DWORD",318),("WORD",319),("BYTE",320)], id: \.0) { title, cmd in
                        Button(title) { model.wordSize = cmd; model.send(cmd) }
                    }
                } label: { Text([317:"QWORD",318:"DWORD",319:"WORD",320:"BYTE"][model.wordSize]!) }
                Spacer()
            }.buttonStyle(ControlButtonStyle()).font(.system(size: 12)).frame(height: 32)
            HStack(spacing: 18) {
                Menu { functionButtons([("AND",86),("OR",87),("NOT",101),("NAND",501),("NOR",502),("XOR",88)]) } label: { Text(ui("Bitwise")).padding(.horizontal, 6).frame(minHeight: 30).contentShape(Rectangle()) }
                Menu { functionButtons([("Left shift",89),("Arithmetic right shift",90),("Logical right shift",505),("Rotate left",99),("Rotate right",100),("Rotate left through carry",416),("Rotate right through carry",417)]) } label: { Text(ui("Bit shift")).padding(.horizontal, 6).frame(minHeight: 30).contentShape(Rectangle()) }
                Spacer(minLength: 0)
            }.menuStyle(.borderlessButton).font(.system(size: 12)).frame(height: 30)
        }.padding(.horizontal, 10)
    }
    private var keypad: some View {
        let keys = keyRows
        return VStack(spacing: 2) {
            ForEach(keys.indices, id: \.self) { row in
                HStack(spacing: 2) {
                    ForEach(keys[row].indices, id: \.self) { column in
                        let key = keys[row][column]
                        Button {
                            if key.1 == -1 { model.scientificSecond.toggle() } else { model.send(key.1) }
                        } label: {
                            Text(key.0).font(.system(size: key.1 >= 130 && key.1 <= 139 ? 23 : 17, weight: .regular))
                                .lineLimit(1).minimumScaleFactor(0.5).frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle())
                        }
                        .buttonStyle(WindowsKeyStyle(numeric: (130...145).contains(key.1) || key.1 == 84 || key.1 == 80, equals: key.1 == 121, selected: key.1 == -1 && model.scientificSecond))
                        .disabled(disabled(key.1))
                        .accessibilityLabel(ui(keyName(key)))
                    }
                }.frame(maxHeight: .infinity)
            }
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    private var keyRows: [[(String, Int)]] {
        let decimal = Locale.current.decimalSeparator ?? "."
        if model.mode == .standard {
            return [[("%",118),("CE",82),("C",81),("⌫",83)],[("1/x",114),("x²",111),("²√x",110),("÷",91)],[("7",137),("8",138),("9",139),("×",92)],[("4",134),("5",135),("6",136),("−",94)],[("1",131),("2",132),("3",133),("+",93)],[("±",80),("0",130),(decimal,84),("=",121)]]
        }
        if model.mode == .programmer {
            return [[("A",140),("≪",89),("≫",90),(model.inputEmpty ? "C" : "CE",model.inputEmpty ? 81 : 82),("⌫",83)],[("B",141),("(",128),(")",129),("%",95),("÷",91)],[("C",142),("7",137),("8",138),("9",139),("×",92)],[("D",143),("4",134),("5",135),("6",136),("−",94)],[("E",144),("1",131),("2",132),("3",133),("+",93)],[("F",145),("±",80),("0",130),(decimal,84),("=",121)]]
        }
        let second = model.scientificSecond
        return [[("2nd",-1),("π",120),("e",601),(model.inputEmpty ? "C" : "CE",model.inputEmpty ? 81 : 82),("⌫",83)],[(second ? "x³" : "x²", second ? 112 : 111),("1/x",114),("|x|",413),("exp",127),("mod",95)],[(second ? "³√x" : "²√x",second ? 116 : 110),("(",128),(")",129),("n!",113),("÷",91)],[(second ? "ʸ√x" : "xʸ",second ? 96 : 97),("7",137),("8",138),("9",139),("×",92)],[(second ? "2ˣ" : "10ˣ",second ? 412 : 117),("4",134),("5",135),("6",136),("−",94)],[(second ? "logᵧx" : "log",second ? 500 : 109),("1",131),("2",132),("3",133),("+",93)],[(second ? "eˣ" : "ln",second ? 205 : 108),("±",80),("0",130),(decimal,84),("=",121)]]
    }
    private var bitGrid: some View {
        VStack(spacing: 5) {
            ForEach(0..<8) { row in
                HStack(spacing: 4) {
                    ForEach(0..<8) { column in
                        let bit = 63 - (row * 8 + column)
                        let set = model.bitValue & (UInt64(1) << bit) != 0
                        Button { model.toggleBit(bit) } label: {
                            VStack(spacing: 2) {
                                Text(set ? "1" : "0").font(.system(size: 20, design: .monospaced))
                                Text(String(bit)).font(.system(size: 9)).foregroundStyle(.secondary)
                            }.frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle())
                        }.buttonStyle(WindowsKeyStyle(numeric: true, equals: false, selected: set)).disabled(bit >= model.wordBits)
                            .accessibilityLabel("Bit \(bit), \(set ? 1 : 0)")
                    }
                }.frame(maxHeight: .infinity)
            }
        }.frame(maxHeight: .infinity)
    }
    private var historyPanel: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                panelTab(ui("History"), selected: !memoryTab) { memoryTab = false }
                panelTab(ui("Memory"), selected: memoryTab) { memoryTab = true }
                Spacer(minLength: 0)
            }.padding(.horizontal, 12).frame(height: 48)
            if memoryTab {
                if model.memory.isEmpty { panelEmpty(ui("There’s nothing saved in memory")) } else {
                    ScrollView {
                        VStack(spacing: 14) {
                            ForEach(model.memory.indices, id: \.self) { index in
                                VStack(alignment: .trailing, spacing: 8) {
                                    Button { model.memoryAction(1, index: index) } label: { Text(NumericText.localized(model.memory[index])).font(.system(size: 24, weight: .semibold)).frame(maxWidth: .infinity, alignment: .trailing).frame(minHeight: 36) }.buttonStyle(ControlButtonStyle())
                                    HStack {
                                        Spacer()
                                        Button { model.memoryAction(4, index: index) } label: { Text("MC").frame(width: 36, height: 32) }
                                        Button { model.memoryAction(2, index: index) } label: { Text("M+").frame(width: 36, height: 32) }
                                        Button { model.memoryAction(3, index: index) } label: { Text("M−").frame(width: 36, height: 32) }
                                    }.buttonStyle(ControlButtonStyle()).font(.system(size: 12))
                                }.padding(12).background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 5))
                            }
                        }.padding(12)
                    }
                }
            } else {
                if model.modeHistory.isEmpty || model.mode == .programmer { panelEmpty(ui("No history yet")) } else {
                    ScrollView {
                        LazyVStack(alignment: .trailing, spacing: 8) {
                            ForEach(model.modeHistory) { entry in
                                Button { model.restoreHistory(entry) } label: {
                                    VStack(alignment: .trailing, spacing: 7) {
                                        Text(NumericText.localized(entry.expression)).font(.system(size: 13)).foregroundStyle(.secondary)
                                        Text(NumericText.localized(entry.result)).font(.system(size: 25, weight: .semibold))
                                    }.frame(maxWidth: .infinity, alignment: .trailing).padding(14).contentShape(Rectangle())
                                }.buttonStyle(ControlButtonStyle()).contextMenu {
                                    Button(ui("Restore calculation")) { model.restoreHistory(entry) }
                                    Button(ui("Use result")) { model.enterNumber(NumericText.localized(entry.result)) }
                                    Button(ui("Copy result")) { copyText(NumericText.localized(entry.result)) }
                                    Button(ui("Copy calculation")) { copyText(NumericText.localized(entry.expression)+" "+NumericText.localized(entry.result)) }
                                    Divider()
                                    Button(role:.destructive) { model.removeHistory(entry) } label: { Text(ui("Delete calculation")) }
                                }
                            }
                        }
                    }
                }
            }
            HStack {
                if !memoryTab {
                    Button { model.exportHistory() } label: { Image(systemName:"square.and.arrow.up").frame(width:40,height:40) }
                        .buttonStyle(ControlButtonStyle()).disabled(model.history.isEmpty).help(ui("Export history…"))
                }
                Spacer()
                Button {
                    if memoryTab { model.memoryAction(5) } else { model.clearHistory() }
                } label: { Image(systemName: "trash").frame(width: 44, height: 44) }
                .buttonStyle(ControlButtonStyle()).disabled(memoryTab ? model.memory.isEmpty : model.modeHistory.isEmpty)
                .help(ui(memoryTab ? "Clear memory" : "Clear history"))
            }.padding(8)
        }.background(Color.primary.opacity(0.015))
    }
    private func panelTab(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Text(title).font(.system(size: 14, weight: selected ? .semibold : .regular))
                Capsule().fill(selected ? Color.accentColor : .clear).frame(height: 3)
            }.padding(.horizontal, 8).frame(minWidth: 80, minHeight: 40).contentShape(Rectangle())
        }.buttonStyle(ControlButtonStyle())
    }
    private func panelEmpty(_ text: String) -> some View { Text(text).font(.system(size: 14, weight: .semibold)).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).padding(20) }
    private func functionButtons(_ items: [(String, Int)]) -> some View {
        ForEach(items, id: \.1) { title, command in Button(ui(title)) { model.send(command) } }
    }
    private func disabled(_ command: Int) -> Bool {
        guard model.mode == .programmer else { return false }
        if command == 84 { return true }
        return (130...145).contains(command) && command - 130 >= [313:16,314:10,315:8,316:2][model.radix, default:10]
    }
    private func keyName(_ key: (String,Int)) -> String {
        if model.mode == .programmer && (140...145).contains(key.1) { return "Hexadecimal \(key.0)" }
        return [81:"Clear",82:"Clear entry",83:"Backspace",80:"Change sign",91:"Divide",92:"Multiply",93:"Add",94:"Subtract",121:"Equals",110:"Square root",-1:"Second functions"][key.1] ?? key.0
    }
    private func copyText(_ text: String) { NSPasteboard.general.clearContents(); NSPasteboard.general.setString(text, forType: .string) }
}

struct WindowsKeyStyle: ButtonStyle {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.isEnabled) private var enabled
    @State private var hover = false
    var numeric = false
    var equals = false
    var selected = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .foregroundStyle(equals ? (scheme == .dark ? Color.black : .white) : Color.primary.opacity(enabled ? 1 : 0.28))
            .background(equals ? Color.accentColor : selected ? Color.accentColor.opacity(0.18) : scheme == .dark ? Color(white: numeric ? 0.23 : 0.19) : Color(white: numeric ? 1 : 0.97))
            .overlay(Color.primary.opacity(configuration.isPressed ? 0.1 : hover ? 0.045 : 0))
            .clipShape(RoundedRectangle(cornerRadius: 4))
            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Color.primary.opacity(0.055), lineWidth: 0.5))
            .onHover { hover = $0 }
    }
}
