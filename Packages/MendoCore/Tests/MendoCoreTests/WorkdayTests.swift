// WorkdayTests.swift
// Purpose: check the 4:00 am boundary, including on daylight saving days.
import Foundation
import Testing

@testable import MendoCore

/// Paris calendar, so results do not depend on the machine running the tests.
let paris: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/Paris")!
    return calendar
}()

/// Builds a Paris date.
func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
    paris.date(
        from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
}

@Suite struct WorkdayTests {
    @Test func changesAtFour() {
        #expect(Workday(containing: date(2026, 12, 24, 3, 59), calendar: paris).id == "2026-12-23")
        #expect(Workday(containing: date(2026, 12, 24, 4), calendar: paris).id == "2026-12-24")
    }

    @Test func crossesTheNewYear() {
        #expect(Workday(containing: date(2027, 1, 1, 2), calendar: paris).id == "2026-12-31")
    }

    @Test(arguments: [(2026, 3, 29), (2026, 10, 25)])
    func keepsTheBoundaryOnDaylightSavingDays(year: Int, month: Int, day: Int) {
        let before = Workday(containing: date(year, month, day, 3, 59), calendar: paris)
        let after = Workday(containing: date(year, month, day, 4), calendar: paris)
        #expect(after.id == String(format: "%04d-%02d-%02d", year, month, day))
        #expect(before == after.previous(calendar: paris))
    }
}
