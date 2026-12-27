import Foundation

/// Every word the user reads, in one place.
enum L {
    /// Set once, as APP_DISPLAY_NAME in project.yml.
    static let appName = Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? "NotchPrompt"

    // MARK: Prompter
    static let editScript = "Edit Script"
    static let minimize = "Minimize"
    static let slower = "Slow Down"
    static let faster = "Speed Up"
    static let back = "Previous Line"
    static let forward = "Next Line"
    static let pause = "Pause"
    static let resume = "Resume"
    static let start = "Start"
    static let startOver = "Start Over"
    static let replay = "Replay"
    static let keepOpen = "Keep Open"
    static let close = "Close"
    static let paused = "Paused"
    static let done = "Done"
    static let halfSpeed = "½ speed"
    static let clickToStart = "Click to start"
    static let listening = "Listening"
    static let voicePreparing = "Setting up voice"
    static let useTimer = "Use Timer"
    static let scriptText = "Script"
    static let clickPauses = "Pauses or resumes reading"
    static func wpm(_ n: Int) -> String { "\(n) wpm" }
    static func timeLeft(_ time: String) -> String { "\(time) left" }
    static func line(_ n: Int, of total: Int) -> String { "Line \(n) of \(total)" }
    static func startsIn(_ seconds: Int) -> String { "Starts in \(seconds)" }
    static func closesIn(_ seconds: Int) -> String { "Closes in \(seconds) s" }

    // MARK: Editor
    static let newScript = "New Script"
    static let importScript = "Import…"
    static let duplicate = "Duplicate"
    static let delete = "Delete"
    static let undo = "Undo"
    static let search = "Search scripts"
    static let untitled = "Untitled"
    static let titleField = "Title"
    static let editorPlaceholder = "Write or paste your script"
    static let noScripts = "No scripts yet"
    static let noScriptsDetail = "You can import plain text and Markdown files."
    static let noResults = "No scripts match your search"
    static let speed = "Speed"
    static let length = "Duration"
    static let voice = "Voice"
    static let pace = "Pace"
    static let paceVoiceNote = "The script follows the words you read aloud."
    static let hidePrompter = "Hide Prompter"
    static let showPrompter = "Show Prompter"
    static let unreadable = "Can’t open this script"
    static let unreadableDetail = "Quit and reopen the app to try reading the file again."
    static func words(_ n: Int) -> String { n == 1 ? "1 word" : "\(n) words" }
    static func pausedAt(_ percent: Int) -> String { "Paused at \(percent)%" }
    static func deleted(_ title: String) -> String { "“\(title)” deleted" }
    static func saveFailed(_ reason: String) -> String { "Couldn’t save changes. Try again. \(reason)" }
    static let quitUnsaved = "Couldn’t save script changes"
    static let quitUnsavedDetail = "Quitting now will discard changes made since the last successful save. Keep the app open to try saving again or copy the script text."
    static let keepAppOpen = "Keep App Open"
    static let quitWithoutSaving = "Quit Without Saving"
    static let migrationFailed = "Couldn’t copy your script from the earlier version. Your original is safe. Quit and reopen \(appName) to try again."
    static func importFailed(_ name: String) -> String { "Couldn’t import “\(name)”. Try another plain text or Markdown file." }
    static func copyName(_ title: String) -> String { "\(title) copy" }

    // MARK: Menus
    static let resumePrompter = "Resume Prompter"
    static let startPrompter = "Start Prompter"
    static let minimizePrompter = "Minimize Prompter"
    static let openEditor = "Open Script Editor"
    static let settings = "Settings…"
    static let about = "About \(appName)"
    static let quit = "Quit \(appName)"
    static let aboutCredits = "A teleprompter that keeps your script near the camera.\nSet a pace or let the prompter follow your voice."
    static let privacyPolicy = "Privacy Policy"
    static let help = "\(appName) Help"
    static let welcomeMenu = "Show Welcome"

    static let hideApp = "Hide \(appName)", hideOthers = "Hide Others", showAll = "Show All"
    static let fileMenu = "File", closeWindow = "Close Window"
    static let editMenu = "Edit", redo = "Redo", cut = "Cut", copy = "Copy", paste = "Paste", selectAll = "Select All"
    static let windowMenu = "Window", minimizeWindow = "Minimize", zoom = "Zoom"
    static let helpMenu = "Help"

