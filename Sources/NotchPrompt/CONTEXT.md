# App source

`main.swift` starts an accessory `NSApplication`. `AppDelegate.swift` owns the status menu, standard windows, shortcut registration and focus handoff. It keeps the live UI out of the XCTest host.

- [Core](Core/CONTEXT.md) holds reading and persistence logic. [UI](UI/CONTEXT.md) connects it to AppKit and SwiftUI. [Voice](Voice/CONTEXT.md) handles audio. [Debug](Debug/CONTEXT.md) holds development modes.
- [project.yml](../../project.yml) defines bundle metadata and entitlements. Keep the bundle ID stable so the app can find existing scripts. `PrivacyInfo.xcprivacy` declares UserDefaults use. The asset catalog holds the app icon.
