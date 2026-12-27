# CueRafter help

## Start reading

When you see **Look up**, choose **Start Tour** or press the show or minimize shortcut (Control-Command-P by default). The prompter opens and asks you to click the text to pause, scroll over it with two fingers, then use the shortcut to hide and show it. Each step advances on its own when you finish it. The prompter repeats its line if you leave it alone. Choose **Next** to skip a step or **Skip Tour** to open the editor.

On the last page, choose **Write a Script** or **Try the Practice Script**. On macOS 26 or later, **Follow my voice** is off by default. Turn it on to request microphone access. The prompter may appear in a screen share or recording. Share a single window and test first.

The tour keeps your saved scripts and reading place intact. To replay it, open the editor and choose **Help > Show Welcome**.

Look for the CueRafter icon with left-aligned lines in the macOS menu bar at the top of the screen. It is available while CueRafter is running, even with no window open. Click it and choose **Open Script Editor**.

Select a script and click **Start**. The prompter opens below the camera on a MacBook with a notch, or at the top center of a display without one. Click the text to skip the countdown. Once reading starts, click the text to pause or resume. Scroll with two fingers over the text to move back or ahead.

Move the pointer over the prompter to show its controls. Timed reading slows to half speed while the pointer is over it. Use **Minimize** to hide the prompter and keep your place. When you return, choose **Resume** or **Start Over**. At the end, the prompter closes after five seconds. Choose **Keep Open** to leave it on screen or **Replay** to read again.

## Manage scripts

- Click **New Script** and write or paste your text. Edit the **Title** field to rename a script.
- Choose **File > Import…** or drag a `.txt` or `.md` file into the editor. CueRafter adds a plain text copy.
- Use **Search scripts** to find a script by title or by words in the script.
- Right-click a script in the sidebar and choose **Duplicate** or **Delete**. After deleting a script, click **Undo** within eight seconds to restore it.

## Set the pace

In the editor, choose a **Pace** for the selected script.

- **Speed** sets a pace from 60 to 240 words per minute. The default is 140.
- **Duration** sets a target reading time. CueRafter calculates a speed within the same range.
- **Voice** follows the words you read aloud on macOS 26 or later.

## Default keyboard shortcuts

The shortcuts work while another app has focus. Only **Show or minimize the prompter** works when the prompter is closed. Change the defaults in **Settings… > Shortcuts**.

| Action | Default shortcut |
| --- | --- |
| Show or minimize the prompter | Control-Command-P |
| Pause or resume | Control-Command-Return |
| Slow Down by 10 words per minute | Control-Command-Left Arrow |
| Speed Up by 10 words per minute | Control-Command-Right Arrow |
| Previous Line | Control-Command-Up Arrow |
| Next Line | Control-Command-Down Arrow |

## Follow your voice

Voice following requires macOS 26 or later, a supported language and microphone access. Choose **Voice** in the editor or turn on **Follow my voice** in **Settings… > Voice**. Allow microphone access when macOS asks. Choose the language you will read in under **Language**. If macOS needs a language model, wait until the status says **Ready**. The first time you use voice following after updating, macOS may download another Apple language model for your chosen language. If your Mac is offline, voice following can use a model already installed for that language.

The prompter advances when it recognizes words from the script and waits while you are silent. The microphone turns off when you pause, minimize the prompter or finish the script. It also turns off when the display or your Mac goes to sleep.

- **Microphone blocked**. Open **System Settings > Privacy & Security > Microphone** and allow access for CueRafter.
- **No words in script**. Add words in the editor or choose **Use Timer**. The microphone turns off when the script has no words to follow.
- If voice following has a problem, choose **Use Timer** in the prompter or in the CueRafter menu bar menu. Timed reading works without microphone access.

## Choose a display and change the look

Click the CueRafter menu bar icon and choose **Settings…**.

- In **General**, use **Display** to choose a screen. **Automatic** uses a display with a notch if one is available. Otherwise it uses your main display. Set **Countdown** to **3 seconds**, **5 seconds** or **Off**.
- In **Prompter**, preview changes to **Width**, **Lines shown**, **Text size** and **Background**. You can show two to five lines.

CueRafter supports VoiceOver and respects Reduce Motion, Reduce Transparency and Increase Contrast. Reduce Motion turns off line animations.

## Share your screen

The prompter may appear in a screen share or recording. Share a single window and test first. Check what others can see before opening a private script.

## Troubleshooting

- **The prompter is missing.** Press Control-Command-P if you use the default shortcut. Check **Display** in **Settings… > General** if it opens on the wrong screen.
- **A shortcut does not work.** Check **Settings… > Shortcuts**. If CueRafter says a shortcut is unavailable, choose another that includes Control or Command.
- **Can’t open this script**. Quit and reopen CueRafter to try reading the file again.
- **Your script from version 0.9 did not carry over.** If CueRafter reports that it could not copy the script, quit and reopen the app to retry. CueRafter keeps the original file.

## Privacy and contact

Read the [privacy policy](../PRIVACY.md) for details on scripts and microphone access.

[CueRafter website](https://cuerafter.paulnixon.in)

Ask a question or report a problem through [GitHub Issues](https://github.com/Senku24/notch-prompter/issues). Issues are public. Leave out private script text and personal information.
