// BubbleView.swift
// Purpose: the reminder bubble's content: the current task, its checkbox and a close button.
import MendoCore
import SwiftUI

struct BubbleView: View {
    let model: AppModel
    /// Fixed when the bubble appears, so ticking it does not switch to the next task.
    let task: TaskItem
    let onOpen: () -> Void
    let onDismiss: () -> Void
    let onHover: (Bool) -> Void

    /// Shared by the text and the checkbox, which is centered on it.
    private static let fontSize: CGFloat = 17

    private var isTicked: Bool {
        // Once the delay has passed the task is off the list, but the bubble is still there.
        model.pendingTicks.contains(task.id) || !model.session.tasks.contains { $0.id == task.id }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            header
            HStack(alignment: .firstTextBaseline, spacing: 8) {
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
        .padding(.leading, 14)
        .padding(.trailing, 12)
        .padding(.top, 10)
        .padding(.bottom, 16)
        .frame(width: 380)
        .contentShape(Rectangle())
        .onTapGesture(perform: onOpen)
        .onHover(perform: onHover)
        .background { PanelBackground() }
        .fixedSize(horizontal: false, vertical: true)
    }

    /// Says what the bubble is about, with a button to close it before its time.
    private var header: some View {
        HStack {
            Text("Current task")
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
