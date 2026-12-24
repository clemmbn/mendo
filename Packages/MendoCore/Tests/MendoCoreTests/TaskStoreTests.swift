// TaskStoreTests.swift
// Purpose: check saving, loading, and that unreadable files are kept.
import Foundation
import Testing

@testable import MendoCore

@Suite struct TaskStoreTests {
    let today = Workday(containing: date(2026, 12, 23, 12), calendar: paris)
    let now = date(2026, 12, 23, 12)
    /// A fresh folder per test, so tests cannot affect each other.
    let store = TaskStore(
        fileURL: URL.temporaryDirectory.appending(path: "mendo-\(UUID())/tasks.json"))

    @Test func startsEmptyWithoutAFile() throws {
        let loaded = try store.load(today: today, now: now)
        #expect(loaded.session == Session(currentDay: today))
        #expect(loaded.unreadableCopy == nil)
        #expect(loaded.isNew)
    }

    @Test func savesAndReloads() throws {
        var session = Session(currentDay: today)
        session.add("A", now: now)
        session.add("B", now: now)
        session.finish(session.tasks[0].id)
        try store.save(session)
        let loaded = try store.load(today: today, now: now)
        #expect(loaded.session == session)
        #expect(!loaded.isNew)
    }

    @Test func keepsACopyOfAnUnreadableFile() throws {
        try store.save(Session(currentDay: today))
        try Data("not json".utf8).write(to: store.fileURL)
        let loaded = try store.load(today: today, now: now)
        #expect(loaded.session.tasks.isEmpty)
        #expect(loaded.isNew)
        let copy = try #require(loaded.unreadableCopy)
        #expect(try String(contentsOf: copy, encoding: .utf8) == "not json")
        #expect(!FileManager.default.fileExists(atPath: store.fileURL.path))
    }
}
