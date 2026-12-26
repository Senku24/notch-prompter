# CueRafter 2.0.3

Requires macOS 14 or later on Apple silicon or Intel.

<!-- SIGNING -->

## What's changed

- The highlight follows your voice more closely.
- Fixed a crash that could occur when changing audio input during voice following.
- Words recognized late no longer move the script ahead.
- The first time you use voice following after updating, macOS may download another Apple language model for your chosen language. If your Mac is offline, voice following can use a model already installed for that language.

See the [2.0.2 release notes](https://github.com/Senku24/notch-prompter/releases/tag/v2.0.2) for earlier changes.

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
