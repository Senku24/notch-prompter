import AppKit
import Carbon.HIToolbox

/// What a global shortcut can do.
enum HotKeyAction: String, CaseIterable, Codable, Identifiable {
    case toggle, pause, slower, faster, back, forward
    var id: String { rawValue }
    /// Everything but show/hide is claimed only while the prompter is on screen, so other apps keep their shortcuts.
    var onlyWhileVisible: Bool { self != .toggle }

    var defaultKey: HotKey {
        let mods = UInt32(controlKey | cmdKey)      // not ⌃⌥: that is VoiceOver's own modifier
        switch self {
        case .toggle: return HotKey(code: UInt32(kVK_ANSI_P), modifiers: mods)
        case .pause: return HotKey(code: UInt32(kVK_Return), modifiers: mods)
        case .slower: return HotKey(code: UInt32(kVK_LeftArrow), modifiers: mods)
        case .faster: return HotKey(code: UInt32(kVK_RightArrow), modifiers: mods)
        case .back: return HotKey(code: UInt32(kVK_UpArrow), modifiers: mods)
        case .forward: return HotKey(code: UInt32(kVK_DownArrow), modifiers: mods)
        }
    }
}

struct HotKey: Codable, Equatable {
    var code: UInt32
    /// Carbon modifier mask.
    var modifiers: UInt32

    init(code: UInt32, modifiers: UInt32) { self.code = code; self.modifiers = modifiers }

    init(event: NSEvent) {
        var m = 0
        if event.modifierFlags.contains(.control) { m |= controlKey }
        if event.modifierFlags.contains(.option) { m |= optionKey }
        if event.modifierFlags.contains(.shift) { m |= shiftKey }
        if event.modifierFlags.contains(.command) { m |= cmdKey }
        self.init(code: UInt32(event.keyCode), modifiers: UInt32(m))
    }

    /// Needs Control or Command: Option-only combinations type characters and were unreliable on macOS 15.
    var isUsable: Bool { modifiers & UInt32(controlKey | cmdKey) != 0 }

    var symbols: [String] {
        var s: [String] = []
        if modifiers & UInt32(controlKey) != 0 { s.append("⌃") }
        if modifiers & UInt32(optionKey) != 0 { s.append("⌥") }
        if modifiers & UInt32(shiftKey) != 0 { s.append("⇧") }
        if modifiers & UInt32(cmdKey) != 0 { s.append("⌘") }
        return s + [Self.keyName(code)]
    }
    var label: String { symbols.joined() }

    /// For NSMenuItem, so the menu shows the shortcut next to the command.
    var menuEquivalent: (key: String, mask: NSEvent.ModifierFlags) {
        var mask: NSEvent.ModifierFlags = []
        if modifiers & UInt32(controlKey) != 0 { mask.insert(.control) }
        if modifiers & UInt32(optionKey) != 0 { mask.insert(.option) }
        if modifiers & UInt32(shiftKey) != 0 { mask.insert(.shift) }
        if modifiers & UInt32(cmdKey) != 0 { mask.insert(.command) }
        let special: [Int: Int] = [kVK_LeftArrow: NSLeftArrowFunctionKey, kVK_RightArrow: NSRightArrowFunctionKey,
                                   kVK_UpArrow: NSUpArrowFunctionKey, kVK_DownArrow: NSDownArrowFunctionKey]
        if let f = special[Int(code)] { return (String(UnicodeScalar(UInt16(f))!), mask) }
        if Int(code) == kVK_Return { return ("\r", mask) }
        if Int(code) == kVK_Space { return (" ", mask) }
        let name = Self.keyName(code)
        return (name.count == 1 ? name.lowercased() : "", mask)
    }

    static func keyName(_ code: UInt32) -> String {
        let named: [Int: String] = [
            kVK_Return: "↩", kVK_Space: "Space", kVK_LeftArrow: "←", kVK_RightArrow: "→", kVK_UpArrow: "↑", kVK_DownArrow: "↓",
            kVK_Tab: "⇥", kVK_Delete: "⌫", kVK_ForwardDelete: "⌦", kVK_Escape: "⎋", kVK_Home: "↖", kVK_End: "↘",
            kVK_PageUp: "⇞", kVK_PageDown: "⇟", kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4", kVK_F5: "F5",
            kVK_F6: "F6", kVK_F7: "F7", kVK_F8: "F8", kVK_F9: "F9", kVK_F10: "F10", kVK_F11: "F11", kVK_F12: "F12"]
        if let n = named[Int(code)] { return n }
        // Letter in the user's own keyboard layout.
        guard let source = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue(),
              let raw = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return "?" }
        let data = Unmanaged<CFData>.fromOpaque(raw).takeUnretainedValue() as Data
        var dead: UInt32 = 0, length = 0
        var chars = [UniChar](repeating: 0, count: 4)
        let status = data.withUnsafeBytes { bytes in
            UCKeyTranslate(bytes.bindMemory(to: UCKeyboardLayout.self).baseAddress!, UInt16(code), UInt16(kUCKeyActionDisplay), 0,
                           UInt32(LMGetKbdType()), OptionBits(kUCKeyTranslateNoDeadKeysMask), &dead, 4, &length, &chars)
        }
        guard status == noErr, length > 0 else { return "?" }
        return String(utf16CodeUnits: chars, count: length).uppercased()
    }
}

/// System-wide shortcuts through Carbon hot keys: they work in the sandbox and need no Accessibility or Input Monitoring access.
@MainActor
final class HotKeyCenter {
    var onAction: (HotKeyAction) -> Void = { _ in }
    /// Shortcuts macOS refused because something else already owns them.
    private(set) var unavailable: Set<HotKeyAction> = []

    private var refs: [HotKeyAction: EventHotKeyRef] = [:]
    private var handler: EventHandlerRef?
    private static let signature: OSType = 0x4E50_4B59   // 'NPKY'

    func register(_ keys: [HotKeyAction: HotKey], prompterVisible: Bool) {
        installHandler()
        refs.values.forEach { UnregisterEventHotKey($0) }
        refs = [:]
        unavailable = []
        for (n, action) in HotKeyAction.allCases.enumerated() {
            guard let key = keys[action], prompterVisible || !action.onlyWhileVisible else { continue }
            var ref: EventHotKeyRef?
            let status = RegisterEventHotKey(key.code, key.modifiers, EventHotKeyID(signature: Self.signature, id: UInt32(n)),
                                             GetApplicationEventTarget(), 0, &ref)
            if status == noErr, let ref { refs[action] = ref } else { unavailable.insert(action) }
        }
    }

    private func installHandler() {
        guard handler == nil else { return }
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, context in
            var id = EventHotKeyID()
            guard let context, GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                                                 MemoryLayout<EventHotKeyID>.size, nil, &id) == noErr else { return OSStatus(eventNotHandledErr) }
            let center = Unmanaged<HotKeyCenter>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated {
                let all = HotKeyAction.allCases
                if Int(id.id) < all.count { center.onAction(all[Int(id.id)]) }
            }
            return noErr
        }, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), &handler)
    }
}
