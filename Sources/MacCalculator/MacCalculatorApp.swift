import SwiftUI
import AppKit

@main struct MacCalculatorApp: App {
    @FocusedValue(\.graphUndo) private var graphUndo
    @StateObject private var model = CalculatorModel()
    @AppStorage("appearance") private var appearance = "system"
    @AppStorage("interface-language") private var language = "system"
    var body: some Scene {
        Window(ui("Calculator"), id: "calculator") {
            CalculatorView(model: model).id(language).frame(minWidth: 340, minHeight: 540)
                .preferredColorScheme(appearance == "dark" ? .dark : appearance == "light" ? .light : nil)
        }
        .defaultSize(width: 820, height: 620)
        .windowToolbarStyle(.unifiedCompact)
        .commands {
            CommandGroup(replacing:.undoRedo) {
                Button(ui("Undo")) {
                    if let editor=NSApp.keyWindow?.firstResponder as? NSTextView,editor.isEditable {editor.undoManager?.undo()}
                    else if let graphUndo {graphUndo.undo()}
                    else if case .calculator = model.page {model.undo()}
                }.keyboardShortcut("z")
                Button(ui("Redo")) {
                    if let editor=NSApp.keyWindow?.firstResponder as? NSTextView,editor.isEditable {editor.undoManager?.redo()}
                    else if let graphUndo {graphUndo.redo()}
                    else if case .calculator = model.page {model.redo()}
                }.keyboardShortcut("z",modifiers:[.command,.shift])
            }
            CommandGroup(after:.help) {
                Button(ui("Keyboard Shortcuts")) {model.showKeyboardHelp=true}.keyboardShortcut("/",modifiers:[.command])
            }
            CommandGroup(replacing: .pasteboard) {
                Button(ui("Cut")) {
                    NSApp.sendAction(#selector(NSText.cut(_:)), to: nil, from: nil)
                }.keyboardShortcut("x")
                Button(ui("Copy result")) {
                    if !NSApp.sendAction(#selector(NSText.copy(_:)), to: nil, from: nil), case .calculator = model.page { model.copy() }
                }.keyboardShortcut("c")
                Button(ui("Paste number")) {
                    if !NSApp.sendAction(#selector(NSText.paste(_:)), to: nil, from: nil), case .calculator = model.page { model.paste() }
                }.keyboardShortcut("v")
                Button(ui("Select All")) { NSApp.sendAction(#selector(NSText.selectAll(_:)), to: nil, from: nil) }.keyboardShortcut("a")
            }
            CommandMenu(ui("Calculator")) {
                ForEach(CalculatorMode.allCases) { mode in
                    Button(ui(mode.title)) { model.select(mode) }.keyboardShortcut(KeyEquivalent(Character(String(mode.rawValue + 1))), modifiers: .command)
                }
                Button(ui("Graphing")) { model.navigate(.graphing) }.keyboardShortcut("4")
                Button(ui("Date calculation")) { model.navigate(.date) }.keyboardShortcut("5")
                Divider()
                Menu(ui("Converter")) {
                    Button(ui("Currency")) { model.navigate(.currency) }
                    ForEach(ConversionCategory.allCases) { category in
                        Button(ui(category.title)) { model.navigate(.conversion(category)) }
                    }
                }
                Divider()
                Button(ui("Clear")) { if case .calculator = model.page { model.send(81) } }.keyboardShortcut(.escape, modifiers: [])
                Toggle(ui("Show history"), isOn: $model.showHistory).keyboardShortcut("y")
                Toggle(ui("Keep on top"), isOn: $model.alwaysOnTop).keyboardShortcut("t", modifiers: [.command, .option])
            }
        }
        Settings { CalculatorSettingsView().frame(width:420) }
    }
}

struct KeyHandler: NSViewRepresentable {
    let model: CalculatorModel
    var navigationOpen: Bool
    var onEscape: () -> Bool = { false }
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        let coordinator = context.coordinator
        coordinator.navigationOpen = navigationOpen
        coordinator.monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak view] event in
            guard let window = view?.window, event.window === window, window.isKeyWindow else { return event }
            if let editor = window.firstResponder as? NSTextView, editor.isEditable { return event }
            if event.keyCode == 53 && onEscape() { return nil }
            if coordinator.navigationOpen { return event }
            return model.handleKey(event) ? nil : event
        }
        return view
    }
    func updateNSView(_ view: NSView, context: Context) {
        context.coordinator.navigationOpen = navigationOpen
        DispatchQueue.main.async { view.window?.level = model.alwaysOnTop ? .floating : .normal }
    }
    func makeCoordinator() -> Coordinator { Coordinator() }
    static func dismantleNSView(_ view: NSView, coordinator: Coordinator) {
        if let monitor = coordinator.monitor { NSEvent.removeMonitor(monitor) }
    }
    class Coordinator {
        var monitor: Any?
        var navigationOpen = false
    }
}
