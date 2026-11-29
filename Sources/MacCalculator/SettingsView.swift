import SwiftUI

struct CalculatorSettingsView:View {
    @AppStorage("appearance") private var appearance="system"
    @AppStorage("interface-language") private var language="system"
    @AppStorage("remember-calculation") private var rememberCalculation=true
    @AppStorage("remember-memory") private var rememberMemory=true
    var body:some View {
        Form {
            Section(ui("Appearance")) {
                Picker(ui("Theme"),selection:$appearance) {
                    Text(ui("System")).tag("system");Text(ui("Light")).tag("light");Text(ui("Dark")).tag("dark")
                }
                Picker(ui("Language"),selection:$language) {
                    Text(ui("System")).tag("system");Text("English").tag("en");Text("Italiano").tag("it")
                }
                Text(ui("Numbers and dates follow your macOS region.")).font(.caption).foregroundStyle(.secondary)
            }
            Section(ui("On launch")) {
                Toggle(ui("Restore the last calculation"),isOn:$rememberCalculation)
                Toggle(ui("Keep memory between launches"),isOn:$rememberMemory)
            }
            Section {
                Text(ui("Calculations, history and graph settings stay on this Mac. Currency refresh contacts the selected reference-rate provider.")).font(.caption).foregroundStyle(.secondary)
            }
        }.formStyle(.grouped).padding(8)
        .onChange(of:rememberCalculation) {_,enabled in if !enabled {UserDefaults.standard.removeObject(forKey:"calculation-session")}}
        .onChange(of:rememberMemory) {_,enabled in if !enabled {UserDefaults.standard.removeObject(forKey:"exact-memory")}}
        .preferredColorScheme(appearance == "dark" ? .dark : appearance == "light" ? .light : nil)
    }
}

struct KeyboardHelpView:View {
    @Environment(\.dismiss) private var dismiss
    private let rows:[(String,String)] = [
        ("⌘1 / ⌘2 / ⌘3","Standard / Scientific / Programmer"),("⌘4 / ⌘5","Graphing / Date calculation"),
        ("⌘C / ⌘V","Copy / Paste"),("⌘Z / ⇧⌘Z","Undo / Redo"),("⌘Y","History"),("⌥⌘T","Keep on top"),
        ("Return / =","Equals"),("Escape","Clear"),("Delete / ⌦","Backspace / Clear entry"),("F9","Change sign"),
        ("⌃M / ⌃R / ⌃P / ⌃Q / ⌃L","MS / MR / M+ / M− / MC"),
        ("Q / R / L / N / P","x² / 1/x / log / ln / π"),("S / O / T","sin / cos / tan"),("Shift + S / O / T","asin / acos / atan"),
        ("Control + S / O / T","sinh / cosh / tanh"),("F3 / F4 / F5","Scientific: GRAD / DEG / RAD"),
        ("F2 / F3 / F4 / F12","Programmer: QWORD / DWORD / WORD / BYTE"),("F5 / F6 / F7 / F8","Programmer: HEX / DEC / OCT / BIN"),
        ("& / | / ^ / ~ / < / >","Programmer: AND / OR / XOR / NOT / Lsh / Rsh"),("Space","Activate focused button")
    ]
    var body:some View {
        VStack(alignment:.leading,spacing:12) {
            Text(ui("Keyboard Shortcuts")).font(.title2.weight(.semibold))
            ScrollView {
                Grid(alignment:.leading,horizontalSpacing:20,verticalSpacing:12) {
                    ForEach(rows,id:\.0) {keys,description in
                        GridRow {Text(keys).font(.system(size:12,design:.monospaced)).textSelection(.enabled);Text(ui(description)).font(.system(size:12))}
                    }
                }.padding(.vertical,8)
            }
            Text(ui("Function keys may require Fn on Mac keyboards. Scientific shortcuts apply in Scientific mode.")).font(.caption).foregroundStyle(.secondary)
            HStack {Spacer();Button(ui("Done")) {dismiss()}.keyboardShortcut(.defaultAction)}
        }.padding(20).frame(width:600,height:540)
    }
}
