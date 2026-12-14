<p align="center">
  <img src="Sources/NotchPrompt/Assets.xcassets/AppIcon.appiconset/icon_128x128@2x.png" width="128" height="128" alt="NotchPrompt icon">
</p>

<h1 align="center">NotchPrompt</h1>

<p align="center">
  A private teleprompter that lives in your Mac's camera notch, so you can read your script while looking into the lens.
</p>

<p align="center">
  <a href="https://github.com/Senku24/notch-prompter/releases/latest">Download the latest beta</a> ·
  <a href="docs/plan.md">Design plan</a> ·
  <a href="docs/compatibility.md">Compatibility</a>
</p>

---

## About

NotchPrompt is a local macOS menu-bar teleprompter for presenters, interviews and video calls. Your script scrolls in a small glass overlay that pops out of the camera notch (top-center on notchless displays), right where your eyes need to be for natural eye contact.

The overlay never takes focus, so your meeting app keeps the keyboard and mouse while you read. It also asks macOS to exclude itself from screen sharing and recording. Everything stays on your Mac: no accounts, no network access and no camera or screen-capture permissions.

## Features

- **Reads from the notch.** The first readable line sits directly under the camera housing, and the panel wraps around the notch and menu bar. It repositions itself when displays or resolutions change.
- **Pops in and out of the notch.** The panel animates out of the notch on Start and collapses back into it when minimized. Reduce Motion is respected.
- **Never steals focus.** A non-activating panel that stays above the menu bar on every Space, so typing still lands in your meeting window.
- **Hidden from screen sharing (requested).** The panel asks the window server to exclude it from capture. Do a test share first, because some capture paths on newer macOS versions may still show it (see [compatibility](docs/compatibility.md)).
- **Speed that follows you.** Starts at about 140 words per minute and scrolls by measured, wrapped text. Hover to slow to half speed, use −/+ to change the base speed by 10 wpm (60 to 240), and click the text to pause or resume at the same spot.
- **Calm ending.** At the end of the script a 5-second timer runs. Press pause to keep the overlay open (with Replay), or let it minimize back into the notch.
- **Simple editor.** One plain-text script with font size and base speed, a word count and reading-time estimate, and a short screen-sharing tip on first use.
- **Menu-bar controls.** Start or stop from the menu without activating the app, plus *Pop Out at Launch* (on by default; a blank script opens the editor instead), *Launch at Login* and *About*. Single instance only.
- **Private by design.** App Sandbox with no network, capture or file entitlements. The script is saved atomically in Application Support and preferences in UserDefaults.

## Screenshots

_Screenshots of the running app are coming soon._

## Install

1. Download `NotchPrompt-<version>.dmg` from the [latest release](https://github.com/Senku24/notch-prompter/releases/latest).
2. Drag NotchPrompt onto the Applications folder and launch it. It appears in the menu bar.
3. Write or paste your script in the editor, then press **Start**.

Beta builds are not notarized by Apple yet. If macOS says the app can't be opened, go to **System Settings → Privacy & Security → Open Anyway**, or run:

```sh
xattr -dr com.apple.quarantine /Applications/NotchPrompt.app
```

Verify the download with `shasum -a 256 NotchPrompt-*.dmg` and compare it with `SHA256SUMS` on the release page. More detail is in [docs/INSTALL.txt](docs/INSTALL.txt).

**Requirements:** macOS 14 (Sonoma) or later, Apple silicon or Intel.

## How to use

| Action | What it does |
|---|---|
| Menu-bar icon → **Open Editor** | Write or paste your script, set font size and base speed |
| **Start** (editor or menu bar) | The overlay pops out of the notch and starts scrolling |
| Click the text | Pause or resume |
| Hover over the overlay | Half speed, with a slight grow |
| **−** / **+** | Base speed ±10 wpm (60 to 240) |
| **✎** | Back to the editor |
| Minimize button | Collapses the overlay back into the notch |
| ⏸ during the end timer | Keeps the overlay open, with **Replay** |

## Tech stack

| Area | Choice |
|---|---|
| Language | Swift 5 |
| UI | SwiftUI (editor and overlay content) and AppKit (`NSStatusItem`, non-activating `NSPanel`, `NSScreen` notch geometry) |
| Project | Xcode project generated from `project.yml` with [XcodeGen](https://github.com/yonaskolb/XcodeGen) (the generated project is committed) |
| Storage | Atomic file write in Application Support, UserDefaults for preferences |
| Tests | XCTest for the prompter engine, notch geometry, text wrapping and storage |
| CI and releases | GitHub Actions on macOS: build and test on every push, tagged builds publish a DMG, ZIP and checksums |

## Build from source

```sh
git clone https://github.com/Senku24/notch-prompter.git
cd notch-prompter
open NotchPrompt.xcodeproj        # then Run in Xcode
```

Or from the command line:

```sh
xcodebuild -project NotchPrompt.xcodeproj -scheme NotchPrompt build   # build
xcodebuild -project NotchPrompt.xcodeproj -scheme NotchPrompt test    # unit tests
xcodegen generate                                                     # regenerate the project from project.yml
```

`scripts/verify.sh` runs the automated slice of the acceptance checks (focus kept, panel excluded from capture). It needs an unlocked desktop session.

## Release

`scripts/release.sh` runs the tests, builds a universal (arm64 + x86_64) Release app, signs it with the hardened runtime, checks the entitlements (sandbox only, with no network, capture or debug entitlements), and writes `dist/NotchPrompt-<version>.zip` / `.dmg` plus `SHA256SUMS`.

- **Local or ad-hoc (default):** runs on this Mac; other Macs show a Gatekeeper warning.
- **Public distribution:** `SIGN_IDENTITY="Developer ID Application: …" NOTARY_PROFILE=<notarytool profile> scripts/release.sh` signs, notarizes and staples the DMG. Only an *Apple Development* certificate exists on the build machine, so a signed and notarized build has not been produced yet.
- **Tagged releases:** pushing a tag like `v0.9.0-beta.1` runs `.github/workflows/release.yml`, which builds and publishes a GitHub release. CI: `.github/workflows/ci.yml`.
- **Version:** `MARKETING_VERSION` / `CURRENT_PROJECT_VERSION` in `project.yml`. **Icon:** `swift scripts/make_icon.swift`.

## Privacy

NotchPrompt collects no data. It runs in the App Sandbox with no network, camera or screen-capture entitlements, and its privacy manifest (`PrivacyInfo.xcprivacy`) declares UserDefaults only. Your script stays on your Mac at:

```
~/Library/Containers/dev.notchprompt.NotchPrompt/Data/Library/Application Support/NotchPrompt/script.txt
```

## Docs and feedback

- [Design plan](docs/plan.md): architecture and behaviour decisions
- [Compatibility and verification](docs/compatibility.md): what has been tested on which displays, and what hasn't
- Found a bug or have an idea? [Open an issue](https://github.com/Senku24/notch-prompter/issues).
