// TaskStore.swift
// Purpose: load and save the session as one JSON file.
// Constraints: never overwrite a file that could not be read. Writes are atomic,
// so a crash cannot leave a half-written file.
import Foundation

public struct TaskStore: Sendable {
    /// A loaded session.
    public struct Loaded: Sendable {
        public let session: Session
        /// Where the previous file was moved if it could not be read.
        public let unreadableCopy: URL?
    }

    public let fileURL: URL

    /// - Parameter fileURL: the JSON file. Its folder is created on the first save.
    public init(fileURL: URL) {
        self.fileURL = fileURL
    }

    /// The file used by the app: ~/Library/Application Support/Mendo/tasks.json
    public static var standardFileURL: URL {
        URL.applicationSupportDirectory.appending(path: "Mendo/tasks.json")
    }

    /// Loads the session, or starts an empty one if there is no file yet.
    /// - Parameters:
    ///   - today: the workday given to a new session.
    ///   - now: used to name the copy of an unreadable file.
    /// - Returns: the session, plus the copy's location if the file was unreadable.
    /// - Throws: if an unreadable file cannot be moved. The caller must then not save.
    public func load(today: Workday, now: Date) throws -> Loaded {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            Log.storage.info("No task file yet, starting empty")
            return Loaded(session: Session(currentDay: today), unreadableCopy: nil)
        }
        do {
            let session = try JSONDecoder().decode(Session.self, from: Data(contentsOf: fileURL))
            Log.storage.info(
                "Loaded \(session.tasks.count) tasks, \(session.history.count) history entries")
            return Loaded(session: session, unreadableCopy: nil)
        } catch {
            // Log only the error type: a decoding error's description can quote file content.
            Log.storage.error(
                "Task file unreadable: \(String(describing: type(of: error)), privacy: .public)")
            let copy = fileURL.deletingLastPathComponent()
                .appending(path: "tasks-unreadable-\(Int(now.timeIntervalSince1970)).json")
            try FileManager.default.moveItem(at: fileURL, to: copy)
            return Loaded(session: Session(currentDay: today), unreadableCopy: copy)
        }
    }

    /// Saves the session, replacing the file atomically.
    /// - Parameter session: what to save.
    /// - Throws: file system or encoding errors.
    public func save(_ session: Session) throws {
        try FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(session).write(to: fileURL, options: .atomic)
        Log.storage.debug(
            "Saved \(session.tasks.count) tasks, \(session.history.count) history entries")
    }
}
