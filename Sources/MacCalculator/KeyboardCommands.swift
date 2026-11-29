import AppKit

/// Maps physical keyboard shortcuts to CalcManager opcodes. App-level commands
/// (navigation, copy/paste, and history-panel controls) stay with the app menus.
enum CalculatorKeyboard {
    static func command(for event: NSEvent, mode: CalculatorMode, radix: Int, second: Bool = false) -> Int? {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        // Keep normal macOS command/option shortcuts and alternate-character input intact.
        guard !flags.contains(.command), !flags.contains(.option) else { return nil }
        let control = flags.contains(.control)
        let shift = flags.contains(.shift)
        let key = event.charactersIgnoringModifiers?.uppercased().first

        if control {
            if !shift, let key, let memory = ["M":124, "R":123, "P":125, "Q":126, "L":122][String(key)] {
                return memory
            }
            guard mode == .scientific else { return nil }
            guard let key else { return nil }
            let plain: [Character: Int] = ["S":105, "O":106, "T":107, "U":406, "I":408, "J":410]
            let inverse: [Character: Int] = ["S":206, "O":207, "T":208, "U":407, "I":409, "J":411]
            if let command = (shift ? inverse[key] : plain[key]) { return command }
            if shift { return nil }
            return ["D":321, "G":117, "N":205, "Y":96][String(key)]
        }

        // These F-key bindings differ by mode in the upstream resource file.
        switch event.keyCode {
        case 101: return 80 // F9: sign
        case 99 where mode == .scientific: return 323 // F3: gradians
        case 118 where mode == .scientific: return 321 // F4: degrees
        case 96 where mode == .scientific: return 322 // F5: radians
        case 120 where mode == .programmer: return 317 // F2: QWORD
        case 99 where mode == .programmer: return 318 // F3: DWORD
        case 118 where mode == .programmer: return 319 // F4: WORD
        case 111 where mode == .programmer: return 320 // F12: BYTE
        case 96 where mode == .programmer: return 313 // F5: HEX
        case 97 where mode == .programmer: return 314 // F6: DEC
        case 98 where mode == .programmer: return 315 // F7: OCT
        case 100 where mode == .programmer: return 316 // F8: BIN
        case 51: return 83 // Backspace
        case 117: return 82 // Delete: clear entry
        case 53: return 81 // Escape: clear
        case 36, 76: return 121 // Return or keypad Enter: equals
        case 65 where mode != .programmer: return 84 // Keypad decimal
        default: break
        }

        // Normal character shortcuts are mode-aware just like the upstream XAML controls.
        if let chars = event.characters, let character = chars.first {
            if let digit = character.wholeNumberValue, (0...9).contains(digit) { return 130 + digit }
            if mode != .programmer,
               character == "." || character == "," || String(character) == (Locale.current.decimalSeparator ?? ".") {
                return 84
            }
            switch character {
            case "+": return 93
            case "-": return 94
            case "*": return 92
            case "/": return 91
            case "=": return 121
            case "(": return mode == .standard ? nil : 128
            case ")": return mode == .standard ? nil : 129
            case "%": return mode == .standard ? 118 : 95
            case "^": return mode == .scientific ? 97 : mode == .programmer ? 88 : nil
            default: break
            }
            if mode == .scientific {
                let scientificCharacters: [Character: Int] = [
                    "!":113, "@":second ? 116 : 110, "#":112, "[":414, "]":415, "|":413
                ]
                if let command = scientificCharacters[character] { return command }
            }
            if mode == .programmer {
                let programmerCharacters: [Character: Int] = [
                    "&":86, "|":87, "~":101, "<":89, ">":90, ".":501, "\\":502
                ]
                if let command = programmerCharacters[character] { return command }
            }
        }

        guard let key else { return nil }
        if mode == .programmer {
            if radix == 313, let digit = key.hexDigitValue, digit >= 10 { return 130 + digit }
            return nil
        }

        if mode == .scientific {
            if shift {
                let inverse: [Character: Int] = ["S":202, "O":203, "T":204, "U":401, "I":403, "J":405]
                if let command = inverse[key] { return command }
                return ["L":500, "R":600, "E":601][String(key)]
            }
            let scientific: [Character: Int] = [
                "Q":second ? 112 : 111, "R":114, "L":109, "N":108, "M":115, "P":120,
                "S":102, "O":103, "T":104, "U":400, "I":402, "J":404,
                "X":127, "E":127, "V":119, "Y":second ? 96 : 97, "G":412, "B":116
            ]
            return scientific[key]
        }

        // Standard mode shares square, reciprocal, and exponent shortcuts.
        let standard: [Character: Int] = ["Q":111, "R":114, "E":127]
        return standard[key]
    }
}
