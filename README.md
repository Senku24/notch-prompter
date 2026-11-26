# NotchPrompt

Local macOS menu-bar teleprompter (macOS 14+, Swift/SwiftUI/AppKit). Text sits directly under the camera notch (top-center on notchless displays), never takes focus, and asks macOS to exclude it from screen sharing/recording. No accounts, networking or capture permissions (App Sandbox, no entitlements).

- Build: open `NotchPrompt.xcodeproj` and run, or `xcodebuild -project NotchPrompt.xcodeproj -scheme NotchPrompt build`. Regenerate the project with `xcodegen generate` (from `project.yml`).
- Test: `xcodebuild -project NotchPrompt.xcodeproj -scheme NotchPrompt test`
- Use: menu-bar icon → Open Editor → paste script → Start (or Start/Stop from the menu without ever activating the app). On the overlay: click text = pause/resume, hover = ½ speed and a slight grow, −/+ = ±10 wpm (60–240), ✎ back to the editor, − minimizes into the notch. At the end a 5 s timer runs; press ⏸ to keep it open, otherwise it minimizes (Replay available when kept).
- Docs: [plan](docs/plan.md) · [compatibility & verification](docs/compatibility.md)

## Release
`scripts/release.sh` runs the tests, builds a universal (arm64 + x86_64) Release app, signs with the hardened runtime, checks the entitlements (sandbox only — no network, capture or debug), and writes `dist/NotchPrompt-<version>.zip` / `.dmg` plus `SHA256SUMS`.

- Local/ad-hoc (default): runs on this Mac; other Macs show a Gatekeeper warning.
- Public distribution: `SIGN_IDENTITY="Developer ID Application: …" NOTARY_PROFILE=<notarytool profile> scripts/release.sh` signs, notarizes and staples the DMG. (Only an *Apple Development* certificate exists on the build machine, so a signed/notarized build has **not** been produced yet.)
- Version: `MARKETING_VERSION` / `CURRENT_PROJECT_VERSION` in `project.yml`. Icon: `swift scripts/make_icon.swift`. CI: `.github/workflows/ci.yml`.
- Privacy: App Sandbox, no network/capture entitlements, `PrivacyInfo.xcprivacy` (UserDefaults only), no data collected.
- Menu bar extras: *Pop Out at Launch* (on by default; blank script opens the editor instead), *Launch at Login*, *About*. Single instance only.
