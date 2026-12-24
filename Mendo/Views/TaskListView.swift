// TaskListView.swift
// Purpose: today's tasks with drag-to-reorder, and the field that adds new ones.
import MendoCore
import SwiftUI

struct TaskListView: View {
    @Bindable var model: AppModel
    /// Row frames in the "list" coordinate space, used to find where a dragged row belongs.
    @State private var rowFrames: [UUID: CGRect] = [:]
    @FocusState private var isInputFocused: Bool

    /// Shared by the input field and its plus sign, which is centered on it.
    private static let inputFontSize: CGFloat = 13

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if !model.session.tasks.isEmpty {
                FittingScrollView(maxHeight: model.maxListHeight) { rows }
            }
            input
        }
        .onAppear { isInputFocused = true }
        .onChange(of: model.focusRequest) { isInputFocused = true }
    }

    private var rows: some View {
        ScrollViewReader { scroll in
            VStack(alignment: .leading, spacing: 0) {
                ForEach(items) { item in
                    Group {
                        switch item {
                        case .task(let task): row(task)
                        case .divider: divider
                        }
                    }
                    // Faster than the rows' movement, so a leaving task is gone before the next
                    // one takes its place.
                    .transition(.opacity.animation(.easeOut(duration: 0.15)))
                }
            }
            .coordinateSpace(.named("list"))
            .animation(Motion.list, value: model.session.tasks.map(\.id))
            // The arrow keys can reach a task that is scrolled out of sight.
            .onChange(of: model.editingID) { _, id in if let id { scroll.scrollTo(id.uuidString) } }
        }
    }

    /// What the list shows, from top to bottom.
    private enum Item: Identifiable {
        case task(TaskItem)
        case divider

        var id: String {
            switch self {
            case .task(let task): task.id.uuidString
            case .divider: "divider"
            }
        }
    }

    /// The tasks, with a divider under the current one when others follow. The divider is an item
    /// of its own so that it stays in place while tasks move past it.
    private var items: [Item] {
        var items = model.session.tasks.map(Item.task)
        if items.count > 1 { items.insert(.divider, at: 1) }
        return items
    }

    /// One task, measured for dragging.
    /// - Parameter task: the task to show.
    private func row(_ task: TaskItem) -> some View {
        TaskRow(
            model: model, task: task, isCurrent: task.id == model.session.currentTask?.id,
            onDrag: { drag(task.id, pointerY: $0) },
            onDragEnd: { model.endMove() }
        )
        .onGeometryChange(for: CGRect.self) {
            $0.frame(in: .named("list"))
        } action: {
            rowFrames[task.id] = $0
        }
    }

    private var divider: some View {
        Divider()
            .padding(.vertical, 6)
            // Starts at the checkboxes and ends at the window's margin.
            .padding(.leading, 25)
            .padding(.trailing, 14)
    }

    private var input: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Image(systemName: "plus")
                .foregroundStyle(.secondary)
                .frame(width: 22)
                // Stays on the first line when long text wraps.
                .centeredOnFirstLine(fontSize: Self.inputFontSize)
            // Vertical: long text wraps and the field grows, so its start stays visible.
            TextField("Add a task", text: $model.draft, axis: .vertical)
                .textFieldStyle(.plain)
                .focused($isInputFocused)
                .onArrowsLeavingText(up: { model.editAbove() }, down: { false })
                .onChange(of: isInputFocused) { _, isFocused in if isFocused { moveCaretToEnd() } }
                // Handled here because Return could insert a line break in a multi-line field.
                .onKeyPress(.return) {
                    model.addDraft()
                    model.requestInputFocus()
                    return .handled
                }
        }
        .font(.system(size: Self.inputFontSize))
        // Lines the plus sign up with the checkboxes, after the space kept for the drag handle.
        .padding(.leading, 22)
        .padding(.trailing, 12)
        .padding(.bottom, 12)
    }

    /// Moves the dragged row when the pointer reaches another position.
    /// - Parameters:
    ///   - id: the dragged task.
    ///   - pointerY: the pointer's vertical position in the list.
    private func drag(_ id: UUID, pointerY: CGFloat) {
        let ids = model.session.tasks.map(\.id)
        let frames = ids.compactMap { rowFrames[$0] }
        // A row that was just added may not have been measured yet.
        guard let index = ids.firstIndex(of: id), frames.count == ids.count else { return }
        let target = ReorderRule.target(from: index, pointerY: pointerY, frames: frames)
        if target != index { model.move(id, to: target) }
    }
}

/// Scroll view that is as tall as its content, up to a limit.
struct FittingScrollView<Content: View>: View {
    let maxHeight: CGFloat
    @ViewBuilder let content: Content
    @State private var contentHeight: CGFloat = 0

    var body: some View {
        ScrollView {
            content.onGeometryChange(for: CGFloat.self) {
                $0.size.height
            } action: { height in
                // The window follows this height, so it shrinks and grows along with the rows.
                // The first measure is not a change: the window must open at its final size.
                withAnimation(contentHeight == 0 ? nil : Motion.list) { contentHeight = height }
            }
        }
        .scrollBounceBehavior(.basedOnSize)
        // While the height is animating, the content is briefly taller than its frame. A scroll bar
        // would flash and take some width, which wraps long tasks differently for an instant.
        .scrollIndicators(contentHeight > maxHeight ? .automatic : .never)
        .frame(height: min(contentHeight, maxHeight))
    }
}
