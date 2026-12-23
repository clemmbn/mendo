// LaunchAtLogin.swift
// Purpose: keep the login item in sync with the "Launch at login" setting.
import Foundation
import MendoCore
import ServiceManagement

enum LaunchAtLogin {
    /// Registers or unregisters the app as a login item. Errors are logged, not thrown,
    /// because a failure must never block the rest of the app.
    /// - Parameter enabled: the wanted state.
    static func apply(_ enabled: Bool) {
        // A development build would register a path that disappears with the build folder.
        guard Bundle.main.bundlePath.hasPrefix("/Applications/") else {
            Log.app.info("Launch at login skipped: not running from /Applications")
            return
        }
        let service = SMAppService.mainApp
        do {
            if enabled, service.status != .enabled {
                try service.register()
            } else if !enabled, service.status == .enabled {
                try service.unregister()
            }
            Log.app.info("Launch at login: \(enabled), status \(service.status.rawValue)")
        } catch {
            Log.app.error(
                "Launch at login failed: \(error.localizedDescription, privacy: .public)")
        }
    }
}
