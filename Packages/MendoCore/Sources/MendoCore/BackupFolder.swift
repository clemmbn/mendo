// BackupFolder.swift
// Purpose: write dated copies of the session in a folder chosen by the user, such as iCloud Drive.
// Constraints: the folder belongs to the user, so only files named like Mendo's own backups are
// ever replaced or deleted. The copies use the same format as the task file, so restoring one only
// takes copying it back.
import Foundation

public struct BackupFolder: Sendable {
    /// How many daily backups are kept.
    public static let keptDays = 30

    public let url: URL

    /// - Parameter url: an existing folder. It is never created here: a missing folder can mean a
    ///   disconnected drive, and creating it would hide that the backups go nowhere useful.
    public init(url: URL) {
        self.url = url
    }

    /// Saves a copy of the session under its current day, replacing that day's earlier copy.
    /// One file per day, rather than one file in total, so a mistake noticed the next day can
    /// still be undone.
    /// - Parameter session: what to back up.
    /// - Returns: the written file.
    /// - Throws: file system or encoding errors, for example if the folder no longer exists.
    @discardableResult
    public func save(_ session: Session) throws -> URL {
        let file = file(for: session.currentDay)
        let isFirstOfTheDay = !FileManager.default.fileExists(atPath: file.path)
        try TaskStore.encode(session).write(to: file, options: .atomic)
        Log.storage.debug("Backed up day \(session.currentDay.id, privacy: .public)")
        // The number of files only grows with a new day.
        if isFirstOfTheDay { deleteOldBackups() }
        return file
    }

    /// Renames a day's backup so that it is never replaced or deleted. For when the tasks were lost
    /// and the list starts empty: the next save would otherwise replace the only good copy.
    /// - Parameters:
    ///   - day: the day whose backup must be kept.
    ///   - now: makes the name unique.
    /// - Returns: the renamed file, or nil if that day has no backup.
    /// - Throws: file system errors.
    @discardableResult
    public func keep(_ day: Workday, now: Date) throws -> URL? {
        let file = file(for: day)
        guard FileManager.default.fileExists(atPath: file.path) else { return nil }
        // Differs from the daily names, so `deleteOldBackups` ignores it.
        let kept = url.appending(
            path: "Mendo \(day.id) kept \(Int(now.timeIntervalSince1970)).json")
        try FileManager.default.moveItem(at: file, to: kept)
        return kept
    }

    /// Where a day's backup is saved.
    /// - Parameter day: the day backed up.
    private func file(for day: Workday) -> URL { url.appending(path: "Mendo \(day.id).json") }

    /// Deletes the oldest backups beyond `keptDays`. Errors are only logged: the new backup is
    /// already safe, and the next day tries again.
    private func deleteOldBackups() {
        do {
            // Dates are zero-padded, so sorting the names also sorts the days.
            let backups = try FileManager.default.contentsOfDirectory(atPath: url.path)
                .filter { $0.wholeMatch(of: /Mendo \d{4}-\d{2}-\d{2}\.json/) != nil }
                .sorted()
            let old = backups.dropLast(Self.keptDays)
            for name in old { try FileManager.default.removeItem(at: url.appending(path: name)) }
            Log.storage.info("Kept \(backups.count - old.count) backups, deleted \(old.count)")
        } catch {
            Log.storage.error(
                "Old backups not deleted: \(String(describing: type(of: error)), privacy: .public)")
        }
    }
}
