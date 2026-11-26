# NotchPrompt

Local macOS menu-bar teleprompter (macOS 14+, Swift/SwiftUI/AppKit). Text sits directly under the camera notch (top-center on notchless displays), never takes focus, and asks macOS to exclude it from screen sharing/recording. No accounts, networking or capture permissions (App Sandbox, no entitlements).

- Build: open `NotchPrompt.xcodeproj` and run, or `xcodebuild -project NotchPrompt.xcodeproj -scheme NotchPrompt build`. Regenerate the project with `xcodegen generate` (from `project.yml`).
- Test: `xcodebuild -project NotchPrompt.xcodeproj -scheme NotchPrompt test`
- Use: menu-bar icon → Open Editor → paste script → Start (or Start/Stop from the menu without ever activating the app). On the overlay: click text = pause/resume, hover = ½ speed and a slight grow, −/+ = ±10 wpm (60–240), ✎ back to the editor, − minimizes into the notch. At the end a 5 s timer runs; press ⏸ to keep it open, otherwise it minimizes (Replay available when kept).
- Docs: [plan](docs/plan.md) · [compatibility & verification](docs/compatibility.md)
