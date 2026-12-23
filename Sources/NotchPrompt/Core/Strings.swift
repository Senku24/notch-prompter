import Foundation

/// Every word the user reads, in one place.
enum L {
    /// The only place the app's name appears in the interface. (Finder's name comes from project.yml.)
    static let appName = "NotchPrompt"

    // MARK: Prompter
    static let editScript = "Edit script"
    static let minimize = "Minimize"
    static let slower = "Slower"
    static let faster = "Faster"
    static let back = "Back one line"
    static let forward = "Forward one line"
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
    static let clickToStart = "Click to start now"
    static let listening = "Listening"
    static let voicePreparing = "Getting voice ready…"
    static let useTimer = "Use Timer"
    static let scriptText = "Script"
    static let clickPauses = "Pauses or resumes"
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
    static let editorPlaceholder = "Write or paste your script here."
    static let noScripts = "No Scripts Yet"
    static let noScriptsDetail = "Write one here, or import a text or Markdown file."
    static let noResults = "No matching scripts"
    static let speed = "Speed"
    static let length = "Length"
    static let voice = "Voice"
    static let pace = "Pace"
    static let paceVoiceNote = "The script moves as you speak."
    static let hidePrompter = "Hide Prompter"
    static let showPrompter = "Show Prompter"
    static let unreadable = "This script can’t be opened"
    static let unreadableDetail = "The file couldn’t be read, so it has been left untouched. Quit and reopen the app to try again."
    static func words(_ n: Int) -> String { n == 1 ? "1 word" : "\(n) words" }
    static func pausedAt(_ percent: Int) -> String { "Paused at \(percent)%" }
    static func deleted(_ title: String) -> String { "“\(title)” deleted" }
    static func saveFailed(_ reason: String) -> String { "Your changes aren’t saved: \(reason)" }
    static func importFailed(_ name: String) -> String { "“\(name)” couldn’t be imported. Choose a plain text or Markdown file." }
    static func copyName(_ title: String) -> String { "\(title) copy" }

    // MARK: Menus
    static let resumePrompter = "Resume Prompter"
    static let startPrompter = "Start Prompter"
    static let minimizePrompter = "Minimize Prompter"
    static let openEditor = "Open Editor"
    static let settings = "Settings…"
    static let about = "About \(appName)"
    static let quit = "Quit \(appName)"
    static let aboutCredits = "A teleprompter that sits at your camera.\nYour scripts and your voice stay on this Mac."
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
    static let launchNeedsApproval = "Allow \(appName) in System Settings > General > Login Items."
    static let openSystemSettings = "Open System Settings"
    static let showOnLaunch = "Show the prompter when the app opens"
    static let countdown = "Countdown"
    static let off = "Off"
    static func seconds(_ n: Int) -> String { "\(n) seconds" }
    static let display = "Display"
    static let displayAutomatic = "Automatic"
    static let displayAway = "Chosen display (not connected)"
    static let displayNote = "Automatic picks the display with a notch, or your main display."
    static let sharing = "Screen sharing"
    static let sharingNote = "The prompter asks macOS to leave it out of recordings and shared screens, but some apps still show it. Share a single window instead of the whole display, and try it in a test call first."
    static let width = "Width"
    static let small = "Small", medium = "Medium", large = "Large"
    static let linesShown = "Lines shown"
    static let textSize = "Text size"
    static func points(_ n: Int) -> String { "\(n) pt" }
    static let background = "Background"
    static let clearer = "Clearer", solid = "Solid"
    static let previewLines = ["Look at the camera and read", "at the pace you normally speak.", "The next lines are waiting", "just below this one,", "ready when you are."]

    static let followVoice = "Follow my voice"
    static let followVoiceNote = "The script moves when you say its words and waits when you stop. Background noise and side remarks don’t move it."
    static let voicePrivacy = "Speech is recognized on this Mac. Audio and transcripts are never saved or sent anywhere. The microphone is on only while the script is moving."
    static let voiceNeedsSystem = "Requires macOS 26 or later."
    static let language = "Language"
    static let languageAutomatic = "Same as this Mac"
    static let voiceReady = "Ready"
    static let voiceUnsupported = "This language isn’t available for voice following. Choose another one."
    static let voiceDenied = "Microphone access is off."
    static let voiceDeniedShort = "Microphone is off"
    static let voiceFailedShort = "Voice stopped"
    static let voiceNoFormat = "The microphone’s audio can’t be used for speech recognition."
    static let voiceNoInput = "No microphone was found."
    static func voiceDownloading(_ percent: Int) -> String { "Downloading the language: \(percent)%" }

    static let shortcutToggle = "Show or hide the prompter"
    static let shortcutPause = "Pause or resume"
    static let shortcutsNote = "Shortcuts work while you’re in another app. All but the first are active only while the prompter is on screen."
    static let shortcutRecord = "Type a shortcut"
    static let shortcutNeedsModifier = "Include Control or Command."
    static let shortcutTaken = "Another app or macOS already uses this shortcut."
    static func shortcutDuplicate(_ action: String) -> String { "Already used for “\(action)”." }
    static let restoreDefaults = "Restore Defaults"

    // MARK: Welcome
    static let welcomeTitle = "Read your script while looking at the camera"
    static let welcomeIntro = "The prompter drops down from the top of your screen, right below the camera."
    static let welcomeToggle = "Show or hide it from any app."
    static let welcomePause = "Pause and resume. Clicking the text works too."
    static let welcomeScroll = "Scroll over the text to move through the script."
    static let scrollWord = "Scroll"
    static let writeScript = "Write a Script"
    static let tryPractice = "Try a Practice Script"
    static let practiceTitle = "Practice script"
    static let practiceScript = """
    Hi, and welcome. This is a short practice script.
    Read it out loud at the pace you normally speak.

    Your eyes stay close to the camera, so it looks like you are talking to the person on the other side.

    Now rest the pointer on this text. It slows down, and the controls appear.
    Click the text to pause, and click again to carry on.

    If you lose your place, scroll with two fingers.

    That's all there is to it. When the script ends, the prompter tucks itself away.
    """
}
