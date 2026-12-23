import ServiceManagement

/// Login item through SMAppService: no helper app, no extra permission, and only ever switched on by the user.
enum LaunchAtLogin {
    static var isEnabled: Bool { SMAppService.mainApp.status == .enabled }
    /// macOS wants the user to allow it in System Settings first.
    static var needsApproval: Bool { SMAppService.mainApp.status == .requiresApproval }

    static func set(_ enabled: Bool) throws {
        if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
    }
    static func openSystemSettings() { SMAppService.openSystemSettingsLoginItems() }
}
