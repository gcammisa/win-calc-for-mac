# Windows Calculator macOS port

## Architecture

SwiftPM builds the vendored C++ CalcManager → CalcEngine → RatPack as `CalcEngine`. The narrow `EngineBridge` C ABI owns one calculator manager, supplies engine resource strings and exposes display/expression callbacks, radix values, engine history, and memory operations. The SwiftUI model confines engine use to the main actor because upstream rational constants and string resources are process-global.

`CalculatorView` reconstructs the Windows layouts from the upstream XAML rather than hosting Windows UI. `WorkspacePage` routes calculator, graph, date and conversion pages. The native macOS title bar, menus, text editing and clipboard remain in AppKit/SwiftUI. A three-column numeric pad is shared by the converters and currency page.

The history callback carries a revision counter so new calculations are recognized even after the engine's 20-item buffer fills. The Swift layer persists the newest 100 entries and tags them by mode. Legacy saved history migrates as Standard. Memory uses `CalculatorManager`'s multiple-entry API, with explicit refresh after mutations and radix changes.

The engine receives invariant numeric text. `NumericText` validates localized grouping and preserves exact digits while adapting UI display and paste to the system locale. English and Italian UI text are provided. The numeric engine's underlying arithmetic is unchanged.

## New modes

- Unit conversions use explicit SI scale/offset definitions, including affine temperature conversions and distinct decimal/binary data units. Values use Double and formatting switches to scientific notation for tiny nonzero values.
- Date arithmetic uses Calendar civil dates, not elapsed seconds, to handle leap years and DST. Difference is absolute and indicates reversed inputs. Addition/subtraction has bounded amounts and rejects invalid input.
- Currency fetches reference rates from Frankfurter or the public ECB daily XML, validates date/codes/rates, streams with a 1MB bound and a request timeout, and caches a validated snapshot. The reference date remains visible. Cached results survive failed refreshes. URLProtocol fixtures test the network/cache path without live dependencies.
- Graphing uses a bounded Swift expression parser and Canvas renderer for y=f(x). It supports up to fourteen equations, implicit curves and inequalities, parameters, numerical analysis, labeled adaptive axes, panning/zoom and domain breaks. No dynamic code evaluation is used. Microsoft's proprietary graph engine is not present in the upstream source; this independent implementation does not provide full symbolic solving or global proofs of graph properties.

## Validation and remaining parity

The regression suite covers engine behavior and the new model, parser, and provider paths. The macOS CI workflow builds the universal app and runs the suite on pushes and pull requests. Currency data comes from the selected live provider at runtime; automated tests use fixtures rather than requiring a live service.

This is an independent macOS implementation and does not claim full Windows Calculator parity. Remaining work includes exhaustive Windows unit/message/shortcut parity, full upstream suite migration, wider locale and accessibility coverage, advanced graph features, and verification on other macOS versions. The release workflow can create a locally signed app or use Developer ID signing and notarization when configured; see [release notes](RELEASE.md).

See [vendored provenance](../vendor/UPSTREAM.md) for the pinned upstream revision, license, exclusions and portability edits.
