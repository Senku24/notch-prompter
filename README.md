# NotchPrompt

Local macOS menu-bar teleprompter (macOS 14+, Swift/SwiftUI/AppKit). Text sits directly under the camera notch (top-center on notchless displays), never takes focus, and asks macOS to exclude it from screen sharing/recording. No accounts, networking or capture permissions (App Sandbox, no entitlements).

- Build: open `NotchPrompt.xcodeproj` and run, or `xcodebuild -project NotchPrompt.xcodeproj -scheme NotchPrompt build`. Regenerate the project with `xcodegen generate` (from `project.yml`).
- Test: `xcodebuild -project NotchPrompt.xcodeproj -scheme NotchPrompt test`
- Use: menu-bar icon → Open Editor → paste script → Start (or Start/Stop from the menu without ever activating the app). On the panel: click text = pause/resume, hover = ½ speed, −/+ = ±10 wpm (60–240), ✕ hides, Replay at the end.
- Docs: [plan](docs/plan.md) · [compatibility & verification](docs/compatibility.md)
