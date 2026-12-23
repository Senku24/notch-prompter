# NotchPrompt 2.0: plan

**Status:** awaiting approval (plan and design). No V2 code has been written.
**Briefs:** [1.md](1.md) (MVP), [2.md](2.md) (overlay redesign). **V1 decisions:** [docs/plan.md](docs/plan.md).
**Concept mockup:** [docs/design/v2-concept.html](docs/design/v2-concept.html)

## Goal
Make the V1 prompter something you can trust in a live call: you never lose your place, never reach for the mouse, and always know what state it is in. Then publish it for macOS.

## Where V1 stands (checked 2026-12-23)
- 26/26 unit tests pass. V0.9.0-beta.1 is published on GitHub as an ad-hoc signed DMG.
- Live on macOS 27.2 with the external Dell display: the panel is flush with the top (480×168), above the menu bar, and the frontmost app keeps focus.
- **Not verified:** capture exclusion (the test screenshot failed, so it proves nothing) and a real notch (the built-in display was not active).

### Usability problems found in the code
| # | Problem | Where |
|---|---|---|
| 1 | Minimize or Edit throws away your reading position; reopening restarts the script | `PrompterController.hide()` → `engine.stop()` sets `progress = 0` |
| 2 | No way to go back or skip ahead | `PrompterEngine` has no seek |
| 3 | No keyboard control during a call; everything needs the mouse | no hotkeys |
| 4 | Scrolling starts as soon as the panel opens | `finishShowing()` → `engine.start()` |
| 5 | One script only, no import | `ScriptStore` |
| 6 | Width, line count, glass opacity and display are fixed | `PrompterMetrics`, `Theme`, `targetScreen()` |
| 7 | Settings are split between the editor and the menu; there is no Settings window | `AppDelegate`, `EditorView` |
| 8 | The same action is called "Stop" in the editor and "Minimize" in the menu | same |
| 9 | Overlay icon buttons have tooltips but no explicit VoiceOver labels | `PrompterView.glassButton` |
| 10 | The 60 Hz timer keeps running while paused | `PrompterController.tick()` |

## Scope
**Reading**
1. Minimize keeps your place. Reopening offers Resume; Start Over is a separate action.
2. 3-2-1 countdown before scrolling (off / 3 / 5 s). Click to skip.
3. Two-finger scroll over the text moves through the script. Reading continues from there.
4. Global shortcuts, rebindable: show/hide `⌃⌥P`, pause `⌃⌥Space`, slower/faster `⌃⌥←/→`, back/forward a line `⌃⌥↑/↓`.
5. Time remaining next to the progress bar.

**Writing**
6. Script library: sidebar with create, rename, duplicate, delete (with undo) and search. The V1 script is migrated and its file is kept.
7. Import `.txt` and `.md` by file picker or drag and drop.
8. Pace by words per minute or by target length ("finish in 3:00").

**Setup**
9. Settings window (`⌘,`): General, Prompter, Shortcuts.
10. Prompter width (S/M/L), 2 to 5 lines, text size, glass opacity, display choice, live preview.
11. A short welcome on first run with a practice script and an honest sharing check.

**Quality**
12. VoiceOver labels, Reduce Motion, Reduce Transparency and Increase Contrast support, consistent naming, timer idle while paused.

**Kept from V1:** the notch pop-out, the glass look, 50% speed on hover, click to pause, the 5 s end timer.

**Non-goals for 2.0:** accounts, sync, cloud AI, iPhone remote, in-app updater, PowerPoint/PDF import.

