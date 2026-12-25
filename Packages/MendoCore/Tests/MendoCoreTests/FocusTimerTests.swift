// FocusTimerTests.swift
// Purpose: check the timer's countdown, pause, breaks, extra time, and what the end of a task does.
import Foundation
import Testing

@testable import MendoCore

@Suite struct FocusTimerTests {
    static let start = date(2026, 12, 23, 12)

    /// A moment after the start.
    /// - Parameter minutes: how long after.
    func after(_ minutes: Double) -> Date { Self.start.addingTimeInterval(minutes * 60) }

    /// A 25 minute focus started at `start`.
    /// - Parameter breakMinutes: length of the breaks, or nil for none.
    func focus(breakMinutes: Int? = nil) -> FocusTimer {
        FocusTimer(focusMinutes: 25, breakMinutes: breakMinutes, now: Self.start)
    }

    /// The same focus, once its time is up.
    func finishedFocus(breakMinutes: Int? = nil) -> FocusTimer {
        var timer = focus(breakMinutes: breakMinutes)
        timer.finishIfDue(now: after(25))
        return timer
    }

    @Test func countsDown() {
        let timer = focus()
        #expect(timer.status == .focus)
        #expect(timer.remaining(at: after(0)) == 25 * 60)
        #expect(timer.remaining(at: after(10)) == 15 * 60)
        #expect(timer.remaining(at: after(30)) == 0)
        #expect(timer.progress(at: after(5)) == 0.2)
    }

    @Test func finishesOnceWhenTimeIsUp() {
        var timer = focus()
        let early = timer.finishIfDue(now: after(24.9))
        #expect(!early)
        let due = timer.finishIfDue(now: after(25))
        #expect(due)
        #expect(timer.status == .timeUp)
        #expect(timer.remaining(at: after(40)) == 0)
        let again = timer.finishIfDue(now: after(26))
        #expect(!again)
    }

    @Test func pauseHoldsTheRemainingTime() {
        var timer = focus()
        timer.togglePause(now: after(10))
        #expect(timer.status == .paused)
        let finished = timer.finishIfDue(now: after(60))
        #expect(!finished)
        #expect(timer.remaining(at: after(60)) == 15 * 60)
        timer.togglePause(now: after(60))
        #expect(timer.status == .focus)
        #expect(timer.remaining(at: after(65)) == 10 * 60)
    }

    @Test func pausingDoesNothingOnceTimeIsUp() {
        var timer = finishedFocus()
        timer.togglePause(now: after(26))
        #expect(timer.status == .timeUp)
    }

    @Test func extraTimeStartsFromNow() {
        var timer = finishedFocus()
        timer.extend(minutes: 5, now: after(30))
        #expect(timer.status == .focus)
        #expect(timer.remaining(at: after(30)) == 5 * 60)
        // The bar shows the extra time only, so it starts empty again.
        #expect(timer.progress(at: after(30)) == 0)
    }

    @Test func extraTimeKeepsTheFocusLengthForRestart() {
        var timer = finishedFocus()
        timer.extend(minutes: 5, now: after(30))
        timer.finishIfDue(now: after(35))
        timer.startFocus(now: after(40))
        #expect(timer.remaining(at: after(40)) == 25 * 60)
    }

    @Test func breakFollowsFocusOnlyWhenBreaksAreOn() {
        var without = finishedFocus()
        #expect(!without.offersBreak)
        without.startBreak(now: after(25))
        #expect(without.status == .timeUp)

        var with = finishedFocus(breakMinutes: 10)
        #expect(with.offersBreak)
        with.startBreak(now: after(26))
        #expect(with.status == .onBreak)
        #expect(with.remaining(at: after(26)) == 10 * 60)
    }

    @Test func breakIsNotOfferedBeforeTheEndOrAfterABreak() {
        #expect(!focus(breakMinutes: 5).offersBreak)
        var timer = finishedFocus(breakMinutes: 5)
        timer.startBreak(now: after(25))
        timer.finishIfDue(now: after(30))
        #expect(timer.status == .timeUp)
        #expect(!timer.offersBreak)
        timer.startFocus(now: after(31))
        #expect(timer.status == .focus)
        #expect(timer.remaining(at: after(31)) == 25 * 60)
    }

    @Test func remindersAreQuietDuringBreaksAndOnceTimeIsUp() {
        var timer = focus(breakMinutes: 5)
        #expect(!timer.silencesReminders)
        timer.finishIfDue(now: after(25))
        #expect(timer.silencesReminders)
        timer.startBreak(now: after(25))
        #expect(timer.silencesReminders)
        timer.togglePause(now: after(26))
        #expect(timer.silencesReminders)
    }

    @Test func endOfTheTaskStopsTheFocus() {
        var running = focus(breakMinutes: 5)
        let runningContinues = running.taskEnded()
        #expect(!runningContinues)
        var finished = finishedFocus()
        let finishedContinues = finished.taskEnded()
        #expect(!finishedContinues)
    }

    @Test func endOfTheTaskKeepsAnEarnedBreak() {
        var timer = finishedFocus(breakMinutes: 5)
        let offerContinues = timer.taskEnded()
        #expect(offerContinues)
        #expect(timer.isTaskDone)
        #expect(timer.offersBreak)
        timer.startBreak(now: after(26))
        let breakContinues = timer.taskEnded()
        #expect(breakContinues)
        timer.startFocus(now: after(31))
        #expect(!timer.isTaskDone)
    }

    @Test func clockRoundsUpToTheSecond() {
        #expect(FocusTimer.clock(25 * 60) == "25:00")
        #expect(FocusTimer.clock(59.2) == "1:00")
        #expect(FocusTimer.clock(9) == "0:09")
        // Dates are not exact: a tick aimed at 9 seconds can land a hair above.
        #expect(FocusTimer.clock(9.0000002) == "0:09")
        #expect(FocusTimer.clock(0) == "0:00")
        #expect(FocusTimer.clock(90 * 60) == "90:00")
    }

    @Test func readsTypedMinutes() {
        #expect(FocusTimer.minutes(from: "25") == 25)
        #expect(FocusTimer.minutes(from: " 5 ") == 5)
        #expect(FocusTimer.minutes(from: "180") == 180)
        for invalid in ["", "0", "181", "-5", "abc", "2.5"] {
            #expect(FocusTimer.minutes(from: invalid) == nil)
        }
    }
}
