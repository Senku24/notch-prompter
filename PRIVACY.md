# CueRafter privacy policy

Effective December 26, 2026

CueRafter collects no data. It has no accounts, analytics, tracking or advertising. The app runs in the macOS App Sandbox without network access.

## Scripts and settings

CueRafter saves your settings on your Mac. It stores your library in its app container at the following location.

```text
~/Library/Containers/dev.notchprompt.NotchPrompt/Data/Library/Application Support/NotchPrompt
```

The `Scripts` folder holds one plain text file per script. The `library.json` index stores titles, first lines, word counts, timing information, modification dates, reading positions and the selected script.

To remove a script, right-click it in the editor sidebar and choose **Delete**. The app keeps a copy in memory for up to eight seconds so you can undo the deletion. Deleting a library copy leaves the original imported file or the version 0.9 `script.txt` in place.

To remove the entire library, quit CueRafter and delete the folder shown above in Finder. This also removes any version 0.9 script in that folder. Delete imported originals separately if you no longer need them.

## Microphone and voice following

Voice following is optional and off by default. On macOS 26 or later, turning it on requests microphone access. Timed reading needs no microphone.

The microphone is active during the countdown and while the prompter listens for your next words, even when you are silent. It turns off when you pause, minimize the prompter, finish the script or turn off voice following.
It also turns off when the display or your Mac goes to sleep.

To stop voice following, go to **Settings > Voice** in CueRafter and turn off **Follow my voice**. To revoke microphone access, go to **System Settings > Privacy & Security > Microphone** and turn off access for CueRafter.

Apple's Speech framework processes your voice on your Mac to match spoken words to the script. CueRafter does not save or transmit audio or transcripts. If a language model is missing, macOS may download it from Apple.

## Links and contact

The links to [CueRafter Help](docs/HELP.md) and this privacy policy open GitHub in your browser. GitHub's [privacy statement](https://docs.github.com/en/site-policy/privacy-policies/github-general-privacy-statement) applies when you visit.

For privacy questions, use [GitHub Issues](https://github.com/Senku24/notch-prompter/issues). Issues are public. Please leave out private scripts and personal information.
