// Workday.swift
// Purpose: the "day" Mendo groups tasks by. It runs from 4:00 am to 3:59 am local time,
// so a session that goes past midnight is not cut in half.
import Foundation

/// A day identified by its calendar date ("2026-12-23").
/// Stored as text rather than a Date so that travelling across time zones never renames past days.
public struct Workday: Codable, Hashable, Comparable, Sendable {
    /// Local hour at which a new day starts.
    public static let startHour = 4

    /// ISO date. Zero-padded, so comparing the text also compares the dates.
    public let id: String

    /// Finds the workday that contains a moment.
    /// - Parameters:
    ///   - date: the moment to place.
    ///   - calendar: supplies the time zone.
    public init(containing date: Date, calendar: Calendar) {
        // Compare the wall-clock hour instead of subtracting 4 hours: on daylight saving days,
        // subtracting a fixed duration would move the boundary to 3:00 or 5:00.
        let isBeforeStart = calendar.component(.hour, from: date) < Self.startHour
        let day =
            isBeforeStart
            ? calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: date)) ?? date
            : date
        self.init(calendarDate: day, calendar: calendar)
    }

    /// Builds the id from a date's year, month and day.
    /// - Parameters:
    ///   - calendarDate: any moment in the wanted calendar date.
    ///   - calendar: supplies the time zone.
    private init(calendarDate: Date, calendar: Calendar) {
        let parts = calendar.dateComponents([.year, .month, .day], from: calendarDate)
        id = String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    /// Noon on this date, for display and date arithmetic. Noon always exists, unlike midnight
    /// in some time zones on daylight saving days.
    /// - Parameter calendar: supplies the time zone.
    /// - Returns: the date, or nil if the stored id is malformed.
    public func noon(calendar: Calendar) -> Date? {
        let parts = id.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(
            from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12))
    }

    /// The workday before this one, or nil if the stored id is malformed.
    /// - Parameter calendar: supplies the time zone.
    public func previous(calendar: Calendar) -> Workday? {
        guard let noon = noon(calendar: calendar),
            let before = calendar.date(byAdding: .day, value: -1, to: noon)
        else { return nil }
        return Workday(calendarDate: before, calendar: calendar)
    }

    public static func < (left: Workday, right: Workday) -> Bool { left.id < right.id }
}
