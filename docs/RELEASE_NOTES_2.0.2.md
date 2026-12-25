# CueRafter 2.0.2

Requires macOS 14 or later on Apple silicon or Intel.

<!-- SIGNING -->

## What's changed

### Voice following

- When the display or your Mac goes to sleep, the microphone turns off and the script holds its place.
- A script with no words to follow turns off the microphone and offers **Use Timer**. When voice following has a problem, **Use Timer** is also available in the menu bar menu.
- Voice following can now finish the script if you turn it on during the last word.

### Scripts and reading

- When you search the library, **Delete** in the sidebar only acts on visible scripts.
- If CueRafter could not copy your script from version 0.9, it tells you and tries again each time you open the app. The original file stays in place.
- CueRafter warns you when you quit if it could not save your reading place.
- Starting with the keyboard shortcut puts the editor away and returns focus to your previous app, just like **Start**.
- **Duration** steps work for very short and very long scripts.

### Display and help

- Reduce Motion turns off all line animations.
- The **Display** list in **Settings… > General** refreshes when you connect a display.
- Missing icons now appear on macOS 14 and 15.
- **Help > CueRafter Help** opens a dedicated help page.

See the [2.0.0 release notes](https://github.com/Senku24/notch-prompter/releases/tag/v2.0.0) for the feature list.

## Update from NotchPrompt

`CueRafter.app` installs alongside `NotchPrompt.app`. Both apps use the same script library. Run only one at a time.

1. Quit NotchPrompt.
2. Drag `CueRafter.app` to Applications.
3. Open CueRafter.
4. Move `NotchPrompt.app` to the Trash.

If **Open at login** was on, check it again in **Settings… > General**.

## Known limits

- **Screen sharing and recording.** CueRafter may appear in captures. Share a single window and test first.
- **Voice following.** This requires macOS 26 or later, a supported language and microphone permission. macOS may need to download a language model. Timed reading works without microphone access.

[Installation instructions](https://github.com/Senku24/notch-prompter/blob/main/docs/INSTALL.txt) · [CueRafter help](https://github.com/Senku24/notch-prompter/blob/main/docs/HELP.md) · [Report a problem](https://github.com/Senku24/notch-prompter/issues)
