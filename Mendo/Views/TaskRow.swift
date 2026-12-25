// TaskRow.swift
// Purpose: one task on today's list: drag handle, checkbox, text that a click makes editable, and
// the timer button on the current task.
import MendoCore
import SwiftUI

struct TaskRow: View {
    @Bindable var model: AppModel
    let task: TaskItem
    let isCurrent: Bool
    /// Pointer position while the handle is dragged, in the "list" coordinate space.
    let onDrag: (CGFloat) -> Void
    let onDragEnd: () -> Void

    @State private var isHovering = false
    @State private var isDragging = false
    @FocusState private var isEditFocused: Bool

    private var isTicked: Bool { model.pendingTicks.contains(task.id) }
    private var fontSize: CGFloat { isCurrent ? 16 : 13 }
    private var font: Font { .system(size: fontSize, weight: isCurrent ? .semibold : .regular) }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            handle
            Checkbox(mark: isTicked ? .finished : .open) { model.toggleTick(task.id) }
                .centeredOnFirstLine(fontSize: fontSize)
            text
            if isCurrent { timerButton }
        }
        .padding(.vertical, 3)
        .padding(.trailing, 12)
        .contentShape(Rectangle())
        .onHover { isHovering = $0 }
        .contextMenu { Button("Delete", role: .destructive) { model.delete(task.id) } }
    }

    /// Opens the timer. Shows the time left while one is active.
    private var timerButton: some View {
        Button {
            model.show(.timer)
        } label: {
            Group {
                if let timer = model.timer {
                    HStack(spacing: 3) {
                        // Without it, a break would look like time spent on this task.
                        if timer.isBreak { Image(systemName: "sun.max.fill").accessibilityLabel("Break") }
                        if timer.status == .paused {
                            Image(systemName: "pause.fill").accessibilityLabel("Paused")
                        }
                        CountdownText(timer: timer)
                    }
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Color(nsColor: .controlAccentColor))
                } else {
                    // Only here: over the time left, it would keep VoiceOver from reading the time.
                    Image(systemName: "timer").foregroundStyle(.secondary).accessibilityLabel("Timer")
                }
            }
            .frame(minWidth: 24, minHeight: 22)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .centeredOnFirstLine(fontSize: fontSize)
        .help("Timer")
    }

    /// Six-dot handle. Always takes its space, so hovering never shifts the text.
    private var handle: some View {
        VStack(spacing: 2.5) {
            ForEach(0..<3, id: \.self) { _ in
                HStack(spacing: 2.5) {
                    Circle().frame(width: 2.5, height: 2.5)
                    Circle().frame(width: 2.5, height: 2.5)
                }
            }
        }
        .foregroundStyle(.secondary)
        // Only the dots fade. An invisible view ignores the mouse, so the area around them must
        // stay visible to SwiftUI for a quick grab to work.
        .opacity(isHovering || isDragging ? 1 : 0)
        // The area starts at the window's edge. Centered in it, the dots would sit closer to the edge
        // than to the checkbox they belong to.
        .frame(width: 18, height: 18, alignment: .trailing)
        .contentShape(Rectangle())
        .centeredOnFirstLine(fontSize: fontSize)
        .gesture(
            DragGesture(minimumDistance: 2, coordinateSpace: .named("list"))
                .onChanged {
                    isDragging = true
                    onDrag($0.location.y)
                }
                .onEnded { _ in
                    isDragging = false
                    onDragEnd()
                }
        )
        .accessibilityLabel("Reorder")
    }

    /// The text to show when this row is not being edited. An emptied task stays blank while its row
    /// fades out. A space rather than nothing keeps the line's height, which the checkbox is
    /// aligned on.
    private var savedText: String { model.emptiedID == task.id ? " " : task.text }

    /// The text of this row's field. The model has one draft for the whole list, and a field stays
    /// on screen for a moment after editing has moved to another row. Bound directly to the draft,
    /// it would show the other task's text while fading out.
    private var editText: Binding<String> {
        Binding {
            model.editingID == task.id ? model.editDraft : savedText
        } set: { text in
            // A field that is leaving must not change the other row's draft either.
            guard model.editingID == task.id else { return }
            model.editDraft = text
        }
    }

    /// The task's text, or a field in its place while editing.
    @ViewBuilder private var text: some View {
        if model.editingID == task.id {
            TextField("Task", text: editText, axis: .vertical)
                .textFieldStyle(.plain)
                .font(font)
                .focused($isEditFocused)
                // Deferred: the field is not in the window yet, so an immediate request is ignored
                // and typing would go to the "Add a task" field.
                .onAppear { Task { isEditFocused = true } }
                // Handled here because Return could insert a line break in a multi-line field.
                .onKeyPress(.return) {
                    model.commitEdit()
                    model.requestInputFocus()
                    return .handled
                }
                .onArrowsLeavingText(
                    up: { model.editAbove() },
                    down: {
                        model.editBelow()
                        return true
                    }
                )
                // Backspace in an emptied task removes it. Both codes, because macOS sends the
                // second one while SwiftUI's constant is the first.
                .onKeyPress(keys: [.delete, "\u{7F}"]) { _ in
                    model.deleteEmptiedTask() ? .handled : .ignored
                }
                .onChange(of: isEditFocused) { _, isFocused in
                    // Only this row's edit: another row may already have started its own.
                    if !isFocused, model.editingID == task.id { model.commitEdit() }
                }
                .transition(.identity)
        } else {
            TaskText(text: savedText, font: font, isTicked: isTicked)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .onTapGesture { model.beginEdit(task) }
                // Swapped at once. When a task is deleted, the list's animation would otherwise
                // fade the field and the text over each other, and they can wrap differently.
                .transition(.identity)
        }
    }
}
