import Foundation

/// Preferences in UserDefaults. Reading a value never writes one.
struct Preferences {
    enum Width: String, CaseIterable, Identifiable {
        case small, medium, large
        var id: String { rawValue }
        var points: CGFloat { switch self { case .small: 400; case .medium: 480; case .large: 620 } }
    }

    static let fontRange = 14.0...40.0
    static let linesRange = 2...5
    static let opacityRange = 0.25...1.0
    static let countdowns = [0, 3, 5]

    let defaults: UserDefaults
    init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    var fontSize: Double {
        get { value("fontSize", 22, Self.fontRange) }
        nonmutating set { defaults.set(newValue, forKey: "fontSize") }
    }
    var baseWPM: Int {
        get { (defaults.object(forKey: "baseWPM") as? Int).map(Speed.clamp) ?? Speed.default }
        nonmutating set { defaults.set(newValue, forKey: "baseWPM") }
    }
    var width: Width {
        get { defaults.string(forKey: "width").flatMap(Width.init) ?? .medium }
        nonmutating set { defaults.set(newValue.rawValue, forKey: "width") }
    }
    var lines: Int {
        get { Int(value("lines", 3, 2...5)) }
        nonmutating set { defaults.set(newValue, forKey: "lines") }
    }
    /// How solid the dark reading surface is; 1 is fully opaque.
    var opacity: Double {
        get { value("opacity", 0.55, Self.opacityRange) }
        nonmutating set { defaults.set(newValue, forKey: "opacity") }
    }
    var countdown: Int {
        get { defaults.object(forKey: "countdown") as? Int ?? 3 }
        nonmutating set { defaults.set(newValue, forKey: "countdown") }
    }
    /// Display UUID, or nil for "the notched display, otherwise the main one".
    var display: String? {
        get { defaults.string(forKey: "display") }
        nonmutating set { defaults.set(newValue, forKey: "display") }
    }
    var voice: Bool {
        get { defaults.bool(forKey: "voice") }
        nonmutating set { defaults.set(newValue, forKey: "voice") }
    }
    /// Language for voice following, or nil for the Mac's language.
    var voiceLocale: String? {
        get { defaults.string(forKey: "voiceLocale") }
        nonmutating set { defaults.set(newValue, forKey: "voiceLocale") }
    }
    /// Pop out of the notch when the app opens. V1 defaulted to on; only an explicit choice counts now.
    var showOnLaunch: Bool {
        get { defaults.bool(forKey: "showOnLaunch") }
        nonmutating set { defaults.set(newValue, forKey: "showOnLaunch") }
    }
    var welcomed: Bool {
        get { defaults.bool(forKey: "welcomed") }
        nonmutating set { defaults.set(newValue, forKey: "welcomed") }
    }
    var hotKeys: [HotKeyAction: HotKey] {
        get {
            let saved = defaults.data(forKey: "hotKeys").flatMap { try? JSONDecoder().decode([String: HotKey].self, from: $0) } ?? [:]
            return Dictionary(uniqueKeysWithValues: HotKeyAction.allCases.map { ($0, saved[$0.rawValue] ?? $0.defaultKey) })
        }
        nonmutating set {
            let raw = Dictionary(uniqueKeysWithValues: newValue.map { ($0.key.rawValue, $0.value) })
            defaults.set(try? JSONEncoder().encode(raw), forKey: "hotKeys")
        }
    }

    private func value(_ key: String, _ fallback: Double, _ range: ClosedRange<Double>) -> Double {
        guard let v = (defaults.object(forKey: key) as? NSNumber)?.doubleValue else { return fallback }
        return min(max(v, range.lowerBound), range.upperBound)
    }
}
