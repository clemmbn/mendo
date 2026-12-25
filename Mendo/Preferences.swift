// Preferences.swift
// Purpose: the user settings: global shortcut, reminder interval and privacy, launch at login,
// backup folder, and the last choices made in the timer.
import Carbon.HIToolbox
import Foundation
import KeyboardShortcuts
import MendoCore

extension KeyboardShortcuts.Name {
    /// Opens or closes the main window. The library stores the user's choice in UserDefaults.
    static let toggleMendo = Self(
        "toggleMendo",
        initial: .init(KeyboardLayout.key(typing: "m") ?? .m, modifiers: [.control, .option]))
}

/// Finds keys by what they type. The library's `.m` means a physical position, the M of a US
/// keyboard, which types a comma on a French one.
enum KeyboardLayout {
    /// The key that types a character on the current keyboard layout.
    /// - Parameter character: a character typed without any modifier.
    /// - Returns: the key, or nil if no key types it, for example on a Cyrillic layout.
    static func key(typing character: String) -> KeyboardShortcuts.Key? {
        guard let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
            let property = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData)
        else { return nil }
        let data = Unmanaged<CFData>.fromOpaque(property).takeUnretainedValue() as Data
        // Key codes of the main keyboard and keypad all fit below 128.
        let code = (UInt16(0)..<128).first { typed(by: $0, layout: data) == character }
        return code.map { KeyboardShortcuts.Key(rawValue: Int($0)) }
    }

    /// What a key types without any modifier.
    /// - Parameters:
    ///   - code: the physical key.
    ///   - layout: the layout's `UCKeyboardLayout` data.
    /// - Returns: the typed text, empty if the key types nothing.
    private static func typed(by code: UInt16, layout: Data) -> String {
        var deadKeys: UInt32 = 0
        var length = 0
        var characters = [UniChar](repeating: 0, count: 4)
        layout.withUnsafeBytes { bytes in
            guard let layout = bytes.bindMemory(to: UCKeyboardLayout.self).baseAddress else {
                return
            }
            _ = UCKeyTranslate(
                layout, code, UInt16(kUCKeyActionDisplay), 0, UInt32(LMGetKbdType()),
                OptionBits(kUCKeyTranslateNoDeadKeysBit), &deadKeys, characters.count, &length,
                &characters)
        }
        return String(utf16CodeUnits: characters, count: length)
    }
}

enum Preferences {
    static let reminderMinutesKey = "reminderMinutes"
    static let hidesReminderTextKey = "hidesReminderText"
    static let launchAtLoginKey = "launchAtLogin"
    static let timerMinutesKey = "timerMinutes"
    static let usesBreaksKey = "timerUsesBreaks"
    static let breakMinutesKey = "timerBreakMinutes"
    private static let backupFolderKey = "backupFolder"

    /// Sets the defaults. Must run before any setting is read.
    static func registerDefaults() {
        UserDefaults.standard.register(defaults: [
            reminderMinutesKey: ReminderPolicy.defaultInterval,
            hidesReminderTextKey: false,
            launchAtLoginKey: true,
        ])
    }

    /// Minutes between reminders. 0 means off.
    static var reminderMinutes: Int { UserDefaults.standard.integer(forKey: reminderMinutesKey) }
    /// Whether the reminder bubble leaves out the task's text.
    static var hidesReminderText: Bool { UserDefaults.standard.bool(forKey: hidesReminderTextKey) }
    static var launchAtLogin: Bool { UserDefaults.standard.bool(forKey: launchAtLoginKey) }

    /// Where backups are saved. Nil means off, the default.
    static var backupFolder: URL? {
        // A plain path is enough: the app is not sandboxed, so it needs no security bookmark.
        get {
            UserDefaults.standard.string(forKey: backupFolderKey)
                .map { URL(filePath: $0, directoryHint: .isDirectory) }
        }
        set { UserDefaults.standard.set(newValue?.path, forKey: backupFolderKey) }
    }
}
