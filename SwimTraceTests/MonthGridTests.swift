import XCTest
@testable import SwimTrace

final class MonthGridTests: XCTestCase {
    private func makeCalendar(firstWeekday: Int) -> Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        c.firstWeekday = firstWeekday
        return c
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12) -> Date {
        makeCalendar(firstWeekday: 1).date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    private func snap(_ date: Date, distance: Int) -> WorkoutSnapshot {
        WorkoutSnapshot(id: UUID(), date: date, distanceMeters: distance, durationSeconds: 0, splits: [])
    }

    func testDecember2026SundayFirst() {
        // 2026-12-01 是周二 → 周日开头前置 2 个空白格，31 天
        let calendar = makeCalendar(firstWeekday: 1)
        let days = MonthGrid.days(forMonthContaining: date(2026, 12, 15), workouts: [], calendar: calendar)

        XCTAssertEqual(days.filter { $0.date == nil }.count, 2)
        XCTAssertEqual(days.filter { $0.date != nil }.count, 31)
        XCTAssertEqual(days.compactMap(\.dayNumber).filter { $0 > 0 }.first, 1)
        XCTAssertEqual(days.compactMap(\.dayNumber).last, 31)
    }

    func testMondayFirstLeadingBlanks() {
        let calendar = makeCalendar(firstWeekday: 2)
        let days = MonthGrid.days(forMonthContaining: date(2026, 12, 15), workouts: [], calendar: calendar)
        XCTAssertEqual(days.filter { $0.date == nil }.count, 1)
    }

    func testAggregationByDay() {
        let calendar = makeCalendar(firstWeekday: 1)
        let workouts = [
            snap(date(2026, 12, 29, 8), distance: 1500),
            snap(date(2026, 12, 29, 19), distance: 1000),
            snap(date(2026, 12, 5), distance: 800)
        ]
        let days = MonthGrid.days(forMonthContaining: date(2026, 12, 15), workouts: workouts, calendar: calendar)

        let day29 = days.first { $0.dayNumber == 29 }
        XCTAssertEqual(day29?.distanceMeters, 2500)
        XCTAssertEqual(day29?.workoutCount, 2)

        let day5 = days.first { $0.dayNumber == 5 }
        XCTAssertEqual(day5?.distanceMeters, 800)
        XCTAssertEqual(day5?.workoutCount, 1)

        let day6 = days.first { $0.dayNumber == 6 }
        XCTAssertEqual(day6?.distanceMeters, 0)
        XCTAssertEqual(day6?.workoutCount, 0)
    }

    func testWeekRowsPadToWholeWeeks() {
        // 2026-12 周日开头：2 个前置空白 + 31 天 = 33 格 → 补成 35 格 / 5 行
        let calendar = makeCalendar(firstWeekday: 1)
        let days = MonthGrid.days(forMonthContaining: date(2026, 12, 15), workouts: [], calendar: calendar)
        let rows = MonthGrid.weekRows(from: days)

        XCTAssertEqual(rows.count, 5)
        XCTAssertTrue(rows.allSatisfy { $0.count == 7 })
        XCTAssertEqual(rows.flatMap { $0 }.filter { $0.date != nil }.count, 31)
        XCTAssertEqual(rows.last?.filter { $0.date == nil }.count, 2)

        // 迷你月历：统一 6 行，2 月（4 周）也被补齐
        let feb = MonthGrid.days(forMonthContaining: date(2026, 2, 15), workouts: [], calendar: calendar)
        XCTAssertEqual(MonthGrid.weekRows(from: feb).count, 4)
        let febFixed = MonthGrid.weekRows(from: feb, fixedWeeks: 6)
        XCTAssertEqual(febFixed.count, 6)
        XCTAssertEqual(febFixed.flatMap { $0 }.filter { $0.date != nil }.count, 28)
    }

    func testWeekdaySymbolsRotateWithFirstWeekday() {
        XCTAssertEqual(
            MonthGrid.weekdaySymbols(calendar: makeCalendar(firstWeekday: 1)),
            ["日", "一", "二", "三", "四", "五", "六"]
        )
        XCTAssertEqual(
            MonthGrid.weekdaySymbols(calendar: makeCalendar(firstWeekday: 2)),
            ["一", "二", "三", "四", "五", "六", "日"]
        )
    }
}
