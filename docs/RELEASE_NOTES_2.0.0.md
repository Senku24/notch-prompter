# NotchPrompt 2.0.0

NotchPrompt now remembers your place in each script, even after you quit. Choose **Resume** to pick up where you stopped or **Start Over** for a new take.

Requires macOS 14 or later on Apple silicon or Intel.

<!-- SIGNING -->

## What's new

- **Script library.** Search titles and text, rename or duplicate a script, and undo a deletion. Choose **File > Import** or drag `.txt` and `.md` files into the editor.
- **Countdown and reading.** A light traces the edge during the countdown. Choose 3 seconds, 5 seconds or Off. Click the text to skip the countdown. Each line holds still while you read and moves up at the break.
- **Pace and progress.** Set a target length or choose 60 to 240 words per minute. A progress bar tracks your place. Timed reading also shows the estimated time left. Scroll with two fingers to go back or skip ahead.
- **Voice following.** Choose **Voice** to advance as you read. The prompter waits when your words stop matching the script. Speech recognition runs on your Mac. Voice following is off by default.
- **Settings.** Choose a display, preview the width and text size, show two to five lines and adjust background opacity. The prompter includes VoiceOver labels and responds to Reduce Motion, Reduce Transparency and Increase Contrast.

## Coming from 0.9

Your existing script is copied into the library. The original `script.txt` stays in place.

The prompter now stays closed at launch by default. To bring that behavior back, turn on **Settings > General > Show the prompter when the app opens**. **Open at login** is a separate setting.

Global shortcuts are new. Hold **Control-Command** and press **P** to show or hide the prompter. While it's on screen, use the same modifiers with **Return** to pause or resume, **Left/Right Arrow** to slow down or speed up, and **Up/Down Arrow** to step back or forward a line. Change any of these in **Settings > Shortcuts**. No Accessibility permission is needed.

## Known limits

- **Screen sharing and recording.** NotchPrompt asks macOS to leave the prompter out of captures. Recent versions of macOS and some apps may still show it. Share a single window and test first.
- **Voice following.** This requires macOS 26 or later, a supported language and microphone permission. macOS may need to download a language model from Apple. Timed reading works without microphone access.

[Installation instructions](https://github.com/Senku24/notch-prompter/blob/main/docs/INSTALL.txt) · [Report a problem](https://github.com/Senku24/notch-prompter/issues)