## Research
| App | Does well | Reported problems |
|---|---|---|
| [CueNotch](https://apps.apple.com/app/cuenotch/id6760926058) (free tier, $29.99 lifetime) | Voice following, global shortcut, folders, import, external displays | A reviewer hit licence and voice-tracking faults after an update |
| [Notchie](https://www.producthunt.com/products/notchie) (paid) | Simple, voice-paced, phone remote | [Setapp](https://setapp.com/apps/notchie) and Product Hunt users say noise makes it scroll away |
| [Textream](https://github.com/f/textream) (free, MIT) | Word tracking, scroll to catch up, display choice, sizes | Needs macOS 15; its default mode needs the microphone |

These are small samples and mostly vendor pages. What they suggest: shortcuts, scroll to catch up, a library and display choice are expected basics. Voice following is the headline feature, and also the one users complain about.

## Decisions for you
1. **Voice following.** Recommended: leave it for 2.1 as opt-in, on-device only. It needs microphone access, which 1.md rules out ("without … capture permissions").
2. **Distribution.** Recommended: Developer ID signed and notarized DMG on GitHub. This needs a paid Apple Developer Program membership; this Mac has no Developer ID certificate. Without it, V2 ships like V1, with the "Open Anyway" step. The Mac App Store is possible later.
3. **Name.** Another teleprompter is already called NotchPrompt ([comparison page](https://www.teleprompter.com/compare/teleprompter-vs-notchprompt)). Recommended: keep the name on GitHub for 2.0 and settle it before any App Store release.

## Architecture
Swift, SwiftUI and AppKit, macOS 14+, no third-party dependencies, no running costs.

| Unit | Change |
|---|---|
| `PrompterEngine` | Add `ready` and `countdown` phases, `seek(toWord:)`, `step(lines:)`, `suspend()`/`resume()`, `timeRemaining` |
| `ScriptLibrary` (new) | One UTF-8 file per script plus a JSON index, atomic writes, V1 migration. Replaces `ScriptStore` |
| `HotKeyCenter` (new) | Carbon `RegisterEventHotKey`; needs no Accessibility permission. Reports conflicts |
| `Preferences` | Width, lines, opacity, display, countdown, shortcuts |
| `PrompterController` | Session outlives the panel; timer stops while idle |
| `SettingsView`, `WelcomeView`, `LibraryView` (new) | New surfaces |

Shortcuts always include Control, because Option-only and Option+Shift combinations [were reported broken on macOS Sequoia](https://developer.apple.com/forums/thread/763878).

## Privacy and security
- Sandbox stays on; no network, camera, microphone or screen-recording access.
- One new entitlement: `files.user-selected.read-only`, for import. The release policy check is updated to allow exactly that.
- **Capture exclusion cannot be promised.** The app sets `sharingType = .none`, but developers [report](https://developer.apple.com/forums/thread/859592) that ScreenCaptureKit ignores it on macOS 15 and later. The app will say so and recommend sharing a single window.

## Phases
1. **Design:** approve this plan and the mockup → `design.md`, `apple-guidelines.md`, `AGENTS.md`, `toolkit.md`, folder `CONTEXT.md` files.
2. **Build:** engine and library with tests first, then overlay, editor, Settings and welcome. A commit per milestone.
3. **Verify and publish:** checks below → PR → merge → `v2.0.0` tag → GitHub release.

## Acceptance
- Minimize, edit and reopen returns to the same word. Quitting keeps every script.
- Every reading action works by shortcut while another app stays frontmost.
- A V1 script appears in the library after upgrading, unchanged.
- All unit tests pass, including new ones for seek, countdown, resume, migration and shortcuts.
- VoiceOver can operate every control. Reduce Motion has no scrolling or bouncing.
- Tested on this Mac's notch and on the Dell. Capture results are recorded per app, including failures.
- The published DMG is downloaded again, its checksum matches, and it launches.

## Risks
| Risk | Response |
|---|---|
| Capture exclusion fails on current macOS | Measure it, state it in the app and README |
| Shortcut already used by another app | Detect the failed registration, show it in Settings |
| Migration loses a script | Copy, never move; tested against a V1 container layout |
| Work continues on a Linux cloud machine | Code can be edited there and built on GitHub's macOS runners; notch, focus and capture checks still need this Mac |
