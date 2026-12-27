# Working on CueRafter

Read the [approved plan](plan.md), [original briefs](1.md) and [overlay brief](2.md), [design](design.md), [Apple guidelines](apple-guidelines.md) and [toolkit](toolkit.md). Read the nearest `CONTEXT.md` before editing. Work from plan and design approval to implementation, verification and delivery. Get approval for material scope or UI changes before implementation. Keep current decisions in the canonical docs and update affected folder maps.

## Invariants

- Keep the bundle ID `dev.notchprompt.NotchPrompt`. The sandbox container holds existing scripts. Change the display name through `APP_DISPLAY_NAME` in [project.yml](project.yml).
- Never treat a failed script read as an empty script. Keep failures visible and prevent saves over unreadable files. Preserve originals during migration and import.
- Run the microphone only while the script can move. Voice countdown may prime recognition. Stop capture on pause, minimize or finish. Ignore voice movement during manual scrubbing and reset the match context when the reader moves. Switch to timed reading only on an explicit action.
- Keep the exact app entitlement allowlist below. Verify signed output and resolve microphone permission behavior against [Apple guidelines](apple-guidelines.md) before changing the allowlist.
  - `com.apple.security.app-sandbox`
  - `com.apple.security.device.audio-input`
  - `com.apple.security.files.user-selected.read-only`
- The prompter panel must never become key or main. Keep app activation and focus handoff in `AppDelegate`. Animate the shell inside the fixed panel frame.
- Use Apple platform frameworks only. Add no third-party runtime code or app network access. macOS manages any speech model download. Keep audio and transcripts ephemeral. Never promise invisibility in screen sharing. Test a single-window share.
- Keep authored in-app strings in [Core/Strings.swift](Sources/NotchPrompt/Core/Strings.swift). Required bundle metadata, including the microphone purpose string, lives in [project.yml](project.yml). Route user-facing copy to OpenAI models. Use short, plain sentences.
- Keep tests minimal. Add coverage for a specific regression the existing suite would miss.

## Commands

From the repo root, generate the checked-in project after build settings change. Limit local tests to four jobs and disable parallel testing on the 16 GB Mac.

```sh
xcodegen generate
xcodebuild -project NotchPrompt.xcodeproj -scheme NotchPrompt -derivedDataPath build/test -jobs 4 -parallel-testing-enabled NO test
scripts/verify.sh
scripts/release.sh
TEAM_ID=YOURTEAMID scripts/appstore.sh
```

Replace `YOURTEAMID` with the authorized Apple team identifier. `scripts/verify.sh` needs an unlocked desktop and relaunches the app with temporary data. It checks shortcut registration. Test individual key presses separately. `scripts/release.sh` uses ad hoc signing by default. Set `SIGN_IDENTITY` and `NOTARY_PROFILE` for a notarized build. The App Store script exports a package by default. Pass `--upload` only for an authorized upload to an existing record.

Pass these launch arguments to a Debug app, for example with `open -g path/to/NotchPrompt.app --args -demo YES -autoStart YES`.

| Argument | Effect |
| --- | --- |
| `-demo YES` | Use a temporary library and isolated defaults. Pair it with other Debug modes. |
| `-autoStart YES` | Show the overlay at launch. |
| `-snapshots overlay\|windows\|voice\|store\|tour` | Choose one mode. Capture overlay or windows, sample voice progress, capture App Store pictures, or check tour steps and save pictures. Output goes to a temporary folder. The app quits when done. |
| `-fakeNotch YES` | Simulate notch geometry on the selected screen. |
| `-voiceFile path` | Feed a recording in place of microphone input. Use a sandbox-readable path. This bypasses live input and its permission check. |

## Repository map and delivery

- [App entry point and configuration](Sources/NotchPrompt/CONTEXT.md), [core logic and storage](Sources/NotchPrompt/Core/CONTEXT.md), [UI](Sources/NotchPrompt/UI/CONTEXT.md), [voice](Sources/NotchPrompt/Voice/CONTEXT.md) and [Debug support](Sources/NotchPrompt/Debug/CONTEXT.md).
- [XCTest](Tests/NotchPromptTests/CONTEXT.md), [local scripts](scripts/CONTEXT.md), [GitHub workflows](.github/workflows) and [project documents](docs/CONTEXT.md).
- [Website](website/CONTEXT.md) holds the static site and download redirect.

Use the existing branch and keep unrelated edits. Review the diff and verify the affected behavior before committing or pushing. Release tags match `MARKETING_VERSION`. Publishing and uploads require authorization. Keep signing assets out of the repository. Report observed results and unverified cases plainly.
