// AppModel.swift
// Purpose: the state shown by every view, and the only place that changes and saves tasks.
// Constraint: windows and timers live elsewhere (AppDelegate), so this file has no AppKit code.
import Foundation
import MendoCore
import Observation

@MainActor
@Observable
final class AppModel {
    /// What the main window shows.
    enum Page { case today, history, timer }

    private(set) var session: Session
    private(set) var pendingTicks = PendingTicks()
    /// The timer of the current task, whichever that is. Nil when none is active. Not saved: it
    /// ends when Mendo quits.
    private(set) var timer: FocusTimer?
    /// Error shown at the bottom of the window until dismissed.
    var message: String?

    // Interface state shared between the window and its views.
    var isWindowOpen = false
    private(set) var page = Page.today
    var draft = ""
    var editDraft = ""
    private(set) var editingID: UUID?
    /// The last task deleted by emptying its text. Its row stays visible while it fades out, and
    /// would show the old text again without this.
    private(set) var emptiedID: UUID?
    /// Increases each time the input field should take the keyboard focus.
    private(set) var focusRequest = 0
    /// Set when the window opens, from the size of its screen.
    var maxListHeight: CGFloat = 400

    /// Nil when the task file could be neither read nor set aside: saving would destroy it.
    @ObservationIgnored private let store: TaskStore?
    /// Copies of the tasks in the folder chosen in Settings.
    let backups: BackupController

    /// Loads the saved tasks and starts a new day if needed.
    /// - Parameters:
    ///   - store: where tasks are saved.
    ///   - backups: receives a copy of every saved change.
    init(store: TaskStore, backups: BackupController) {
        self.backups = backups
        let now = Date()
        let today = Workday(containing: now, calendar: .current)
        do {
            let loaded = try store.load(today: today, now: now)
            self.store = store
            session = loaded.session
            // The list starts empty although today may already have a good backup.
            if loaded.isNew { backups.keep(today) }
            if let copy = loaded.unreadableCopy {
                message =
                    "Your tasks could not be read. A copy was kept as \(copy.lastPathComponent)."
            }
        } catch {
            Log.storage.error(
                "Saving disabled: \(error.localizedDescription, privacy: .public)")
            self.store = nil
            session = Session(currentDay: today)
            message = "Your tasks could not be read. Changes will not be saved."
        }
        startNewDayIfNeeded()
    }

    /// Open tasks, without those ticked during the last second.
    var openCount: Int { session.tasks.count - pendingTicks.count }

    /// The first task that is not already ticked.
    var currentTask: TaskItem? { session.tasks.first { !pendingTicks.contains($0.id) } }

    /// Whether a task is ticked, including one that has already moved to history. A bubble can still
    /// show such a task.
    /// - Parameter id: the task to check.
    func isTicked(_ id: UUID) -> Bool {
        pendingTicks.contains(id) || !session.tasks.contains { $0.id == id }
    }

    // MARK: Today's list

    /// Adds the typed task and clears the field. Blank text is ignored.
    func addDraft() {
        // Just after 4:00 am the periodic check may not have run yet: without this, the new task
        // would be archived with yesterday's.
        startNewDayIfNeeded()
        guard let id = session.add(draft, now: Date()) else { return }
        draft = ""
        Log.tasks.info("Added \(id, privacy: .public)")
        save()
    }

    /// Ticks a task, or undoes the tick. The reminder bubble can still show a task that has already
    /// moved to history, in which case undoing brings it back to the list.
    /// - Parameter id: the clicked task.
    func toggleTick(_ id: UUID) {
        commitEdit()
        guard session.tasks.contains(where: { $0.id == id }) else {
            restore(id)
            return
        }
        guard pendingTicks.toggle(id, now: Date()) else {
            Log.tasks.info("Tick cancelled \(id, privacy: .public)")
            return
        }
        Log.tasks.info("Ticked \(id, privacy: .public)")
        Task {
            // The small margin makes sure the deadline has passed when the task wakes up.
            try? await Task.sleep(for: .seconds(PendingTicks.delay + 0.05))
            finishTicked(now: Date())
        }
    }

