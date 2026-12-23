// SettingsView.swift
// Purpose: the three settings: global shortcut, reminder interval, launch at login.
import KeyboardShortcuts
import MendoCore
import SwiftUI

struct SettingsView: View {
    @AppStorage(Preferences.reminderMinutesKey) private var reminderMinutes =
        ReminderPolicy.defaultInterval
    @AppStorage(Preferences.launchAtLoginKey) private var launchAtLogin = true

    var body: some View {
        Form {
            KeyboardShortcuts.Recorder("Open or close Mendo", name: .toggleMendo)
            Picker("Remind me", selection: $reminderMinutes) {
                ForEach(ReminderPolicy.intervalChoices, id: \.self) { minutes in
                    Text(minutes == 0 ? "Never" : "Every \(minutes) minutes").tag(minutes)
                }
            }
            Toggle("Launch at login", isOn: $launchAtLogin)
                .onChange(of: launchAtLogin) { _, isOn in LaunchAtLogin.apply(isOn) }
        }
        .formStyle(.grouped)
        .frame(width: 380)
        .fixedSize()
    }
}
