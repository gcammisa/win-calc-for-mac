# Vendored Windows Calculator engine

## Provenance

- Upstream: [microsoft/calculator](https://github.com/microsoft/calculator), origin `https://github.com/microsoft/calculator.git`
- Pinned revision: `79e1ac53bba690cdf930e5dcd6ed9dbc4cbfb128` (2026-10-20, “Harden snapshot replay and integer powers (#2511)”).
- `vendor/CalcManager/` is copied from `upstream/src/CalcManager/` at that revision.

The copy retains CalcManager's C++ engine, Ratpack, CalculatorManager interfaces, support headers, and compatibility headers. The Windows project metadata (`CalcManager.vcxproj` and `.filters`), `pch.cpp`, and `UnitConverter.cpp` were excluded. `UnitConverter.h` remains in the copy but is not part of the current target's public API; it depends on Windows concurrency (`ppltasks.h`). `ratpak.natvis` is retained as reference data and excluded from the SwiftPM target. `include/placeholder.h` exists to satisfy SwiftPM's public-header directory requirement.

## Local changes and license

The initial portability edit is in `NumberFormattingUtils.cpp`: removed the `pch.h` include and added explicit `<algorithm>`, `<cmath>`, and `<sstream>` includes. On macOS the PCH fails because it imports Windows SDK headers (`intsafe.h`, `ppltasks.h`, and `winerror.h`). CalcManager's `sal_cross_platform.h` and `winerror_cross_platform.h` provide compatibility definitions used by the selected engine sources.

The engine string table in `Header Files/CalcEngine.h` and `CEngine/calc.cpp` now owns its keys as `std::wstring`, rather than borrowing views of potentially temporary strings. This removes the dangling-key warning and prevents a missing numeric resource lookup from retaining a destroyed temporary.

CalculatorManager.h and CalculatorManager.cpp expose exact rational memory values for native session restoration.

The upstream MIT license is copied to `vendor/CalcManager/LICENSE`. Preserve its copyright and permission notice in redistributed copies or substantial portions. The pinned upstream third-party notices are included in [NOTICE.txt](NOTICE.txt). Both notices are bundled with the macOS app. See [upstream LICENSE](https://github.com/microsoft/calculator/blob/main/LICENSE) and [upstream NOTICE.txt](https://github.com/microsoft/calculator/blob/main/NOTICE.txt).

## Build status

`swift build --target CalcEngine` succeeds on macOS with C++20. The build emits existing warnings, including an unhandled `Radians` enum case in Ratpack/trans.cpp, string-literal-to-`char *` warnings in Ratpack/conv.cpp, and several conversion warnings. The remaining warnings are unchanged; the string-table lifetime issue has been corrected as described above.
