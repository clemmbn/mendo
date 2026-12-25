// SettingsView.swift
// Purpose: the settings: global shortcut, launch at login, reminder interval and privacy, backup
// folder, updates.
import AppKit
import KeyboardShortcuts
import MendoCore
import SwiftUI

struct SettingsView: View {
    let model: AppModel
    @Bindable var updates: UpdateController
    @AppStorage(Preferences.reminderMinutesKey) private var reminderMinutes =
        ReminderPolicy.defaultInterval
    @AppStorage(Preferences.hidesReminderTextKey) private var hidesReminderText = false
    @AppStorage(Preferences.launchAtLoginKey) private var launchAtLogin = true

    var body: some View {
        Form {
            Section {
                general
            }
            Section {
                reminders
            } footer: {
                // Says why, because the reason is not obvious from the name of the setting.
                Text(
                    "Reminders can appear while you share your screen. Hide the text to keep your "
                        + "tasks private. Click a reminder to see the task in Mendo."
                )
                .foregroundStyle(.secondary)
            }
            Section {
                backupFolder
            } footer: {
                backupNote
            }
            Section {
                version
            } footer: {
                if updates.isAvailable {
                    Text("Mendo connects to GitHub to look for updates. It sends nothing about your tasks.")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
        // The window always fits its content. Without this, a scroll bar shows on Macs set to
        // always show them.
        .scrollDisabled(true)
        .frame(width: 380)
        .fixedSize()
    }

    /// Shortcut and launch at login.
    @ViewBuilder private var general: some View {
        KeyboardShortcuts.Recorder("Open or close Mendo", name: .toggleMendo)
        Toggle("Launch at login", isOn: $launchAtLogin)
            .onChange(of: launchAtLogin) { _, isOn in LaunchAtLogin.apply(isOn) }
    }

    /// How often reminders appear, and whether they show the task.
    @ViewBuilder private var reminders: some View {
        Picker("Remind me", selection: $reminderMinutes) {
            ForEach(ReminderPolicy.intervalChoices, id: \.self) { minutes in
                Text(minutes == 0 ? "Never" : "Every \(minutes) minutes").tag(minutes)
            }
        }
        Toggle("Hide task text in reminders", isOn: $hidesReminderText)
            .onChange(of: hidesReminderText) { _, isOn in
                Log.reminder.info("Hide task text: \(isOn)")
            }
    }

    /// The current version, and how it is updated. Copies built from the code only show the version.
    @ViewBuilder private var version: some View {
        if updates.isAvailable {
            Toggle("Update automatically", isOn: $updates.isAutomatic)
        }
        LabeledContent("Version") {
            HStack {
                Text(UpdateController.version)
                if updates.isAvailable {
                    Button(updates.isReady ? "Restart to Update" : "Check Now", action: updates.checkNow)
                }
            }
        }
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
