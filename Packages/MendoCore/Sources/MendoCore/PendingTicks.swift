// PendingTicks.swift
// Purpose: the one-second delay between ticking a task and moving it to history,
// during which a second click cancels the tick.
// Constraint: holds no timer. The app calls `takeDue` when the delay has passed.
import Foundation

/// Ticked tasks that are still on the list.
public struct PendingTicks: Equatable, Sendable {
    /// How long a ticked task stays on the list, in seconds.
    public static let delay: TimeInterval = 1

    private var deadlines: [UUID: Date] = [:]

    public init() {}

    /// Whether a task is ticked and waiting.
    /// - Parameter id: the task to check.
    public func contains(_ id: UUID) -> Bool { deadlines[id] != nil }

    /// Number of ticked tasks still on the list.
    public var count: Int { deadlines.count }

    /// Ticks a task, or cancels its tick if it is already waiting.
    /// - Parameters:
    ///   - id: the clicked task.
    ///   - now: time of the click.
    /// - Returns: true if the task is now ticked.
    public mutating func toggle(_ id: UUID, now: Date) -> Bool {
        guard deadlines.removeValue(forKey: id) == nil else { return false }
        deadlines[id] = now.addingTimeInterval(Self.delay)
        return true
    }

    /// Forgets a task, for example because it was deleted.
    /// - Parameter id: the task to forget.
    public mutating func remove(_ id: UUID) { deadlines[id] = nil }

    /// Removes and returns the tasks whose delay has passed, oldest tick first.
    /// - Parameter now: the current time. Pass `.distantFuture` to take them all.
    public mutating func takeDue(now: Date) -> [UUID] {
        let due = deadlines.filter { $0.value <= now }.sorted { $0.value < $1.value }.map(\.key)
        for id in due { deadlines[id] = nil }
        return due
    }
}
