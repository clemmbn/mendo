// BackupFolderTests.swift
// Purpose: check the daily backups, and that nothing else in the user's folder is touched.
import Foundation
import Testing

@testable import MendoCore

@Suite struct BackupFolderTests {
    let now = date(2026, 12, 23, 12)
    /// A fresh folder per test, so tests cannot affect each other.
    let folder: BackupFolder

    init() throws {
        folder = BackupFolder(url: URL.temporaryDirectory.appending(path: "mendo-\(UUID())"))
        try FileManager.default.createDirectory(
            at: folder.url, withIntermediateDirectories: true)
    }

    /// A session with one task, on a day of January 2027.
    private func session(day: Int, task: String = "A") -> Session {
        var session = Session(
            currentDay: Workday(containing: date(2027, 1, day, 12), calendar: paris))
        session.add(task, now: now)
        return session
    }

    private func names() throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: folder.url.path).sorted()
    }

    @Test func keepsOneFilePerDayWithTheLatestTasks() throws {
        try folder.save(session(day: 1))
        try folder.save(session(day: 1, task: "B"))
        try folder.save(session(day: 2))
        #expect(try names() == ["Mendo 2027-01-01.json", "Mendo 2027-01-02.json"])
        let first = try Data(contentsOf: folder.url.appending(path: "Mendo 2027-01-01.json"))
        #expect(try JSONDecoder().decode(Session.self, from: first).tasks.map(\.text) == ["B"])
    }

    @Test func aBackupCanReplaceTheTaskFile() throws {
        let saved = session(day: 1)
        let store = TaskStore(fileURL: try folder.save(saved))
        #expect(try store.load(today: saved.currentDay, now: now).session == saved)
    }

    @Test func deletesOnlyItsOwnOldestFiles() throws {
        let others = ["Mendo 2020-01-01 copy.json", "Mendo notes.json", "tasks.json"]
        for name in others {
            try Data().write(to: folder.url.appending(path: name))
        }
        for day in 1...31 { try folder.save(session(day: day)) }
        let left = try names()
        #expect(left.count == BackupFolder.keptDays + others.count)
        #expect(!left.contains("Mendo 2027-01-01.json"))
        #expect(left.contains("Mendo 2027-01-02.json"))
        #expect(Set(others).isSubset(of: left))
    }

    @Test func aKeptBackupIsNeverReplacedOrDeleted() throws {
        let good = session(day: 1)
        try folder.save(good)
        let kept = try #require(try folder.keep(good.currentDay, now: now))
        for day in 1...31 { try folder.save(session(day: day, task: "B")) }
        let data = try Data(contentsOf: kept)
        #expect(try JSONDecoder().decode(Session.self, from: data) == good)
    }

    @Test func keepsNothingWithoutABackup() throws {
        #expect(try folder.keep(session(day: 1).currentDay, now: now) == nil)
    }

    @Test func failsWithoutCreatingAMissingFolder() throws {
        try FileManager.default.removeItem(at: folder.url)
        #expect(throws: (any Error).self) { try folder.save(session(day: 1)) }
        #expect(!FileManager.default.fileExists(atPath: folder.url.path))
    }
}
