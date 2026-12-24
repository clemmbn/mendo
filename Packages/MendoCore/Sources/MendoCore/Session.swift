// Session.swift
// Purpose: today's tasks, the history, and every rule that changes them.
// Constraint: pure value type. The caller passes the day in and is responsible for saving.
import Foundation

/// A task on today's list.
public struct TaskItem: Codable, Identifiable, Equatable, Sendable {
    public let id: UUID
    public var text: String
    public let createdAt: Date
}

/// A task that left the list.
public struct HistoryEntry: Codable, Identifiable, Equatable, Sendable {
    /// Finished: ticked by the user. Unfinished: still on the list when its day ended.
    public enum State: String, Codable, Sendable { case finished, unfinished }

    public let id: UUID
    public let text: String
    public let createdAt: Date
    public let day: Workday
    public let state: State
}

/// History entries that share a day, ready for display.
public struct HistoryDay: Identifiable, Equatable, Sendable {
    public let day: Workday
    public let entries: [HistoryEntry]
    public var id: Workday { day }
}

/// Everything Mendo stores.
public struct Session: Codable, Equatable, Sendable {
    public private(set) var currentDay: Workday
    /// Open tasks in display order. The first one is the current task.
    public private(set) var tasks: [TaskItem] = []
    /// Oldest entry first.
    public private(set) var history: [HistoryEntry] = []

    /// Starts an empty session.
    /// - Parameter currentDay: the workday the list belongs to.
    public init(currentDay: Workday) {
        self.currentDay = currentDay
    }

    /// The task the user is working on: the top of the list.
    public var currentTask: TaskItem? { tasks.first }

    /// History grouped by day, newest day and newest entry first.
    public var historyByDay: [HistoryDay] {
        Dictionary(grouping: history, by: \.day)
            .map { HistoryDay(day: $0.key, entries: $0.value.reversed()) }
            .sorted { $0.day > $1.day }
    }

    /// Turns typed or pasted text into a single trimmed line.
    /// - Parameter text: raw input.
    /// - Returns: the clean text, or nil if nothing is left.
    public static func cleaned(_ text: String) -> String? {
        let line = text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        return line.isEmpty ? nil : line
    }

    /// Adds a task at the bottom.
    /// - Parameters:
    ///   - text: raw input. Blank text is ignored.
    ///   - now: creation date.
    /// - Returns: the new task's id, or nil if the text was blank.
    @discardableResult
    public mutating func add(_ text: String, now: Date) -> UUID? {
        guard let text = Self.cleaned(text) else { return nil }
        let task = TaskItem(id: UUID(), text: text, createdAt: now)
        tasks.append(task)
        return task.id
    }

    /// Replaces a task's text, or deletes the task if the text is blank. Unknown ids are ignored.
    /// - Parameters:
    ///   - id: the task to edit.
    ///   - text: raw input.
    public mutating func edit(_ id: UUID, text: String) {
        guard let index = index(of: id) else { return }
        guard let text = Self.cleaned(text) else {
            tasks.remove(at: index)
            return
        }
        tasks[index].text = text
    }

    /// The task just above another one.
    /// - Parameter id: the task to start from, or nil for the input field below the list.
    /// - Returns: nil at the top of the list or if the id is unknown.
    public func task(above id: UUID?) -> TaskItem? {
        guard let id else { return tasks.last }
        guard let index = index(of: id), index > 0 else { return nil }
        return tasks[index - 1]
    }

    /// The task just below another one.
    /// - Parameter id: the task to start from.
    /// - Returns: nil for the last task or if the id is unknown.
    public func task(below id: UUID) -> TaskItem? {
        guard let index = index(of: id), index + 1 < tasks.count else { return nil }
        return tasks[index + 1]
    }

    /// Moves a task to a new position.
    /// - Parameters:
    ///   - id: the task to move.
    ///   - target: its final index, clamped to the list.
    public mutating func move(_ id: UUID, to target: Int) {
        guard let index = index(of: id) else { return }
        let task = tasks.remove(at: index)
        tasks.insert(task, at: min(max(target, 0), tasks.count))
    }

    /// Moves a ticked task to today's history. Unknown ids are ignored.
    /// - Parameter id: the task to finish.
    public mutating func finish(_ id: UUID) {
        guard let index = index(of: id) else { return }
        archive(tasks.remove(at: index), as: .finished)
    }

    /// Permanently deletes an open task, without adding it to history.
    /// - Parameter id: the task to delete.
    public mutating func delete(_ id: UUID) {
        tasks.removeAll { $0.id == id }
    }

    /// Permanently deletes a history entry.
    /// - Parameter id: the entry to delete.
    public mutating func deleteFromHistory(_ id: UUID) {
        history.removeAll { $0.id == id }
    }

    /// Moves a history entry to the bottom of today's list.
    /// - Parameter id: the entry to restore.
    public mutating func restore(_ id: UUID) {
        guard let index = history.firstIndex(where: { $0.id == id }) else { return }
        let entry = history.remove(at: index)
        tasks.append(TaskItem(id: entry.id, text: entry.text, createdAt: entry.createdAt))
    }

    /// Starts a new day: the remaining tasks go to history as unfinished, under the old day.
    /// - Parameter day: the workday it is now.
    /// - Returns: true if the day changed.
    @discardableResult
    public mutating func rollOver(to day: Workday) -> Bool {
        // Only move forward: travelling west or correcting the clock must not clear the list.
        guard day > currentDay else { return false }
        // Reversed because each day's history is displayed newest entry first,
        // which brings the tasks back to the order they had on the list.
        for task in tasks.reversed() { archive(task, as: .unfinished) }
        tasks = []
        currentDay = day
        return true
    }

    /// Adds a task to the history of the current day.
    /// - Parameters:
    ///   - task: the task leaving the list.
    ///   - state: why it left.
    private mutating func archive(_ task: TaskItem, as state: HistoryEntry.State) {
        history.append(
            HistoryEntry(
                id: task.id, text: task.text, createdAt: task.createdAt, day: currentDay,
                state: state))
    }

    /// Position of an open task, or nil if it is not on the list.
    /// - Parameter id: the task to find.
    private func index(of id: UUID) -> Int? { tasks.firstIndex { $0.id == id } }
}
