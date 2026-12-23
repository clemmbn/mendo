// Preferences.swift
// Purpose: the three user settings: global shortcut, reminder interval, launch at login.
import Foundation
import KeyboardShortcuts
import MendoCore

extension KeyboardShortcuts.Name {
    /// Opens or closes the main window. The library stores the user's choice in UserDefaults.
    static let toggleMendo = Self("toggleMendo", initial: .init(.m, modifiers: [.control, .option]))
}

enum Preferences {
    static let reminderMinutesKey = "reminderMinutes"
    static let launchAtLoginKey = "launchAtLogin"

    /// Sets the defaults. Must run before any setting is read.
    static func registerDefaults() {
        UserDefaults.standard.register(defaults: [
            reminderMinutesKey: ReminderPolicy.defaultInterval,
            launchAtLoginKey: true,
        ])
    }

    /// Minutes between reminders. 0 means off.
    static var reminderMinutes: Int { UserDefaults.standard.integer(forKey: reminderMinutesKey) }
    static var launchAtLogin: Bool { UserDefaults.standard.bool(forKey: launchAtLoginKey) }
}