    // MARK: Settings
    static let general = "General"
    static let prompter = "Prompter"
    static let shortcuts = "Shortcuts"
    static let launchAtLogin = "Open at login"
    static let launchNeedsApproval = "Allow \(appName) to open at login in System Settings."
    static let openSystemSettings = "Open System Settings"
    static let showOnLaunch = "Show the prompter when the app opens"
    static let countdown = "Countdown"
    static let off = "Off"
    static func seconds(_ n: Int) -> String { "\(n) seconds" }
    static let display = "Display"
    static let displayAutomatic = "Automatic"
    static let displayAway = "Selected display is disconnected"
    static let displayNote = "Automatic uses a display with a notch when available, or your main display."
    static let sharing = "Screen sharing"
    static let sharingNote = "The prompter asks macOS to leave it out of screen sharing and recordings. Some apps may still show it. Share a single window if you can, and check what others see in a test call."
    static let width = "Width"
    static let small = "Small", medium = "Medium", large = "Large"
    static let linesShown = "Lines shown"
    static let textSize = "Text size"
    static func points(_ n: Int) -> String { "\(n) pt" }
    static let background = "Background"
    static let clearer = "More transparent", solid = "Solid"
    static let previewLines = ["Look toward the camera.", "Read at your usual pace.", "Follow the highlighted line.", "The next line moves into place", "as you read."]

    static let followVoice = "Follow my voice"
    static let followVoiceNote = "The script follows the words you read aloud and waits when you stop. Off by default."
    static let voicePrivacy = "Speech recognition runs on this Mac. The app never saves or sends audio or transcripts. macOS may need a one-time download for your chosen language. The microphone is on during the countdown and while the script is running. It turns off when you pause, minimize the prompter, or reach the end."
    static let voiceNeedsSystem = "Requires macOS 26 or later."
    static let language = "Language"
    static let languageAutomatic = "Same as this Mac"
    static let voiceReady = "Ready"
    static let voiceUnsupported = "Voice following doesn’t support this language. Choose another in Settings."
    static let voiceDenied = "Microphone access denied. Allow it in System Settings."
    static let voiceDeniedShort = "Microphone blocked"
    static let voiceFailedShort = "Voice unavailable"
    static let voiceNothingToRead = "This script has no words to read. Add text to follow your voice."
    static let voiceNothingShort = "No words in script"
    static let voiceNoFormat = "Can’t use this microphone. Try another or use the timer."
    static let voiceNoInput = "No microphone found. Connect one or use the timer."
    static func voiceDownloading(_ percent: Int) -> String { "Language download \(percent)%" }

    static let shortcutToggle = "Show or minimize the prompter"
    static let shortcutPause = "Pause or resume"
    static let shortcutsNote = "Use these shortcuts from any app. Only the show or minimize shortcut works while the prompter is closed."
    static let shortcutRecord = "Press a Shortcut"
    static let shortcutNeedsModifier = "Try a shortcut that includes Control or Command."
    static let shortcutTaken = "This shortcut is unavailable. Try another."
    static func shortcutDuplicate(_ action: String) -> String { "“\(action)” already uses this shortcut. Try another." }
    static let restoreDefaults = "Restore Defaults"

    // MARK: Welcome
    static let tourTitle = "Look up"
    static let tourBody = "Your prompter is about to drop down from the top of your screen."
    static let tourStart = "Start Tour"
    /// {keys} stands for the shortcut that shows and hides the prompter. `says` is what the prompter itself reads out.
    static let tourSteps: [(ask: String, detail: String, says: String, done: String)] = [
        (ask: "Click the text to pause", detail: "Click again to resume when you’re ready.",
         says: "Hi, I’m your prompter. I can wait while you take a sip. Click my text to pause.", done: "Perfect timing."),
        (ask: "Scroll with two fingers", detail: "Scroll over the text to go back or skip ahead.",
         says: "I’m happy to repeat myself. To go back or skip ahead, scroll over me with two fingers.", done: "You’ve got it."),
        (ask: "Hide and show the prompter", detail: "Press {keys} to hide it. Press again to return to the same line.",
         says: "I’ll save your place. Press {keys} to hide me, then press it again to bring me back.", done: "Nicely done.")
    ]
    static let tourComeBack = "Show Prompter"
    static let tourNext = "Next"
    static let tourSkip = "Skip Tour"
    static func tourProgress(_ n: Int, of total: Int) -> String { "\(n) of \(total)" }
    static let tourEndTitle = "You’re ready for the call."
    static let tourEndBody = "Write your own script or try a practice run."
    static let tourEndSays = "That’s enough about me. Can I have a real script now?"
    static let tourVoice = "Follow my voice"
    static let tourVoiceNote = "Off by default. With your microphone, I move as you speak and wait when you stop. Everything stays on this Mac."
    static let tourSharing = "The prompter may appear in screen shares and recordings. Share a single window and test first."
    static let writeScript = "Write a Script"
    static let tryPractice = "Try the Practice Script"
    static let practiceTitle = "Practice script"
    static let practiceScript = """
    Read this aloud at the pace you’d use in a conversation. Keep your eyes near the camera as the next line moves into place.

    If you’re using the timer, rest the pointer over the prompter. The script slows to half speed and the controls appear.

    Click the text to pause, then click again to resume. Scroll with two fingers over the text to move back or ahead. Try going back a line, then read it again.

    The prompter closes five seconds after the end unless you click Keep Open.
    """
}
