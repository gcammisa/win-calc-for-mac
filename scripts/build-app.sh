#!/bin/zsh
set -euo pipefail
cd "${0:A:h:h}"

configuration="${1:-release}"
[[ "$configuration" == release || "$configuration" == debug ]] || { print -u2 "Use release or debug."; exit 2; }
architectures=()
if [[ "$#" -gt 2 || ( "$#" -eq 2 && "$2" != --universal ) ]]; then
    print -u2 "Usage: $0 [release|debug] [--universal]"
    exit 2
fi
if [[ "${2:-}" == --universal ]]; then
    architectures=(--arch arm64 --arch x86_64)
fi
if [[ -n "${SIGN_IDENTITY:-}" || -n "${NOTARY_PROFILE:-}" ]]; then
    [[ -n "${SIGN_IDENTITY:-}" && -n "${NOTARY_PROFILE:-}" ]] || { print -u2 "Provide both SIGN_IDENTITY and NOTARY_PROFILE for distribution."; exit 2; }
    [[ "$SIGN_IDENTITY" == "Developer ID Application: "* ]] || { print -u2 "Expected a Developer ID Application signing identity."; exit 2; }
fi

swift build -c "$configuration" "${architectures[@]}"
bin_path="$(swift build -c "$configuration" "${architectures[@]}" --show-bin-path)"
mkdir -p build
stage="$(mktemp -d "$PWD/build/package.XXXXXX")"
trap 'rm -rf "$stage"' EXIT
app="$stage/Calculator.app"
resources="$app/Contents/Resources"
archive="Calculator-macOS.zip"
mkdir -p "$app/Contents/MacOS" "$resources"
cp "$bin_path/MacCalculator" "$app/Contents/MacOS/"
if [[ "${2:-}" == --universal ]]; then
    slices="$(lipo -archs "$app/Contents/MacOS/MacCalculator")"
    [[ " $slices " == *" arm64 "* && " $slices " == *" x86_64 "* ]] || { echo "Missing architecture in $slices"; exit 1; }
fi
cp Resources/Info.plist "$app/Contents/"
plutil -lint "$app/Contents/Info.plist"
cp -R Resources/en.lproj Resources/it.lproj "$resources/"
cp vendor/CalcManager/LICENSE "$resources/Microsoft-LICENSE.txt"
cp vendor/NOTICE.txt "$resources/Microsoft-NOTICE.txt"
cp LICENSE "$resources/LICENSE.txt"
swift scripts/make-icon.swift "$stage/Calculator.iconset"
iconutil -c icns "$stage/Calculator.iconset" -o "$resources/Calculator.icns"
if [[ -n "${SIGN_IDENTITY:-}" ]]; then
    codesign --force --options runtime --timestamp --sign "$SIGN_IDENTITY" "$app"
    ditto -c -k --keepParent "$app" "$stage/submission.zip"
    xcrun notarytool submit "$stage/submission.zip" --keychain-profile "$NOTARY_PROFILE" --wait
    xcrun stapler staple "$app"
    xcrun stapler validate "$app"
    spctl --assess --type execute "$app"
else
    codesign --force --sign - "$app"
fi
codesign --verify --strict --verbose=2 "$app"
ditto -c -k --keepParent "$app" "$stage/$archive"
(cd "$stage" && shasum -a 256 "$archive" > "$archive.sha256")
# All validation finishes before replacing the previous build products.
if [[ -e build/Calculator.app ]]; then
    mv build/Calculator.app "$stage/previous.app"
fi
mv "$app" build/Calculator.app
mv "$stage/$archive" "$stage/$archive.sha256" build/
print "Built $PWD/build/Calculator.app and $archive"
