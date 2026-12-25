// UpdatePolicyTests.swift
// Purpose: check when a downloaded update installs, and each reason for it to wait.
import Testing

@testable import MendoCore

@Suite struct UpdatePolicyTests {
    /// A situation where nothing prevents the update.
    var idle: UpdatePolicy.Context {
        .init(
            isAutomatic: true, isWindowOpen: false, isSettingsOpen: false, hasTimer: false,
            areRemindersPaused: false, isReminderVisible: false, hasPendingTicks: false)
    }

    @Test func installsWhenMendoIsNotInUse() {
        #expect(UpdatePolicy.decide(idle) == .install)
    }

    @Test func waitsForEachReason() {
        /// Changes one input and returns the decision.
        func decision(_ change: (inout UpdatePolicy.Context) -> Void) -> UpdatePolicy.Decision {
            var context = idle
            change(&context)
            return UpdatePolicy.decide(context)
        }
        #expect(decision { $0.isAutomatic = false } == .turnedOff)
        #expect(decision { $0.isWindowOpen = true } == .windowOpen)
        #expect(decision { $0.isSettingsOpen = true } == .settingsOpen)
        #expect(decision { $0.hasTimer = true } == .timer)
        #expect(decision { $0.areRemindersPaused = true } == .remindersPaused)
        #expect(decision { $0.isReminderVisible = true } == .reminderVisible)
        #expect(decision { $0.hasPendingTicks = true } == .tickPending)
    }
}
