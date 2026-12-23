# Compatibility and verification

## NotchPrompt 2.0, observed 2026-12-23

The session used macOS 27.2 with one notchless external display. The deployment target is macOS 14.0. Voice following requires macOS 26 or later.

| Check | Evidence |
| --- | --- |
| Placement | The overlay opened flush with the top edge, centered above the menu bar. |
| Focus | The frontmost app kept keyboard focus. |
| Shortcut registration | All six default shortcuts registered. The probe checked registration. |
| Recorded voice | The sandboxed Debug app followed a recorded 60-word script to the end and waited through an off-script remark. The engine reached 62 of 62 reading beats, including two blank lines. |
| Reading performance | About 4 to 8% CPU and 21 MB while reading in an optimised build. |
| Unit tests | 14 passed. The suite covers the engine, geometry, matcher, text layout, library and preferences. |

### Open checks

| Check | Status |
| --- | --- |
| Physical notch | Only synthetic geometry and Debug simulation have been checked. |
| Capture exclusion in Zoom, Meet, Teams and QuickTime | Unverified. A sharing state of 0 records the app's request. The panel can still appear in a capture. Share one window and test the audience view. |
| Live microphone | Unverified. The recorded input bypasses the microphone and its permission prompt. Test permission, first-use model download, live input and release on pause, minimize and finish in signed packages. |
| macOS 14 and 15 | Unverified on hardware. Timed reading is targeted at both versions. |
| Languages written without spaces | Voice following leaves out Chinese, Cantonese, Japanese, Thai, Lao, Khmer and Burmese, because pacing and matching work word by word. Timed reading counts such a line as one word, so its pace is off. |
| Other live checks | Built-in notchless, mirrored and mixed-DPI displays, real click, speed and hover input, script persistence across an actual relaunch and full VoiceOver navigation remain unverified here. |

Use [verify.sh](../scripts/verify.sh) with an unlocked desktop for the focus, placement, registration and recorded-audio checks. Use the [test command](../AGENTS.md) for the unit suite.

## NotchPrompt 0.9, historical observations

These results describe 0.9 builds on an Apple M4. The external Dell S2725QC was 3840 × 2160 with a 1920 × 1080 logical desktop. The earlier session used macOS 27.0.1 and Xcode 27.2.

| Check | 0.9 result |
| --- | --- |
| Unit suite | 20 of 20 passed in the recorded 0.9 run. |
| Hover and pace | Unit checks covered half speed on hover, changes to base speed during hover and restoring the latest speed afterward. |
| Pause and replay | Unit checks covered pause overriding hover or speed, resuming at the same position, finishing at the last line and restarting on replay. |
| Storage | Atomic write and reload passed a unit round trip. Relaunch was unverified. |
| Notch geometry | Passed with synthetic 14-inch MacBook values. |
| External display | An earlier panel was 480 × 153 pt, centered at the screen top, at layer 25 with sharing state 0. The session was locked and focus and capture were unverified in this run. |
| Later 0.9 overlay | The old 480 pt shell grew 48 × 10 pt on hover. Layout was checked in an offscreen render. Live pointer interaction and translucency were unverified. |
| Later 0.9 launch and close | Release window sampling showed a top-anchored frame expanding to 480 × 168 pt, then collapsing to a 120 × 30 pt pill after the last line and the five-second timer. This measured window geometry. |
