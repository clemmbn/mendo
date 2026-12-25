// ReminderPolicyTests.swift
// Purpose: check when the bubble shows, and each reason for it to stay quiet.
import Foundation
import Testing

@testable import MendoCore

@Suite struct ReminderPolicyTests {
    static let start = date(2026, 12, 23, 12)

    /// A situation where the bubble is due and nothing prevents it.
    var due: ReminderPolicy.Context {
        .init(
            now: Self.start.addingTimeInterval(15 * 60), lastReset: Self.start, intervalMinutes: 15,
            pausedUntil: nil, isWindowOpen: false, isListEmpty: false, isScreenLocked: false,
            idleSeconds: 0, isSilencedByTimer: false)
    }

    @Test func showsOnceTheIntervalHasPassed() {
        #expect(ReminderPolicy.decide(due) == .show)
        var early = due
        early.now = Self.start.addingTimeInterval(15 * 60 - 1)
        #expect(ReminderPolicy.decide(early) == .notDue)
    }

    @Test func restartingTheIntervalDelaysTheNextOne() {
        var context = due
        context.lastReset = context.now
        #expect(ReminderPolicy.decide(context) == .notDue)
    }

    @Test func staysQuietForEachReason() {
        /// Changes one input and returns the decision.
        func decision(_ change: (inout ReminderPolicy.Context) -> Void) -> ReminderPolicy.Decision {
            var context = due
            change(&context)
            return ReminderPolicy.decide(context)
        }
        #expect(decision { $0.intervalMinutes = 0 } == .off)
        #expect(decision { $0.pausedUntil = .distantFuture } == .paused)
        #expect(decision { $0.isWindowOpen = true } == .windowOpen)
        #expect(decision { $0.isListEmpty = true } == .listEmpty)
        #expect(decision { $0.isScreenLocked = true } == .screenLocked)
        #expect(decision { $0.idleSeconds = 300 } == .away)
        #expect(decision { $0.isSilencedByTimer = true } == .timer)
    }

    @Test func reportsTheTimerEvenWhenNotDue() {
        // The app restarts the interval for as long as it gets this answer.
        var context = due
        context.lastReset = context.now
        context.isSilencedByTimer = true
        #expect(ReminderPolicy.decide(context) == .timer)
    }

    @Test func resumesWhenThePauseEnds() {
        var context = due
        context.pausedUntil = context.now
        #expect(ReminderPolicy.decide(context) == .show)
    }
}
