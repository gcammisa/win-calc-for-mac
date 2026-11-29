# Preparing a macOS release

Run `swift test` with Xcode selected. Set the marketing version and build number in `Resources/Info.plist` before tagging a new version. A clean checkout contains the calculator engine and resource strings and builds without downloading Microsoft sources.

## Build for both Mac architectures

Run `./scripts/build-app.sh release --universal`. This produces an ad-hoc signed app for local testing, a ZIP, and a SHA-256 checksum in `build/`. GitHub Actions performs this build and verifies the extracted app on pushes and pull requests. Its artifacts are local test builds.

## Sign a public download

Install your **Developer ID Application** certificate and private key in the build Mac's keychain. Store Apple notarization credentials using `xcrun notarytool store-credentials`. Supply the exact certificate name and the saved keychain profile name when packaging.

```sh
SIGN_IDENTITY='Developer ID Application: Your Name (TEAMID)' \
NOTARY_PROFILE='calculator-notary' \
./scripts/build-app.sh release --universal
```

This path signs with the hardened runtime and a secure timestamp, submits the app to Apple, staples and validates the ticket, and checks Gatekeeper before packaging. Credentials stay in the keychain. For a public GitHub Release, attach the resulting `Calculator-macOS.zip` and `Calculator-macOS.zip.sha256` from the signed run. Recipients can verify the download with `shasum -a 256 -c Calculator-macOS.zip.sha256` in the download directory.

Before publishing, download the candidate on a clean Mac, extract it with Archive Utility and open it from Finder. Check first launch, keyboard entry, history opening at both normal and constrained widths, graph editing, and currency refresh and offline reuse. Exercise both Apple silicon and Intel on the supported macOS versions. Retain the bundled notices in distributed copies.
