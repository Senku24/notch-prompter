# NotchPrompt 2.0 plan

**Status** Approved 2026-12-23. The owner approved the plan and added voice following, two distribution paths and a minimal test suite. The features and packaging paths are implemented. Store submission and signed release verification remain open.

## Goal and scope

Give presenters a script near the camera that keeps their place and leaves keyboard focus with their active app. The [MVP brief](1.md) and [overlay brief](2.md) describe the original intent. [The 0.9 plan](docs/plan.md) is historical. [Design](design.md) describes the current interface.

- Read at a set speed, set a target duration, or opt into voice following on macOS 26 and later. Timed reading starts at 140 wpm. Countdown choices are Off, 3 and 5 seconds. Hover halves timed pace.
- Pause, step by line or scroll by hand. Minimize preserves unfinished progress. Resume and Start Over are separate actions in the editor. The last line stays visible for five seconds, with Keep Open and Replay available.
- Search, create, rename, duplicate, delete and undo in the library. Import plain text and Markdown by picker or drop. Choose the overlay display, width, line count, text size and background opacity in Settings.
- Welcome offers a practice script and explains screen sharing. The app requests capture exclusion. A share or recording can still show the overlay.
- Accounts, sync, cloud recognition, remote control, an in-app updater, and PDF or slide import are out of scope.

## Decisions and changes

| Decision | Reason and implementation |
| --- | --- |
| Voice following ships in 2.0, off by default | Use on-device SpeechAnalyzer on macOS 26 and later. Keep the timer as an explicit choice when voice is unavailable. The microphone is intended to stop on pause, minimize and finish. Manual scrolling takes priority over voice. |
| Prepare GitHub and Mac App Store distribution | Use Developer ID signing and notarization for public direct downloads, and Xcode archive/export for the store. Apple Developer Program membership and signing assets are release prerequisites. The application has no paid service dependencies or runtime service fees. |
| Keep tests minimal | Cover engine, geometry, text, matcher, storage and preferences with 14 XCTest methods. Use live checks for window, permission and capture behavior. Limit local builds to four jobs on the 16 GB Mac. |
| Change shortcut defaults to Control-Command | Control-Option is VoiceOver's modifier. Use P, Return and the four arrows. Only Show or Minimize is registered while the panel is hidden. |
| Add audio input to the release entitlement allowlist | Opt-in voice needs microphone access. The source entitlement is `com.apple.security.device.audio-input`. The macOS sandbox profile grants audio input for this key or `com.apple.security.device.microphone`, so one is enough. Confirm live input in the exported builds. |
| Default “Show the prompter when the app opens” to off | Opening the app now leads to Welcome or the editor by default. The panel opens on launch only after an explicit setting and with a readable script. |
| Keep the panel frame fixed during animation | Set the frame for the chosen display and layout, then animate the shell inside it. This keeps the reading layout steady during open, close and hover. |

The first council round reviewed the design brief. Gemini Helium scored it 7/10, Claude Opus 7/10 and GPT Astra 8/10. The council chose a new App Store name, SpeechAnalyzer only, manual control over voice, and a stable dark reading surface with system glass reserved for standard windows. Reading text stays still between line changes. Open, close and countdown provide the main motion cues. Hover moves the shell around stationary content.

Keep `dev.notchprompt.NotchPrompt`. A bundle ID change would orphan existing scripts in the sandbox container. Set the eventual display name through `APP_DISPLAY_NAME` in [project.yml](project.yml). The App Store already has “NotchPrompter” and “NotchPrompter: Teleprompter”. A free app named “NotchPrompt” also exists. No US App Store hit was found on 2026-12-23 for LensTempo, ScriptPerch, LineLilt, CueRafter, Softcue, Undercue or CueFern. Trademark checks and the final name are pending. [NotchPrompt comparison](https://www.teleprompter.com/compare/teleprompter-vs-notchprompt)

[CueNotch](https://apps.apple.com/app/cuenotch/id6760926058) and [Textream](https://github.com/f/textream) show the value of import, display choice and manual correction. [Notchie feedback](https://setapp.com/apps/notchie) raised the risk of advancing on noise. The research reflects a small set of vendor pages and reviews. Voice advances on matching script words, with more evidence required for a large jump.

## Architecture

Swift in Swift 5 language mode, SwiftUI and AppKit. The deployment target is macOS 14.0. XcodeGen owns the checked-in project. The app is sandboxed and uses Apple frameworks only.

- [Core](Sources/NotchPrompt/Core/CONTEXT.md) holds the word-based engine, TextKit wrapping, matching, Carbon shortcut registration and preferences. The library stores UTF-8 files and an atomic JSON index in Application Support. Migration copies the old `script.txt` and keeps the original. An unreadable script at load enters a protected editor state.
- [UI](Sources/NotchPrompt/UI/CONTEXT.md) holds shared state in `AppModel`. `AppDelegate` manages the native menu and standard windows. `PrompterController` drives the nonactivating panel, layout, view state, display link and voice session.
- [Voice](Sources/NotchPrompt/Voice/CONTEXT.md) feeds converted audio to SpeechAnalyzer and sends recognised words to the matcher. Manual seeking resets recognition context. The app stores no audio or transcripts and has no app network access. macOS can download speech assets.

## Milestones and acceptance

1. **Design and scope.** Plan approved. The [concept](docs/design/v2-concept.html) records the earlier layout proposal. Current tokens and interaction choices are in [design.md](design.md).
2. **Implementation.** Verify that minimizing, editing and relaunching preserve unfinished progress, and that upgrading copies the 0.9 script. Check countdown, pause, manual control, finish and replay. Confirm standard accessibility options and keyboard and VoiceOver access. The unit suite covers the core behavior. [Compatibility](docs/compatibility.md) records the single-display focus, shortcut and recorded voice results.
3. **Delivery.** Complete the physical-notch, live microphone, older macOS and capture checks. Verify the notarized GitHub artifacts on a clean Mac and compare the downloadable checksums. Finalize the store name, listing and screenshots. Export and verify the App Store build before submission. For rollback, keep the last known-good direct artifact available and ship fixes with a higher store build number. Preserve the script container and validate library compatibility before any downgrade.

See [AGENTS.md](AGENTS.md), [toolkit.md](toolkit.md) and [apple-guidelines.md](apple-guidelines.md) for operating, verification and submission details.