    /// Moves ticked tasks to history.
    /// - Parameter now: tasks due by then are moved. Pass `.distantFuture` to move them all.
    func finishTicked(now: Date) {
        let due = pendingTicks.takeDue(now: now)
        guard !due.isEmpty else { return }
        // A ticked task can still be edited during its last second. Save that text before it leaves.
        if let editingID, due.contains(editingID) {
            commitEdit()
            // Its field is about to disappear, so the keyboard needs somewhere to go.
            requestInputFocus()
        }
        // Before the loop, while the current task is still at the top.
        if let current = session.currentTask, due.contains(current.id) { endTimerTask() }
        for id in due { session.finish(id) }
        Log.tasks.info("Finished \(due.count) tasks")
        save()
    }

    /// Deletes a task permanently.
    /// - Parameter id: the task to delete.
    func delete(_ id: UUID) {
        if editingID == id { cancelEdit() }
        pendingTicks.remove(id)
        if session.currentTask?.id == id { endTimerTask() }
        session.delete(id)
        Log.tasks.info("Deleted \(id, privacy: .public)")
        save()
    }

    /// Moves the dragged task. Not saved until `endMove`, to avoid a write per pointer movement.
    /// - Parameters:
    ///   - id: the dragged task.
    ///   - index: its new position.
    func move(_ id: UUID, to index: Int) { session.move(id, to: index) }

    /// Saves the order once the drag ends.
    func endMove() {
        Log.tasks.info("Reordered")
        save()
    }

    // MARK: Editing

    /// Starts editing a task, after saving any other edit in progress.
    /// - Parameter task: the clicked task.
    func beginEdit(_ task: TaskItem) {
        guard editingID != task.id else { return }
        commitEdit()
        editDraft = task.text
        editingID = task.id
    }

    /// Saves the edit in progress, if any. Blank text deletes the task.
    func commitEdit() {
        guard let id = editingID else { return }
        editingID = nil
        guard Session.cleaned(editDraft) != nil else {
            emptiedID = id
            delete(id)
            return
        }
        session.edit(id, text: editDraft)
        Log.tasks.info("Edited \(id, privacy: .public)")
        save()
    }

    /// Moves the text cursor up: from the input field to the last task, or to the task above.
    /// - Returns: false if there is no task above.
    @discardableResult
    func editAbove() -> Bool {
        guard let task = session.task(above: editingID) else { return false }
        beginEdit(task)
        return true
    }

    /// Moves the text cursor down: to the task below, or from the last task to the input field.
    func editBelow() {
        guard let editingID else { return }
        if let task = session.task(below: editingID) {
            beginEdit(task)
            return
        }
        commitEdit()
        requestInputFocus()
    }

    /// Deletes the edited task if its text is already empty, then moves to its neighbour.
    /// - Returns: false if there is still text, so the key press deletes a character as usual.
    func deleteEmptiedTask() -> Bool {
        guard editingID != nil, editDraft.isEmpty else { return false }
        // Moving away saves the edit, and saving blank text deletes the task.
        if !editAbove() { editBelow() }
        return true
    }

    /// Drops the edit in progress and returns to the input field.
    func cancelEdit() {
        editingID = nil
        requestInputFocus()
    }

    /// Moves the keyboard focus to the input field.
    func requestInputFocus() { focusRequest += 1 }

    /// Changes what the window shows.
    /// - Parameter page: the new content.
    func show(_ page: Page) {
        commitEdit()
        self.page = page
        if page != .history { requestInputFocus() }
    }

    // MARK: Timer

    /// Starts a timer for the current task. Does nothing without a task.
    /// - Parameters:
    ///   - minutes: length of the focus period.
    ///   - breakMinutes: length of the breaks, or nil for none.
    func startTimer(minutes: Int, breakMinutes: Int?) {
        guard currentTask != nil else { return }
        timer = FocusTimer(focusMinutes: minutes, breakMinutes: breakMinutes, now: Date())
        Log.timer.info("Started: \(minutes) minutes, breaks: \(breakMinutes ?? 0)")
    }

    /// Stops the timer and any break, whatever its state.
    func stopTimer() {
        guard timer != nil else { return }
        timer = nil
        Log.timer.info("Stopped")
    }

