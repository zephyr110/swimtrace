import XCTest
@testable import SwimTrace

final class GoalCalculatorTests: XCTestCase {
    private var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        c.firstWeekday = 2
        return c
    }()

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    private func snap(_ date: Date, distance: Int) -> WorkoutSnapshot {
        WorkoutSnapshot(id: UUID(), date: date, distanceMeters: distance, durationSeconds: 0, splits: [])
    }

    func testWeekIntervalStartsMonday() {
        // 2026-12-29 是周二
        let interval = GoalCalculator.interval(for: .week, containing: date(2026, 12, 29), calendar: calendar)
        XCTAssertEqual(interval.start, date(2026, 12, 28, 0))
        XCTAssertEqual(interval.end, date(2027, 1, 4, 0))
    }

    func testMonthAndYearIntervals() {
        let month = GoalCalculator.interval(for: .month, containing: date(2026, 12, 29), calendar: calendar)
        XCTAssertEqual(month.start, date(2026, 12, 1, 0))
        XCTAssertEqual(month.end, date(2027, 1, 1, 0))

        let year = GoalCalculator.interval(for: .year, containing: date(2026, 12, 29), calendar: calendar)
        XCTAssertEqual(year.start, date(2026, 1, 1, 0))
        XCTAssertEqual(year.end, date(2027, 1, 1, 0))
    }

    func testWeekProgressSumsWithinHalfOpenInterval() {
        let workouts = [
            snap(date(2026, 12, 27), distance: 900),  // 上周日，排除
            snap(date(2026, 12, 28), distance: 1000),
            snap(date(2026, 12, 29), distance: 1300),
            snap(date(2027, 1, 4, 0), distance: 500)  // 下周一零点，边界外
        ]
        let progress = GoalCalculator.progress(
            for: .week,
            goalMeters: 5000,
            workouts: workouts,
            now: date(2026, 12, 29),
            calendar: calendar
        )
        XCTAssertEqual(progress.currentMeters, 2300)
        XCTAssertEqual(progress.goalMeters, 5000)
        XCTAssertTrue(progress.isSet)
        XCTAssertEqual(progress.fraction, 0.46, accuracy: 0.0001)
        XCTAssertEqual(progress.remainingMeters, 2700)
    }

    func testDaysRemaining() {
        // 2026-12-29 周二：本周还剩周二~周日 6 天（含今天）
        let week = GoalCalculator.interval(for: .week, containing: date(2026, 12, 29), calendar: calendar)
        XCTAssertEqual(GoalCalculator.daysRemaining(in: week, now: date(2026, 12, 29), calendar: calendar), 6)

        let month = GoalCalculator.interval(for: .month, containing: date(2026, 12, 29), calendar: calendar)
        XCTAssertEqual(GoalCalculator.daysRemaining(in: month, now: date(2026, 12, 29), calendar: calendar), 3)

        let year = GoalCalculator.interval(for: .year, containing: date(2026, 12, 29), calendar: calendar)
        XCTAssertEqual(GoalCalculator.daysRemaining(in: year, now: date(2026, 12, 29), calendar: calendar), 3)
    }

    func testUnsetGoal() {
        let progress = GoalCalculator.progress(
            for: .week,
            goalMeters: 0,
            workouts: [snap(date(2026, 12, 29), distance: 1000)],
            now: date(2026, 12, 29),
            calendar: calendar
        )
        XCTAssertFalse(progress.isSet)
        XCTAssertEqual(progress.fraction, 0)
        XCTAssertEqual(progress.ratio, 0)
        XCTAssertEqual(progress.currentMeters, 1000)
    }

    func testFractionCapsAtOneButRatioDoesNot() {
        let progress = GoalCalculator.progress(
            for: .month,
            goalMeters: 1000,
            workouts: [snap(date(2026, 12, 10), distance: 1800)],
            now: date(2026, 12, 29),
            calendar: calendar
        )
        XCTAssertEqual(progress.fraction, 1)
        XCTAssertEqual(progress.ratio, 1.8, accuracy: 0.0001)
    }
}
