# NotchPrompt — plan

## Stack (my calls)
- Swift 5 language mode, SwiftUI (editor + panel content) + AppKit (NSStatusItem, NSPanel, screen geometry). macOS 14+.
- Xcode project generated from `project.yml` with XcodeGen; the generated `.xcodeproj` is committed so it builds without XcodeGen.
- App Sandbox on, **no** network / capture / file entitlements. `LSUIElement` (menu-bar only).
- XCTest for all pure logic.

## Architecture
| Unit | Responsibility |
|---|---|
| `PrompterEngine` | Pure state machine: base WPM (60–240, ±10), hover (×0.5), pause, progress in words, injected monotonic clock. Pause beats hover/speed. Finish at last line → Replay. |
| `TextLayout` | TextKit wrap of the script at the panel text width/font → lines with word weights. Progress is stored in words, so re-wrapping (font/size/screen change) keeps position. |
| `NotchGeometry` | Pure: screen frame + safe-area + auxiliary areas → notch size, anchored panel frame, collapsed (notch-sized) frame. Notchless → top center under the menu bar. |
| `ScriptStore` / `Preferences` | Atomic file write in Application Support; UserDefaults for font size, WPM, tip-seen. |
| `PrompterPanel` | Borderless `.nonactivatingPanel`, never key/main, `sharingType = .none`, above menu bar, all Spaces, frame-constraint disabled. Own `NSTrackingArea(.activeAlways)` for hover; first-mouse accepted. |
| `PrompterController` | Show/hide with expand-from-notch animation (instant fade under Reduce Motion), 60 Hz tick, re-anchor on `didChangeScreenParameters`. |
| `EditorView` + `AppDelegate` | Editor window (script, font size, base speed, Start, sharing tip), status-item menu. On Start the editor closes and the previously frontmost app is re-activated. |

## Behaviour decisions (gaps in spec)
- Reading line = top line (nearest lens); 3 lines visible, fading downward. Reduce Motion → line-stepped, no smooth scroll.
- Blank lines weigh 1 word (a beat). Finish when the last line has been "read" while sitting in the reading slot.
- Panel is `340pt` wide; notch screen = the one with `safeAreaInsets.top > 0`, else the primary screen.
- Debug launch args (`-autoStart YES`) exist only to make focus/geometry verification scriptable.

## Honest limits
- `sharingType = .none` is a request to the window server; newer macOS ScreenCaptureKit paths may ignore it. Measured, not assumed — see `docs/compatibility.md`.
- No notched MacBook available here → marked **untested** with the logic covered by geometry unit tests.

## Milestones (commit each)
1. Plan + scaffold (project.yml, builds empty app)
2. Core logic + unit tests
3. Panel, controller, editor UI
4. Verification run + compatibility table