    /// Pauses or resumes the timer.
    func toggleTimerPause() {
        timer?.togglePause(now: Date())
        logTimer("Pause toggled")
    }

    /// Adds time once the timer has ended.
    /// - Parameter minutes: the extra time.
    func extendTimer(minutes: Int) {
        timer?.extend(minutes: minutes, now: Date())
        logTimer("Extended by \(minutes) minutes")
    }

    /// Starts the break offered at the end of a focus period.
    func startBreak() {
        timer?.startBreak(now: Date())
        logTimer("Break started")
    }

    /// Starts another full focus period for the current task.
    func restartFocus() {
        guard currentTask != nil else { return }
        timer?.startFocus(now: Date())
        logTimer("Focus started again")
    }

    /// Ends the countdown if it has reached zero. Called every second while it runs.
    /// - Returns: true if time is up since this call.
    func finishTimerIfDue() -> Bool {
        // Checked first: any change to `timer`, even to the same value, would update every view.
        guard let end = timer?.end, end <= Date() else { return false }
        timer?.finishIfDue(now: Date())
        logTimer("Time is up")
        return true
    }

    /// Stops the timer because the current task was finished or deleted, unless a break is due.
    private func endTimerTask() {
        guard var timer else { return }
        guard timer.taskEnded() else {
            stopTimer()
            // The view would otherwise offer to start a timer for a task the user did not pick.
            if page == .timer { page = .today }
            return
        }
        self.timer = timer
        logTimer("Task ended, break kept")
    }

    /// Logs what happened to the timer, with its new state.
    /// - Parameter event: what happened. Must not contain task text.
    private func logTimer(_ event: String) {
        let status = timer?.status.rawValue ?? "none"
        Log.timer.info("\(event, privacy: .public), now \(status, privacy: .public)")
    }

    // MARK: History

    /// Puts a history entry back at the bottom of today's list.
    /// - Parameter id: the unchecked entry.
    func restore(_ id: UUID) {
        // Same reason as in `addDraft`.
        startNewDayIfNeeded()
        session.restore(id)
        Log.tasks.info("Restored \(id, privacy: .public)")
        save()
    }

    /// Deletes a history entry permanently.
    /// - Parameter id: the entry to delete.
    func deleteFromHistory(_ id: UUID) {
        session.deleteFromHistory(id)
        Log.tasks.info("Deleted from history \(id, privacy: .public)")
        save()
    }

    // MARK: Day change and saving

    /// Archives the remaining tasks if a new workday has started.
    func startNewDayIfNeeded() {
        let today = Workday(containing: Date(), calendar: .current)
        guard today > session.currentDay else { return }
        // Settle ticks and edits first, so they count for the day that just ended.
        finishTicked(now: .distantFuture)
        commitEdit()
        // Its task is about to leave the list, and an unanswered break belongs to yesterday.
        stopTimer()
        let unfinished = session.tasks.count
        session.rollOver(to: today)
        Log.app.info("New day \(today.id, privacy: .public), \(unfinished) tasks unfinished")
        save()
    }

    /// Settles everything in progress. Called when the window closes and when the app quits.
    func settle() {
        finishTicked(now: .distantFuture)
        commitEdit()
    }

    /// Changes the backup folder and makes a first backup there at once, so that a folder that
    /// does not work shows immediately in Settings.
    /// - Parameter folder: the new folder, or nil to turn backups off.
    func backUp(to folder: URL?) {
        backups.use(folder)
        backUp()
    }

    /// Backs up the session, unless the task file could not be read: the list is then empty, and
    /// must not replace a good backup.
    private func backUp() {
        guard store != nil else { return }
        backups.save(session)
    }

    /// Saves the session. On failure the change stays in memory and the next save retries it.
    private func save() {
        guard let store else { return }
        // Independent of the result below: if the task file cannot be written, a backup helps more.
        backUp()
        do {
            try store.save(session)
            if message == Self.saveFailed { message = nil }
        } catch {
            Log.storage.error("Save failed: \(error.localizedDescription, privacy: .public)")
            message = Self.saveFailed
        }
    }

    private static let saveFailed = "Your last change could not be saved. Mendo will try again."
}
