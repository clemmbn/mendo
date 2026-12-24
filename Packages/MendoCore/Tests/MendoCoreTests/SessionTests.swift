// SessionTests.swift
// Purpose: check every rule that changes the list or the history.
import Foundation
import Testing

@testable import MendoCore

@Suite struct SessionTests {
    let monday = Workday(containing: date(2026, 12, 21, 12), calendar: paris)
    let friday = Workday(containing: date(2026, 12, 25, 12), calendar: paris)
    let now = date(2026, 12, 21, 12)

    /// A Monday session with the given tasks.
    func session(_ texts: String...) -> Session {
        var session = Session(currentDay: monday)
        for text in texts { session.add(text, now: now) }
        return session
    }

    @Test func addsAtTheBottomAndIgnoresBlankText() {
        var session = session("A", "B")
        // Mutating calls are made outside #expect, which only accepts non-mutating ones.
        let blank = session.add("  \n ", now: now)
        #expect(blank == nil)
        #expect(session.tasks.map(\.text) == ["A", "B"])
        #expect(session.currentTask?.text == "A")
    }

    @Test func joinsPastedLines() {
        #expect(session("one\r\n two \n").tasks.map(\.text) == ["one two"])
    }

    @Test func editsAndDeletesWhenBlank() {
        var session = session("A", "B")
        let id = session.tasks[0].id
        session.edit(id, text: "A2")
        #expect(session.tasks.map(\.text) == ["A2", "B"])
        session.edit(id, text: " ")
        #expect(session.tasks.map(\.text) == ["B"])
        // Deleted on purpose, so it must not look like finished or unfinished work.
        #expect(session.history.isEmpty)
    }

    @Test func findsTheTasksAboveAndBelow() {
        let session = session("A", "B")
        let (a, b) = (session.tasks[0].id, session.tasks[1].id)
        #expect(session.task(above: b)?.text == "A")
        #expect(session.task(above: a) == nil)
        #expect(session.task(below: a)?.text == "B")
        #expect(session.task(below: b) == nil)
        // No id stands for the input field, which sits below the last task.
        #expect(session.task(above: nil)?.text == "B")
    }

    @Test func movesInBothDirectionsAndClamps() {
        var session = session("A", "B", "C")
        let id = session.tasks[0].id
        session.move(id, to: 1)
        #expect(session.tasks.map(\.text) == ["B", "A", "C"])
        session.move(id, to: 99)
        #expect(session.tasks.map(\.text) == ["B", "C", "A"])
        session.move(id, to: 0)
        #expect(session.currentTask?.text == "A")
    }

    @Test func finishingMovesToTodaysHistory() {
        var session = session("A", "B")
        session.finish(session.tasks[0].id)
        #expect(session.tasks.map(\.text) == ["B"])
        #expect(session.history.map(\.state) == [.finished])
        #expect(session.history.map(\.day) == [monday])
    }

    @Test func deletingLeavesNoHistory() {
        var session = session("A")
        session.delete(session.tasks[0].id)
        #expect(session.tasks.isEmpty && session.history.isEmpty)
    }

    @Test func rollOverArchivesUnderTheLastActiveDay() {
        var session = session("A", "B")
        let didChange = session.rollOver(to: friday)
        #expect(didChange)
        #expect(session.tasks.isEmpty)
        #expect(session.currentDay == friday)
        #expect(session.historyByDay.map(\.day) == [monday])
        #expect(session.historyByDay[0].entries.map(\.text) == ["A", "B"])
        #expect(session.history.allSatisfy { $0.state == .unfinished })
    }

    @Test func rollOverIgnoresTheSameDayAndThePast() {
        var session = session("A")
        let sameDay = session.rollOver(to: monday)
        let past = session.rollOver(to: monday.previous(calendar: paris)!)
        #expect(!sameDay && !past)
        #expect(session.tasks.count == 1)
    }

    @Test func restoringMovesTheEntryToTheBottomOfToday() {
        var session = session("Old")
        session.rollOver(to: friday)
        session.add("New", now: now)
        session.restore(session.history[0].id)
        #expect(session.tasks.map(\.text) == ["New", "Old"])
        #expect(session.history.isEmpty)
    }

    @Test func groupsHistoryNewestFirst() {
        var session = session("A", "B")
        for id in session.tasks.map(\.id) { session.finish(id) }
        session.rollOver(to: friday)
        session.add("C", now: now)
        session.finish(session.tasks[0].id)
        #expect(session.historyByDay.map(\.day) == [friday, monday])
        #expect(session.historyByDay[1].entries.map(\.text) == ["B", "A"])
        session.deleteFromHistory(session.history[0].id)
        #expect(session.history.map(\.text) == ["B", "C"])
    }
}
