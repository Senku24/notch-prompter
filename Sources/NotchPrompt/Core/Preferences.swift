import Foundation

/// Preferences in UserDefaults.
struct Preferences {
    static let fontRange = 14.0...40.0
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    var fontSize: Double {
        get {
            let v = defaults.double(forKey: "fontSize")
            return v == 0 ? 22 : min(max(v, Self.fontRange.lowerBound), Self.fontRange.upperBound)
        }
        nonmutating set { defaults.set(newValue, forKey: "fontSize") }
    }

    var baseWPM: Int {
        get {
            let v = defaults.integer(forKey: "baseWPM")
            return v == 0 ? Speed.default : Speed.clamp(v)
        }
        nonmutating set { defaults.set(newValue, forKey: "baseWPM") }
    }

    var tipDismissed: Bool {
        get { defaults.bool(forKey: "tipDismissed") }
        nonmutating set { defaults.set(newValue, forKey: "tipDismissed") }
    }

    /// Pop the overlay out of the notch when the app launches (if there is a script). Default on.
    var showOnLaunch: Bool {
        get { defaults.object(forKey: "showOnLaunch") as? Bool ?? true }
        nonmutating set { defaults.set(newValue, forKey: "showOnLaunch") }
    }
}
