// BubbleView.swift
// Purpose: the reminder bubble's content: the current task, its checkbox, the time left if a timer is
// active, and a close button. Once the task is ticked, what comes next. Or, if the user hides task
// text, a general message instead of the task.
// Also holds the parts shared with the end-of-timer bubble.
import MendoCore
import SwiftUI

struct BubbleView: View {
    let model: AppModel
    /// Fixed when the bubble appears, so ticking it does not switch to the next task.
    let task: TaskItem
    /// Leaves out the task's text, for people who share their screen. Hiding the window from screen
    /// sharing instead (`NSWindow.sharingType`) is not reliable since macOS 15, so the text must not
    /// be drawn at all. Fixed when the bubble appears, so a change in Settings waits for the next one.
    let hidesText: Bool
    let onOpen: () -> Void
    let onDismiss: () -> Void
    let onHover: (Bool) -> Void
    /// Called when the task is ticked, or the tick undone.
    let onTick: (Bool) -> Void
    /// Reports the height the bubble must have, on every frame while it is changing: when the task is
    /// ticked, or the timer stops.
    let onHeightChange: (CGFloat) -> Void

    /// What is below the task. Its own type, so that any change from one to another is animated.
    private enum Detail { case none, next, timer }

    private var detail: Detail {
        // In place of the timer, which stops with its task. If the tick is undone in time, the timer
        // is still running and its row comes back.
        if model.isTicked(task.id), !hidesText { return .next }
        return model.timer == nil ? .none : .timer
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            BubbleHeader(title: hidesText ? "Reminder" : "Current task", onDismiss: onDismiss)
            if hidesText {
                // No checkbox: nobody should tick off a task they cannot read. A click on the
                // bubble still opens the list.
                BubbleTitle(text: "Time for your current task")
            } else {
                BubbleTask(model: model, task: task)
            }
            if detail == .next {
                // Comes down from the ticked task, while the bubble grows to make room.
                NextTaskLine(next: model.currentTask)
                    .transition(.opacity.combined(with: .offset(y: -6)))
            } else if let timer = model.timer {
                timerRow(timer).transition(.opacity)
            }
        }
        // On the stack, which stays: on the rows themselves, it would not animate their coming and going.
        .animation(Motion.list, value: detail)
        .bubbleLayout(onHeightChange: onHeightChange)
        .onTapGesture(perform: onOpen)
        .onHover(perform: onHover)
        .onChange(of: model.isTicked(task.id)) { _, isTicked in onTick(isTicked) }
    }

    /// The time left, next to a bar that fills up.
    /// - Parameter timer: the timer to show.
    private func timerRow(_ timer: FocusTimer) -> some View {
        HStack(spacing: 10) {
            TimerProgressBar(timer: timer)
            if timer.status == .paused { Image(systemName: "pause.fill").accessibilityLabel("Paused") }
            CountdownText(timer: timer)
        }
        .font(.system(size: 12, weight: .medium))
        .foregroundStyle(.secondary)
        // Under the task's text, or under the message when there is no checkbox.
        .padding(.leading, hidesText ? 3 : BubbleTask.textInset)
        .padding(.trailing, 6)
        .padding(.top, 4)
    }
}

/// Says what a bubble is about, with a button to close it.
struct BubbleHeader: View {
    let title: String
    let onDismiss: () -> Void

    var body: some View {
        HStack {
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
                // Lines up with the drawn checkbox, which has some clickable space around it.
                .padding(.leading, 3)
            Spacer()
            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.secondary)
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Dismiss")
            .accessibilityLabel("Dismiss")
        }
    }
}

/// A task and its checkbox, in a bubble.
struct BubbleTask: View {
    let model: AppModel
    let task: TaskItem

    /// Shared by the text and the checkbox, which is centered on it.
    static let fontSize: CGFloat = 17
    private static let spacing: CGFloat = 8
    /// Where the text starts: after the checkbox, 22 points wide, and the space next to it.
    static let textInset: CGFloat = 22 + spacing

    var body: some View {
        let isTicked = model.isTicked(task.id)
        HStack(alignment: .firstTextBaseline, spacing: Self.spacing) {
            Checkbox(mark: isTicked ? .finished : .open) { model.toggleTick(task.id) }
                .centeredOnFirstLine(fontSize: Self.fontSize)
            TaskText(
                text: task.text, font: .system(size: Self.fontSize, weight: .semibold),
                isTicked: isTicked
            )
            .lineLimit(3)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// What comes after a ticked task, in a bubble. Only text: a checkbox here would invite the user to
/// tick a task they have not started.
private struct NextTaskLine: View {
    /// The task that is now the current one, or nil if none is left.
    let next: TaskItem?

    var body: some View {
        text
            // Between the header and the task: it matters more than the first, but the task that was
            // just ticked stays the subject of the bubble.
            .font(.system(size: 15, weight: .medium))
            .lineLimit(1)
            .padding(.leading, BubbleTask.textInset)
    }

    /// The label is quieter than the task, which is what the user looks for.
    private var text: Text {
        guard let next else { return Text("All done") }
        return Text("Next: ").foregroundStyle(.secondary) + Text(next.text)
    }
}

/// A message in place of the task, in the same size.
struct BubbleTitle: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: BubbleTask.fontSize, weight: .semibold))
            // Lines up with the header.
            .padding(.leading, 3)
    }
}

extension View {
    /// Gives a bubble's content its margins, width and background, and makes the bubble follow its
    /// height smoothly.
    /// - Parameter onHeightChange: receives the height the bubble must have, on every frame while it
    ///   is changing.
    func bubbleLayout(onHeightChange: @escaping (CGFloat) -> Void) -> some View {
        modifier(BubbleLayout(onHeightChange: onHeightChange))
    }
}

/// See `bubbleLayout`. Works like the main window, see `MainView`.
private struct BubbleLayout: ViewModifier {
    let onHeightChange: (CGFloat) -> Void
    /// The content's height, animated when it changes. 0 until the first measure.
    @State private var height: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .padding(.leading, 14)
            .padding(.trailing, 12)
            .padding(.top, 10)
            .padding(.bottom, 16)
            .frame(width: 380)
            .fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGFloat.self) {
                $0.size.height
            } action: { newHeight in
                // The bubble already appears at its first height.
                withAnimation(height > 0 ? Motion.list : nil) { height = newHeight }
            }
            .modifier(HeightReporter(height: height, report: onHeightChange))
            // While growing, the content is taller than the bubble. It overflows at the bottom, so
            // that the task does not move.
            .frame(minHeight: 0, maxHeight: .infinity, alignment: .top)
            // Fills the bubble rather than the content, so its rounded corners follow the edge.
            .background { PanelBackground() }
            .contentShape(Rectangle())
    }
}
