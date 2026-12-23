// InteractionRuleTests.swift
// Purpose: check the tick delay and the drag-to-reorder rule.
import Foundation
import Testing

@testable import MendoCore

@Suite struct PendingTicksTests {
    let id = UUID()
    let now = date(2026, 12, 23, 12)

    // Mutating calls are made outside #expect, because the macro only accepts non-mutating ones.
    @Test func becomesDueAfterTheDelay() {
        var ticks = PendingTicks()
        let isTicked = ticks.toggle(id, now: now)
        let early = ticks.takeDue(now: now.addingTimeInterval(0.9))
        #expect(isTicked)
        #expect(early.isEmpty)
        #expect(ticks.contains(id))
        let due = ticks.takeDue(now: now.addingTimeInterval(1))
        #expect(due == [id])
        #expect(ticks.count == 0)
    }

    @Test func secondClickCancels() {
        var ticks = PendingTicks()
        _ = ticks.toggle(id, now: now)
        let isTicked = ticks.toggle(id, now: now.addingTimeInterval(0.5))
        #expect(!isTicked)
        #expect(ticks.count == 0)
    }

    @Test func tickingAgainAfterCancellingRestartsTheDelay() {
        var ticks = PendingTicks()
        _ = ticks.toggle(id, now: now)
        _ = ticks.toggle(id, now: now.addingTimeInterval(0.4))
        _ = ticks.toggle(id, now: now.addingTimeInterval(0.8))
        let due = ticks.takeDue(now: now.addingTimeInterval(1))
        #expect(due.isEmpty)
    }
}

@Suite struct ReorderRuleTests {
    /// Three rows: 30, 90 and 30 points tall.
    let frames = [
        CGRect(x: 0, y: 0, width: 300, height: 30),
        CGRect(x: 0, y: 30, width: 300, height: 90),
        CGRect(x: 0, y: 120, width: 300, height: 30),
    ]

    @Test func waitsUntilThePointerFitsTheNewPosition() {
        #expect(ReorderRule.target(from: 0, pointerY: 60, frames: frames) == 0)
        #expect(ReorderRule.target(from: 0, pointerY: 91, frames: frames) == 1)
    }

    @Test func reachesBothEnds() {
        #expect(ReorderRule.target(from: 0, pointerY: 500, frames: frames) == 2)
        #expect(ReorderRule.target(from: 2, pointerY: -50, frames: frames) == 0)
    }

    @Test func staysPutInsideItsOwnRow() {
        #expect(ReorderRule.target(from: 1, pointerY: 75, frames: frames) == 1)
    }
    @Test func tallRowDoesNotSwapBack() {
        #expect(ReorderRule.target(from: 1, pointerY: 125, frames: frames) == 2)
        // The same pointer position after the swap: the tall row is now last.
        let swapped = [
            frames[0],
            CGRect(x: 0, y: 30, width: 300, height: 30),
            CGRect(x: 0, y: 60, width: 300, height: 90),
        ]
        #expect(ReorderRule.target(from: 2, pointerY: 125, frames: swapped) == 2)
    }
}
