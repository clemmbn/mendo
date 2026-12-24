// BackupController.swift
// Purpose: remember the chosen backup folder, and write backups there without slowing the app.
// Constraint: a failed backup never affects the task file. It is shown in Settings and tried again
// at the next change.
import Foundation
import MendoCore
import Observation

@MainActor
@Observable
final class BackupController {
    /// The chosen folder, or nil when backups are off.
    private(set) var folder: URL?
    /// Whether the last backup failed.
    private(set) var hasFailed = false

    /// A serial queue: iCloud Drive and external disks can be slow, and backups must be written in
    /// the order of the changes.
    @ObservationIgnored private let queue = DispatchQueue(label: "dev.mendo.backup", qos: .utility)

    /// Reads the folder chosen earlier.
    init() {
        folder = Preferences.backupFolder
        Log.storage.info("Backups on: \(self.folder != nil)")
    }

    /// Changes the folder. Existing backups stay where they are.
    /// - Parameter url: the new folder, or nil to turn backups off.
    func use(_ url: URL?) {
        folder = url
        hasFailed = false
        Preferences.backupFolder = url
        // The path is left out: it contains the user's name.
        Log.storage.info("Backup folder changed, backups on: \(url != nil)")
    }

    /// Backs up the session in the background. Does nothing when backups are off.
    /// - Parameter session: what to back up.
    func save(_ session: Session) {
        guard let folder else { return }
        queue.async {
            let hasFailed = Self.write(session, to: folder)
            Task { @MainActor in
                // The folder may have changed in the meantime: an old result no longer matters.
                guard self.folder == folder else { return }
                self.hasFailed = hasFailed
            }
        }
    }

    /// Sets a day's backup aside so that later ones cannot replace it. Does nothing when backups are
    /// off.
    /// - Parameter day: the day whose backup must be kept.
    func keep(_ day: Workday) {
        guard let folder else { return }
        // On the same queue as the backups, so it is done before the next one.
        queue.async {
            do {
                let kept = try BackupFolder(url: folder).keep(day, now: Date())
                Log.storage.info("Backup of the day set aside: \(kept != nil)")
            } catch {
                // Codes only, as in `write`.
                let error = error as NSError
                Log.storage.error(
                    "Backup not set aside: \(error.domain, privacy: .public) \(error.code)")
            }
        }
    }

    /// Waits for backups in progress. Called before quitting.
    func finish() { queue.sync {} }

    /// Writes one backup.
    /// - Parameters:
    ///   - session: what to back up.
    ///   - folder: where to write it.
    /// - Returns: whether it failed.
    private nonisolated static func write(_ session: Session, to folder: URL) -> Bool {
        do {
            try BackupFolder(url: folder).save(session)
            return false
        } catch {
            // Codes only: the description contains the path, and so the user's name.
            let error = error as NSError
            Log.storage.error("Backup failed: \(error.domain, privacy: .public) \(error.code)")
            return true
        }
    }
}
