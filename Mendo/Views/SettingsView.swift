// SettingsView.swift
// Purpose: the settings: global shortcut, reminder interval, launch at login, backup folder.
import AppKit
import KeyboardShortcuts
import MendoCore
import SwiftUI

struct SettingsView: View {
    let model: AppModel
    @AppStorage(Preferences.reminderMinutesKey) private var reminderMinutes =
        ReminderPolicy.defaultInterval
    @AppStorage(Preferences.launchAtLoginKey) private var launchAtLogin = true

    var body: some View {
        Form {
            Section {
                general
            }
            Section {
                backupFolder
            } footer: {
                backupNote
            }
        }
        .formStyle(.grouped)
        // The window always fits its content. Without this, a scroll bar shows on Macs set to
        // always show them.
        .scrollDisabled(true)
        .frame(width: 380)
        .fixedSize()
    }

    /// Shortcut, reminders and launch at login.
    @ViewBuilder private var general: some View {
        KeyboardShortcuts.Recorder("Open or close Mendo", name: .toggleMendo)
        Picker("Remind me", selection: $reminderMinutes) {
            ForEach(ReminderPolicy.intervalChoices, id: \.self) { minutes in
                Text(minutes == 0 ? "Never" : "Every \(minutes) minutes").tag(minutes)
            }
        }
        Toggle("Launch at login", isOn: $launchAtLogin)
            .onChange(of: launchAtLogin) { _, isOn in LaunchAtLogin.apply(isOn) }
    }

    /// The chosen folder, with buttons to change it or turn backups off.
    @ViewBuilder private var backupFolder: some View {
        if let folder = model.backups.folder {
            LabeledContent("Backups") {
                // The Finder name, for example "iCloud Drive" instead of its technical folder name.
                Text(FileManager.default.displayName(atPath: folder.path))
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(folder.path)
            }
            // On their own row: next to a long folder name, they would not fit.
            HStack {
                Spacer()
                Button("Turn Off") { model.backUp(to: nil) }
                Button("Choose…", action: chooseFolder)
            }
        } else {
            LabeledContent("Backups") {
                HStack {
                    Text("Off")
                    Button("Choose…", action: chooseFolder)
                }
            }
        }
    }

    /// Explains the backups, or says that the last one failed.
    @ViewBuilder private var backupNote: some View {
        if model.backups.hasFailed {
            Text("The last backup failed. Check that the folder still exists, or choose another.")
                .foregroundStyle(.red)
        } else {
            Text("Saves a copy of your tasks after each change. One file per day, for 30 days.")
                .foregroundStyle(.secondary)
        }
    }

    /// Lets the user pick the backup folder, starting from the current one or iCloud Drive.
    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.prompt = "Choose"
        panel.message = "Choose where Mendo saves its backups."
        // Without iCloud Drive this folder does not exist, and the panel opens where it last was.
        panel.directoryURL =
            model.backups.folder
            ?? URL.libraryDirectory.appending(path: "Mobile Documents/com~apple~CloudDocs")
        guard panel.runModal() == .OK, let folder = panel.url else {
            Log.app.info("Backup folder choice cancelled")
            return
        }
        model.backUp(to: folder)
    }
}
