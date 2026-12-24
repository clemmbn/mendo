// HistoryView.swift
// Purpose: finished and unfinished tasks grouped by day. Unchecking one puts it back on today's list.
import MendoCore
import SwiftUI

struct HistoryView: View {
    let model: AppModel

    /// Shared by an entry's text and its checkbox, which is centered on it.
    private static let fontSize: CGFloat = 13

    var body: some View {
        if model.session.history.isEmpty {
            Text("Finished tasks will appear here.")
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
        } else {
            FittingScrollView(maxHeight: model.maxListHeight) {
                // Lazy because history grows forever and only the visible part needs drawing.
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(model.session.historyByDay) { section($0) }
                }
                .padding(.bottom, 12)
            }
        }
    }

    /// One day's title and entries.
    /// - Parameter day: the group to show.
    private func section(_ day: HistoryDay) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title(for: day.day))
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .padding(.top, 10)
                .padding(.bottom, 2)
            ForEach(day.entries) { entry in
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Checkbox(mark: entry.state == .finished ? .finished : .unfinished) {
                        model.restore(entry.id)
                    }
                    .centeredOnFirstLine(fontSize: Self.fontSize)
                    Text(entry.text)
                        .font(.system(size: Self.fontSize))
                        .strikethrough()
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.vertical, 3)
                .contentShape(Rectangle())
                .contextMenu {
                    Button("Delete", role: .destructive) { model.deleteFromHistory(entry.id) }
                }
            }
        }
        .padding(.horizontal, 14)
    }

    /// "Today", "Yesterday" or the date.
    /// - Parameter day: the workday to name.
    private func title(for day: Workday) -> String {
        let today = model.session.currentDay
        if day == today { return "Today" }
        if day == today.previous(calendar: .current) { return "Yesterday" }
        return day.noon(calendar: .current)?.formatted(date: .complete, time: .omitted) ?? day.id
    }
}
