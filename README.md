<p align="center">
  <img src="Sources/NotchPrompt/Assets.xcassets/AppIcon.appiconset/icon_128x128@2x.png" width="128" height="128" alt="CueRafter icon">
</p>

<h1 align="center">CueRafter</h1>

<p align="center">
  CueRafter is a native macOS teleprompter that puts your script just below the camera while your active app keeps keyboard focus.
</p>

<p align="center">
  <a href="https://cuerafter.paulnixon.in">Website</a> ·
  <a href="https://github.com/Senku24/notch-prompter/releases">Download</a> ·
  <a href="PRIVACY.md">Privacy</a> ·
  <a href="https://github.com/Senku24/notch-prompter/issues">GitHub Issues</a>
</p>

<p align="center">
  <img src="docs/images/reading.jpg" width="620" alt="A script below the MacBook notch with a progress bar and time left">
</p>

## Install

CueRafter runs on Apple silicon and Intel Macs with macOS 14 or later. Voice following requires macOS 26 or later and a supported language.

1. Download the DMG from [GitHub Releases](https://github.com/Senku24/notch-prompter/releases). Check the release notes for the build's signing status.
2. Open the DMG, drag CueRafter to Applications and open it there. For an unsigned beta, see the [first launch instructions](docs/INSTALL.txt).
3. Choose **Start Tour** to try the prompter. At the end, choose **Try the Practice Script** or **Write a Script**. Choose **Skip Tour** to open the editor right away.

To verify the download, run `shasum -a 256 CueRafter-*.dmg` in the download folder. Compare the result with the entry for your DMG in the release's `SHA256SUMS`.

## Read a script

Click **Start**. The prompter drops down from the MacBook notch, above your active app. On a display without a notch, it opens at the top center.

- **Get ready.** A light traces the edge during the 3-2-1 countdown. Click the text to skip it. In Settings, choose 3 seconds, 5 seconds or Off.
- **Read one line at a time.** Each line holds still as you read and moves up at the line break. The progress bar shows your place. Timed reading also shows the estimated time left.
- **Adjust as you go.** Move the pointer over the text to show controls and slow timed reading to half speed. Click to pause or resume. Scroll with two fingers to move back or ahead.
- **Pick up where you left off.** Minimize the prompter or quit the app. Each unfinished script keeps its place. Choose **Resume** or **Start Over** when you return.
- **Finish.** The prompter closes five seconds after the last line. Choose **Keep Open** to leave it on screen or **Replay** to read again.

## Scripts and settings

<p align="center">
  <img src="docs/images/editor.png" width="880" alt="Script library and editor with pace controls">
</p>

Write or paste a script, choose **File > Import**, or drag `.txt` or `.md` files into the editor. Imports are plain text copies. Search by title or contents, edit the title to rename a script, or right-click a script to duplicate or delete it. **Undo** is available briefly after deletion.

Choose **Speed** to set 60 to 240 words per minute (140 by default). Choose **Duration** to set a target reading time. The editor calculates a speed within that range.

Upgrading from 0.9 copies your existing script into the library and keeps the original `script.txt`.

<p align="center">
  <img src="docs/images/settings.png" width="500" alt="Prompter settings with a preview of the text and background">
</p>

Open **Settings** from the menu bar icon. In **General**, choose a display and countdown, open the app at login, or show the prompter when the app opens. In **Prompter**, preview the width, text size, background opacity and two to five lines of text.

The prompter has VoiceOver labels and respects Reduce Motion, Reduce Transparency and Increase Contrast.

## Keyboard shortcuts

These shortcuts work while another app has focus. Only **Show or hide** stays active when the prompter is off screen. Change any shortcut in **Settings > Shortcuts**. No Accessibility permission is required.

| Action | Default shortcut |
| --- | --- |
| Show or hide | Control-Command-P |
| Pause or resume | Control-Command-Return |
| Slower by 10 words per minute | Control-Command-Left Arrow |
| Faster by 10 words per minute | Control-Command-Right Arrow |
| Back one line | Control-Command-Up Arrow |
| Forward one line | Control-Command-Down Arrow |

## Voice following and privacy

On macOS 26 or later, choose **Voice** in the editor or turn on **Follow my voice** in **Settings > Voice**. The prompter advances when it recognizes words from the script. It waits when you stop or go off script. It never moves backward on its own. Scroll back to repeat a line.

Voice following is off by default. Turning it on requests microphone access. The microphone is active during the countdown and while the prompter listens, including gaps in speech. Pausing, minimizing or reaching the end turns it off.

Apple's Speech framework recognizes speech on your Mac. macOS may download a language model the first time you use a language. CueRafter saves no audio or transcripts. It collects no data, has no network entitlement and uses no accounts, analytics or third-party code.

Each script is a plain text file in the `Scripts` subfolder of this directory.

```text
~/Library/Containers/dev.notchprompt.NotchPrompt/Data/Library/Application Support/NotchPrompt
```

See the [privacy policy](PRIVACY.md) for storage and deletion details.

## Screen sharing and recording

CueRafter asks macOS to leave the prompter out of screen captures. Recent macOS versions and some sharing or recording apps can still show it. **Share a single window and test first.** Check what your audience sees before using a private script.

## Build from source

Use Xcode with the macOS 26 SDK or later and XcodeGen. The generated Xcode project is also in the repository.

```sh
git clone https://github.com/Senku24/notch-prompter.git
cd notch-prompter
xcodegen generate
xcodebuild -project NotchPrompt.xcodeproj -scheme NotchPrompt build
xcodebuild -project NotchPrompt.xcodeproj -scheme NotchPrompt test
```

The release script packages a universal build for Apple silicon and Intel.

```sh
scripts/release.sh
```

The script runs tests and writes a DMG, ZIP and `SHA256SUMS` to `dist/`. It uses ad hoc signing by default. Set `SIGN_IDENTITY` to a Developer ID Application identity and `NOTARY_PROFILE` to a stored notarytool profile to sign and notarize the DMG. [Publish CueRafter](docs/PUBLISHING.md) has the full steps.

## Project layout and tech stack

- `Sources/NotchPrompt/Core/` contains the Swift reading engine, TextKit layout, script library, voice matching and Carbon shortcuts.
- `Sources/NotchPrompt/UI/` contains the SwiftUI views and the AppKit panel. `AppDelegate.swift` manages the menu bar icon and windows.
- `Sources/NotchPrompt/Voice/` uses AVFoundation and Speech for on-device recognition.
- `Tests/NotchPromptTests/` contains the XCTest suite. `project.yml` defines the XcodeGen project and `scripts/` contains packaging tools.

For questions, bug reports or feature requests, use [GitHub Issues](https://github.com/Senku24/notch-prompter/issues).
