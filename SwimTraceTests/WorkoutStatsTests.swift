import XCTest
@testable import SwimTrace

final class WorkoutStatsTests: XCTestCase {
    private var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        c.firstWeekday = 2
        return c
    }()

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    private func snap(_ date: Date, distance: Int, duration: Double = 0) -> WorkoutSnapshot {
        WorkoutSnapshot(id: UUID(), date: date, distanceMeters: distance, durationSeconds: duration, splits: [])
    }

    func testSummarySumsHalfOpenIntervalAndPace() {
        let interval = GoalCalculator.interval(for: .week, containing: date(2026, 12, 29), calendar: calendar)
        let workouts = [
            snap(date(2026, 12, 27), distance: 900, duration: 900),  // 上周日，排除
            snap(date(2026, 12, 28), distance: 1000, duration: 1200),
            snap(date(2026, 12, 29), distance: 1500, duration: 1800),
            snap(date(2027, 1, 4, 0), distance: 500, duration: 500)  // 右边界，排除
        ]
        let summary = WorkoutStats.summary(of: workouts, in: interval)
        XCTAssertEqual(summary.count, 2)
        XCTAssertEqual(summary.distanceMeters, 2500)
        XCTAssertEqual(summary.durationSeconds, 3000)
        XCTAssertEqual(summary.avgPacePer100!, 120, accuracy: 0.0001)
    }

    func testTotalsAndEmptyPace() {
        XCTAssertNil(WorkoutStats.totals(of: []).avgPacePer100)
        let totals = WorkoutStats.totals(of: [snap(date(2026, 12, 1), distance: 200, duration: 240)])
        XCTAssertEqual(totals.count, 1)
        XCTAssertEqual(totals.avgPacePer100!, 120, accuracy: 0.0001)
    }

    func testActiveDaysCountsDistinctDaysInInterval() {
        let interval = GoalCalculator.interval(for: .week, containing: date(2026, 12, 29), calendar: calendar)
        let workouts = [
            snap(date(2026, 12, 27), distance: 900),            // 上周日，排除
            snap(date(2026, 12, 28, 7), distance: 1000),
            snap(date(2026, 12, 28, 19), distance: 800),         // 同日第二次，不重复计
            snap(date(2026, 12, 29), distance: 1500),
            snap(date(2027, 1, 4, 0), distance: 500)             // 右边界，排除
        ]
        XCTAssertEqual(WorkoutStats.activeDays(of: workouts, in: interval, calendar: calendar), 2)
        XCTAssertEqual(WorkoutStats.activeDays(of: [], in: interval, calendar: calendar), 0)
    }

    func testWeekdayTotalsMondayFirst() {
        // 2026-12-28 周一，2026-12-31 周四，2027-01-03 周日
        let workouts = [
            snap(date(2026, 12, 28), distance: 1000),
            snap(date(2026, 12, 28, 19), distance: 500),   // 同一天两次
            snap(date(2026, 12, 31), distance: 1500),
            snap(date(2027, 1, 3), distance: 800)
        ]
        let totals = WorkoutStats.weekdayTotals(of: workouts, calendar: calendar)
        XCTAssertEqual(totals.count, 7)
        XCTAssertEqual(totals[0], WorkoutStats.WeekdayTotal(count: 2, distanceMeters: 1500))  // 周一
        XCTAssertEqual(totals[3], WorkoutStats.WeekdayTotal(count: 1, distanceMeters: 1500))  // 周四
        XCTAssertEqual(totals[6], WorkoutStats.WeekdayTotal(count: 1, distanceMeters: 800))   // 周日
        XCTAssertEqual(totals[1], WorkoutStats.WeekdayTotal())
        XCTAssertEqual(WorkoutStats.weekdayTotals(of: [], calendar: calendar), Array(repeating: WorkoutStats.WeekdayTotal(), count: 7))
    }

    func testConsecutiveWeekStreak() {
        // 2026-12-30 周三，本周从 12-28 起
        let now = date(2026, 12, 30)
        let workouts = [
            snap(date(2026, 12, 29), distance: 1000),  // 本周
            snap(date(2026, 12, 22), distance: 1000),  // 上周
            snap(date(2026, 12, 15), distance: 1000),  // 上上周
            snap(date(2026, 12, 1), distance: 1000)    // 更早，断档
        ]
        XCTAssertEqual(WorkoutStats.consecutiveWeekStreak(of: workouts, now: now, calendar: calendar), 3)
    }

    func testStreakSkipsCurrentEmptyWeek() {
        // 本周还没游：从上周起算
        let now = date(2026, 12, 29)
        let workouts = [
            snap(date(2026, 12, 22), distance: 1000),
            snap(date(2026, 12, 15), distance: 1000)
        ]
        XCTAssertEqual(WorkoutStats.consecutiveWeekStreak(of: workouts, now: now, calendar: calendar), 2)
    }

    func testStreakBreaksOnGap() {
        let now = date(2026, 12, 29)
        let workouts = [
            snap(date(2026, 12, 29), distance: 1000),
            snap(date(2026, 12, 15), distance: 1000)  // 上周空
        ]
        XCTAssertEqual(WorkoutStats.consecutiveWeekStreak(of: workouts, now: now, calendar: calendar), 1)
        XCTAssertEqual(WorkoutStats.consecutiveWeekStreak(of: [], now: now, calendar: calendar), 0)
    }
}
