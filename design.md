# CueRafter 2.0 design

**Status** Design as built for the plan approved on 2026-12-23. The [concept mockup](docs/design/v2-concept.html) records the earlier layout. The app was renamed from NotchPrompt to CueRafter in 2.0.1.

## Principles

Keep the active line near the camera. Let reading rest on a stationary line until the changeover. Preserve the active app's focus and the reader's place. Use the edge light to show time. Keep the reading surface dark in every appearance. The editor and Settings use native macOS controls and inherit system materials.

## Overlay

- The panel hangs from the screen top over the notch and menu bar row. It uses the selected display, then the first notched display, then the first screen. A notchless display uses the top center with a header at least 24 pt high. The header holds Edit Script and Minimize, with a centered script title on notchless displays.
- Below the header, the first line is the reading slot. Later lines fade by distance. The footer shows progress and estimated time left in timed mode. In voice mode it shows recognition status and progress. The upcoming words stay white and spoken words on the current line dim to 45%.
- Countdown shows the current line and a numeral. The edge fills as time passes. Click the text to start early. Hover exposes pace and transport controls. It halves timed pace. Scroll to scrub, with a line counter and progress. Tap while reading to pause or resume. Paused offers Start Over and Resume.
- Voice setup shows preparation or download status. Listening advances on script matches. A failure shows a microphone status and Use Timer for the current session. Manual movement takes priority. Finish holds the last line while the edge drains for five seconds. Keep Open holds the panel. Replay restarts and Minimize tucks the shell away.

## Metrics, colour and type

| Token | Value |
| --- | --- |
| Shell | Width 400, 480 or 620 pt. Default 480. Open corner radius 28 pt and flare 10 pt. Tucked radius 9 pt and flare 4 pt. |
| Panel | Fixed for the current layout and display. Shell width plus 36 pt each side. Height is header plus body plus 34 pt. A tucked notchless shell is 120 × 0 pt. |
| Reading body | 56 pt side insets. Top pad 8 pt, footer gap 8 pt, footer height 26 pt, bottom pad 12 pt. Two to five lines, default three. |
| Reading surface | Black through the header, fading into the selected black opacity over a dark AppKit HUD blur. Range 25% to 100%, default 55%. The window is clear outside the shell. |
| Accent | `Theme.glow` RGB (0.35, 0.85, 1.00). The leading-to-trailing gradient adds violet (0.65, 0.55, 1.00) and pink (1.00, 0.45, 0.75) for progress and timed edge strokes. |
| Outline and progress | White outline at 10%, 0.5 pt. Timed edge 2 pt with round caps. Progress capsule 3 pt over a white 16% track. |
| Script type | System semibold, 14 to 40 pt, default 22 pt. Use the same font for TextKit wrapping and SwiftUI drawing. Round line height up and allow scaling to 85%. Line opacities are 100%, 55%, 34%, 22% and 15%. |
| Controls and status | 24 pt SF Symbol circles and text pills. Header title and footer are 11 pt medium. Footer digits are monospaced. Button labels are 10 pt bold for icons and 11 pt bold for pills. Countdown uses rounded semibold monospaced digits up to 44 pt. |

## Motion

- Open uses a spring with 0.42 s response and 0.84 damping. Content fades in over 0.22 s after 0.12 s. With countdown Off, pacing starts as the shell opens.
- Close fades content and the edge over 0.12 s. The shell tucks in with a 0.3 s smooth animation. The controller then orders the panel out.
- Hover adds 24 × 6 pt to the shell using a 0.3 s response and 0.9 damping spring. Text stays in place. Header and footer changes use 0.15 s fades. Countdown digits and the edge exit use 0.2 s fades. A shortcut speed confirmation lasts 1.2 s.
- Timed reading holds between line changes. The engine eases between slots within 0.14 of a line on either side of the break. The display follows with a 0.06 s time constant. Timed pace itself eases with a 0.12 s time constant.
- Welcome uses a spring with 0.45 s response and 0.82 damping for page changes. Pages enter 26 pt from below and exit 18 pt upward, with fades. A completed step advances after 1.4 s. An unfinished step restarts its script 0.6 s after reading finishes, unless the reader chose Keep Open.
- Voice changes slots when the current line is consumed, within half a word of its end. Matched progress uses a critically damped approach with an angular frequency of 16 per second. The display follows with a 0.09 s time constant. Scrubbing moves directly and hands control back 0.6 s after the last scroll event.

## Accessibility

Reduce Motion uses a 0.15 s shell fade and whole-line steps with 0.15 s easing of visual properties. Hover growth is disabled. Reduce Transparency and Increase Contrast remove the blur and use an opaque black surface. Increase Contrast uses a white timed edge, a 1.5 pt outline at 70%, brighter upcoming lines and no text glow. Icon controls have labels. The reading element reports the current line and a pause hint. The progress bar provides a percentage. In Welcome, Reduce Motion uses 0.15 s fades, holds the illustrations still and hides the falling cards. Welcome announces each step, its completion and the final page to VoiceOver. Verify live VoiceOver navigation and activation.

## Standard windows and assets

- **Editor.** The native split view opens at 900 × 580 pt and has a 680 × 440 pt minimum. Search the library sidebar by title or contents. Edit the title and script in the detail view. The text is 15 pt with 5 pt line spacing. The footer offers Speed, Duration or Voice and the next reading action. Empty, unreadable and failed-import states have distinct messages. Delete offers Undo for eight seconds.
- **Settings.** A standard toolbar selects General, Prompter, Voice or Shortcuts in a 500 pt grouped form. General handles display and startup. Prompter previews width, lines, size and background. Voice explains availability, permission and language setup. Shortcuts records replacements and reports conflicts.
- **Welcome.** The dark, closable window is 560 × 430 pt. It opens centered on the prompter display, with its top 230 pt below the visible screen top when space allows. The opening uses an 84 pt condensed title. The three step titles are 40 pt. The final title is 44 pt. The background adds cyan and pink light over an indigo gradient. Start Tour or the visibility shortcut opens the real prompter. The steps teach click to pause, two-finger scroll, and hide and show with the shortcut. Next skips one step. Skip Tour opens the editor. The final page has Write a Script, Try the Practice Script, the sharing warning and an optional Follow my voice switch on macOS 26 or later. Help > Show Welcome replays the tour.
- The original app icon is generated by [make_icon.swift](scripts/make_icon.swift). The [asset catalog](Sources/NotchPrompt/Assets.xcassets/AppIcon.appiconset/Contents.json) contains square PNGs at 16 to 512 pt in 1× and 2× variants. Controls use system symbols.

## Wording

Keep authored in-app strings in [Strings.swift](Sources/NotchPrompt/Core/Strings.swift). Bundle display name and the required microphone purpose string are build metadata in [project.yml](project.yml). Use short action labels and consistent verbs, such as Minimize, Resume, Start Over and Use Timer. Explain what the app is doing and give a recovery action when possible. Say that the prompter can appear in screen sharing and recommend testing a single-window share.
