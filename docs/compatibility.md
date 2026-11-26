# Compatibility & verification

Build host: Apple M4, macOS 27.0.1 (26A434), Xcode 27.2. Deployment target macOS 14.0.

## Automated (observed)
| Check | Result |
|---|---|
| Unit tests (engine, geometry, wrapping, storage, prefs) | **20/20 pass** |
| Hover = 50% of base; leaving restores latest base | pass (unit) |
| Speed change while hovered applies ½ of the *new* base | pass (unit) |
| Pause beats hover and speed changes; resume at same position | pass (unit) |
| Leaving while paused stays paused | pass (unit) |
| Stops at final line, Replay restarts | pass (unit) |
| Script atomic write + reload (store round-trip) | pass (unit; real relaunch **untested**, see below) |
| Notch geometry from `safeAreaInsets` + auxiliary areas (14" MBP-like numbers) | pass (unit, synthetic values — not a real notch) |

## Live display observations
Only one display was available: **Dell S2725QC 3840×2160 (looks like 1920×1080), external, notchless**.

| Config | Placement | Panel window state | Focus stays in meeting | Hidden from capture | Click-to-pause / ± / hover (real input) | Relaunch keeps script |
|---|---|---|---|---|---|---|
| External notchless (Dell, macOS 27.0.1) | **Observed**: 340×130 pt, x=790 (= 960−170, centered), 30 pt below top (= menu bar height) | **Observed**: layer 25 (above menu bar), `sharingState = 0` (none) | **Untested** — desktop session was locked (`CGSSessionScreenIsLocked=1`), frontmost app read `loginwindow` | **Untested** — needs unlocked session + a real capture/meeting app | **Untested** | **Untested** (covered by unit round-trip only) |
| Built-in notched MacBook (14"/16") | **Untested** (no notched Mac available) | Untested | Untested | Untested | Untested | Untested |
| Notchless built-in / mirrored / mixed-DPI | Untested | Untested | Untested | Untested | Untested | Untested |

`sharingState = 0` shows the app *requested* exclusion; it does **not** prove every capture path honours it. Apple's ScreenCaptureKit has been reported to ignore `NSWindow.sharingType = .none` on recent macOS releases, so "undetectable" must be confirmed per meeting app (Zoom, Meet, Teams, QuickTime).

## To finish the acceptance run (≈5 min, unlocked desktop)
1. `scripts/verify.sh` → expect `focus kept` and `sharing 0`.
2. With a meeting app frontmost, start from the menu-bar item; type into the meeting window — keystrokes must still land there. Click the panel text (pause), `+`/`−`, hover/leave; the meeting window must stay key.
3. Hover, press `+`/`−` → rate follows ½ of new base. Pause, leave → stays paused.
4. Quit and relaunch → script and speed/font restored.
5. Start a screen share / recording of the display and confirm the panel is absent. Repeat on a notched MacBook and record the results here.
