# Calculator for macOS

A native SwiftUI/AppKit calculator using Microsoft's Windows Calculator C++ engine. Version 0.2 follows Windows' keypad layouts, navigation, scientific functions, programmer tools, and history/memory panels while retaining the macOS window, menu bar, clipboard, appearance, and keyboard conventions.

[Manuale d’uso in italiano](docs/MANUALE.md)

## Build and run

```sh
./scripts/build-app.sh release --universal
open build/Calculator.app
```

Requires macOS 14 or later and Xcode command-line tools with Swift and C++ support. The release command builds a universal app and creates `build/Calculator-macOS.zip` plus its SHA-256 checksum. Open `Package.swift` in Xcode for development, or run `swift run MacCalculator`. For Developer ID signing and notarization, set `SIGN_IDENTITY` and `NOTARY_PROFILE` as described in [release notes](docs/RELEASE.md). The build does not install the app in Applications.

## Modes

- **Standard:** Windows' four-column keypad, immediate evaluation, percentages, reciprocal, square/root, repeated equals.
- **Scientific:** Windows' five-column keypad and “2nd” functions, parentheses/precedence, powers/roots, logarithms, factorial, trigonometric/inverse/hyperbolic functions, DEG/RAD/GRAD, scientific notation, rounding, random and DMS/degrees conversion.
- **Programmer:** Windows' five-column layout with A–F on the left; HEX/DEC/OCT/BIN; QWORD/DWORD/WORD/BYTE; AND/OR/NOT/XOR/NAND/NOR; arithmetic/logical shifts and rotations with/without carry; clickable 64-bit editor. Invalid digits and bits outside the selected word size are disabled.
- **Date calculation:** absolute difference in total civil days and calendar years/months/days; add/subtract years, months and days with leap-year/month-end/DST handling.
- **Unit conversion:** length, area, volume, weight/mass, temperature, energy, speed, time, power, pressure, angle and data; metric/imperial units, unit swapping and a Windows-style three-column pad.
- **Currency:** reference rates from [Frankfurter](https://frankfurter.dev/) or the [European Central Bank](https://www.ecb.europa.eu/stats/eurofxref/eurofxref-daily.xml), cross conversion, explicit reference date, manual/background refresh and cached rates when offline. No invented fallback rates. Coverage depends on the selected provider.
- **Graphing:** up to 14 editable equations, implicit curves and inequalities; labeled axes/adaptive grid; drag/pinch and zoom buttons; radian/degree trig; domain-error/discontinuity breaks. Supported syntax includes x, π/pi, e, + − × ÷, powers, implicit multiplication, parentheses, sin/cos/tan and inverses, sqrt/abs/ln/log/exp/floor/ceil. Equations and parameters are saved between launches.

The hamburger menu follows Windows' calculator/converter organization. History and Memory extend the main window by a fixed 280 points on the right, preserving the calculator width; closing the panel removes just that extra width. Full-screen windows, or windows without enough screen space to extend, use a popover instead of squeezing the keypad. Calculator keypads fit the window without scrolling. Memory supports multiple entries, individual recall/add/subtract/remove and clear-all; calculation history persists up to 100 entries and is separated by mode. Programmer does not record calculation history.

Core UI labels and unit names support English and Italian. Numbers use the system decimal/group separators without routing arithmetic through floating-point formatting. Copy/paste preserves normal text-field editing in the other modes.

## Keyboard

| Action | Shortcut |
| --- | --- |
| Standard / Scientific / Programmer | ⌘1 / ⌘2 / ⌘3 |
| Graphing / Date calculation | ⌘4 / ⌘5 |
| Copy / Paste | ⌘C / ⌘V |
| Toggle docked history | ⌘Y |
| Keep on Top | ⌥⌘T |
| Equals | Return or = |
| Clear / Clear entry / Backspace | Escape / Forward Delete / Delete |
| Change sign | F9 (Fn may be required on Mac keyboards) |
| Store / Recall / M+ / M− / MC | Control-M / Control-R / Control-P / Control-Q / Control-L |
| Arithmetic / scientific input | digits, + − * / % ( ) ^ and decimal separator |
| Hexadecimal digits | A–F in HEX mode |

Calculator paste accepts a single localized number, including exponent notation, up to 16 input digits in Standard or 32 in Scientific. Programmer input must fit the selected word size. Invalid grouping, out-of-range values, and oversized input are rejected before replacing the current number. Expression pasting is supported in graph fields, not calculator numeric paste.

## Validation and limits

`swift test` runs the regression suite for engine arithmetic, evaluation order, history rollover/persistence, multi-entry memory, bit editing, locale parsing, exponent input, date boundaries/DST, unit factors, graph parsing, and ECB XML/cache/failure handling. A macOS CI workflow builds the universal app and runs this suite on pushes and pull requests.

Microsoft's rational engine serves Standard/Scientific/Programmer. Unit conversions and plots use Double; currency calculations use Decimal. Graphing is an independent plotting implementation. Analysis is numerical and bounded by the visible range; it does not provide full symbolic solving or all Microsoft graph analysis tools. It does not reproduce the proprietary graphing engine omitted from the public repository. Unit lists and localized messages are not yet exhaustive Windows parity. Full upstream tests, other macOS versions, and screen-reader auditing remain follow-up work. Developer ID signing and notarization require credentials supplied to the release script.

See [porting notes](docs/PORTING.md), [release notes](docs/RELEASE.md), and [upstream provenance](vendor/UPSTREAM.md). This independent project includes Microsoft code and resource strings under the [MIT license](LICENSE).
