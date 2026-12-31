import XCTest
@testable import SwimTrace

final class EnergyRatingTests: XCTestCase {
    private var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        c.firstWeekday = 2
        return c
    }()

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    private func snap(_ date: Date, kcal: Int?) -> WorkoutSnapshot {
        WorkoutSnapshot(
            id: UUID(),
            date: date,
            distanceMeters: 1000,
            durationSeconds: 1800,
            splits: [],
            activeEnergyKcal: kcal
        )
    }

    func testTierBoundaries() {
        // 12 档平分：日均下限 = round(档序 × 143 / 3)
        XCTAssertEqual(
            EnergyRating.Tier.allCases.map(\.dailyFloorKcal),
            [0, 48, 95, 143, 191, 238, 286, 334, 381, 429, 477, 524]
        )
        XCTAssertEqual(EnergyRating.tier(forDailyKcal: 0), .easy1)
        XCTAssertEqual(EnergyRating.tier(forDailyKcal: 47.9), .easy1)
        XCTAssertEqual(EnergyRating.tier(forDailyKcal: 48), .easy2)
        XCTAssertEqual(EnergyRating.tier(forDailyKcal: 95), .easy3)
        XCTAssertEqual(EnergyRating.tier(forDailyKcal: 142.9), .easy3)
        XCTAssertEqual(EnergyRating.tier(forDailyKcal: 143), .moderate1)
        XCTAssertEqual(EnergyRating.tier(forDailyKcal: 191), .moderate2)
        XCTAssertEqual(EnergyRating.tier(forDailyKcal: 238), .moderate3)
        XCTAssertEqual(EnergyRating.tier(forDailyKcal: 286), .hard1)
        XCTAssertEqual(EnergyRating.tier(forDailyKcal: 334), .hard2)
        XCTAssertEqual(EnergyRating.tier(forDailyKcal: 381), .hard3)
        XCTAssertEqual(EnergyRating.tier(forDailyKcal: 429), .allOut1)
        XCTAssertEqual(EnergyRating.tier(forDailyKcal: 477), .allOut2)
        XCTAssertEqual(EnergyRating.tier(forDailyKcal: 524), .allOut3)
        XCTAssertEqual(EnergyRating.tier(forDailyKcal: 5000), .allOut3)
    }

    func testTierLevelStepAndName() {
        XCTAssertEqual(EnergyRating.Tier.allCases.count, 12)
        for tier in EnergyRating.Tier.allCases {
            XCTAssertEqual(EnergyRating.Tier(level: tier.level, step: tier.step), tier)
        }
        XCTAssertEqual(EnergyRating.Tier(level: .easy, step: 3).name, "轻松第 3 档")
        XCTAssertEqual(EnergyRating.Tier(level: .moderate, step: 1).name, "适中第 1 档")
        XCTAssertEqual(EnergyRating.Tier(level: .hard, step: 2).name, "困难第 2 档")
        XCTAssertEqual(EnergyRating.Tier(level: .allOut, step: 3).name, "竭尽全力第 3 档")
        XCTAssertEqual(EnergyRating.Tier.allCases.filter { $0.level == .moderate }.map(\.step), [1, 2, 3])
    }

    func testTierOrderAndNext() {
        XCTAssertEqual(EnergyRating.Level.allCases.map(\.name), ["轻松", "适中", "困难", "竭尽全力"])
        XCTAssertTrue(EnergyRating.Tier.easy1 < .easy2)
        XCTAssertTrue(EnergyRating.Tier.moderate3 < .hard1)
        XCTAssertFalse(EnergyRating.Tier.allOut3 < .allOut2)
        XCTAssertEqual(EnergyRating.Tier.easy1.next, .easy2)
        XCTAssertEqual(EnergyRating.Tier.moderate3.next, .hard1)
        XCTAssertEqual(EnergyRating.Tier.allOut2.next, .allOut3)
        XCTAssertNil(EnergyRating.Tier.allOut3.next)
    }

    func testSnapshotSumsKcalInHalfOpenIntervalAndAveragesOverElapsedDays() {
        // 2026-12-29 周二：本周从 12-28 周一开始，含今天已过 2 天
        let workouts = [
            snap(date(2026, 12, 27), kcal: 999),            // 上周日，排除
            snap(date(2026, 12, 28), kcal: 400),
            snap(date(2026, 12, 29), kcal: 300),
            snap(date(2026, 12, 29), kcal: nil),            // 没千卡数据的训练不计
            snap(date(2026, 12, 29), kcal: 0),              // 0 千卡也不计
            snap(date(2027, 1, 4, 0), kcal: 500)            // 下周一零点，边界外
        ]
        let snapshot = EnergyRating.snapshot(
            for: .week,
            workouts: workouts,
            now: date(2026, 12, 29),
            calendar: calendar
        )
        XCTAssertEqual(snapshot?.period, .week)
        XCTAssertEqual(snapshot?.id, GoalPeriod.week.id)
        XCTAssertEqual(snapshot?.kcal, 700)
        XCTAssertEqual(snapshot?.days, 2)
        XCTAssertEqual(snapshot?.count, 2)
        XCTAssertEqual(snapshot?.dailyKcal ?? 0, 350, accuracy: 0.0001)
        XCTAssertEqual(snapshot?.tier, .hard2)        // 350 落在困难第 2 档（334…380）
        XCTAssertEqual(snapshot?.kcalToNextTier, 62)  // 381 × 2 − 700
    }

    func testSnapshotCountsTodayAsFirstDay() {
        // 周一当天：只算 1 天
        let snapshot = EnergyRating.snapshot(
            for: .week,
            workouts: [snap(date(2026, 12, 28), kcal: 143)],
            now: date(2026, 12, 28),
            calendar: calendar
        )
        XCTAssertEqual(snapshot?.days, 1)
        XCTAssertEqual(snapshot?.tier, .moderate1)
        XCTAssertEqual(snapshot?.kcalToNextTier, 48)  // 191 × 1 − 143
    }

    func testSnapshotMonthAndYearElapsedDays() {
        // 2026-12-29：本月已过 29 天，今年已过 363 天
        let workouts = [snap(date(2026, 12, 29), kcal: 2900), snap(date(2026, 3, 1), kcal: 100)]
        let month = EnergyRating.snapshot(
            for: .month,
            workouts: workouts,
            now: date(2026, 12, 29),
            calendar: calendar
        )
        XCTAssertEqual(month?.days, 29)
        XCTAssertEqual(month?.kcal, 2900)
        XCTAssertEqual(month?.tier, .easy3)          // 100 千卡/天
        XCTAssertEqual(month?.kcalToNextTier, 1247)  // 143 × 29 − 2900

        let year = EnergyRating.snapshot(
            for: .year,
            workouts: workouts,
            now: date(2026, 12, 29),
            calendar: calendar
        )
        XCTAssertEqual(year?.days, 363)
        XCTAssertEqual(year?.kcal, 3000)
        XCTAssertEqual(year?.count, 2)
        XCTAssertEqual(year?.tier, .easy1)
        XCTAssertEqual(year?.kcalToNextTier, 14424)  // 48 × 363 − 3000
    }

    func testSnapshotReturnsNilWithoutKcalData() {
        let workouts = [
            snap(date(2026, 12, 29), kcal: nil),
            snap(date(2026, 12, 29), kcal: 0),
            snap(date(2026, 12, 27), kcal: 800)  // 上周的，不算本周
        ]
        XCTAssertNil(EnergyRating.snapshot(for: .week, workouts: workouts, now: date(2026, 12, 29), calendar: calendar))
        // 周日当天看，12-27 的 800 千卡就在本周内
        XCTAssertNotNil(EnergyRating.snapshot(for: .week, workouts: workouts, now: date(2026, 12, 27), calendar: calendar))
        XCTAssertNil(EnergyRating.snapshot(for: .week, workouts: [], now: date(2026, 12, 29), calendar: calendar))
    }

    func testTopTierHasNoNextTier() {
        let snapshot = EnergyRating.Snapshot(period: .week, kcal: 1048, days: 2, count: 3)
        XCTAssertEqual(snapshot.tier, .allOut3)  // 524 千卡/天
        XCTAssertNil(snapshot.kcalToNextTier)
    }

    func testSnapshotNeverReportsNegativeRemaining() {
        // 日均刚好在下限上，到下一档还差下一档下限 − 当前档下限
        let snapshot = EnergyRating.Snapshot(period: .month, kcal: 143 * 10, days: 10, count: 5)
        XCTAssertEqual(snapshot.tier, .moderate1)
        XCTAssertEqual(snapshot.kcalToNextTier, 480)  // 191 × 10 − 1430
    }

    func testManualOverridesPersistPerPeriod() {
        let suiteName = "EnergyRatingManualTests"
        let suite = UserDefaults(suiteName: suiteName)!
        suite.removePersistentDomain(forName: suiteName)
        XCTAssertTrue(EnergyRatingManual.load(from: suite).isEmpty)

        EnergyRatingManual.save([.week: .hard2, .year: .easy3], to: suite)
        let loaded = EnergyRatingManual.load(from: suite)
        XCTAssertEqual(loaded[.week], .hard2)
        XCTAssertEqual(loaded[.year], .easy3)
        XCTAssertNil(loaded[.month])

        EnergyRatingManual.save([.week: .hard2], to: suite)
        XCTAssertEqual(EnergyRatingManual.load(from: suite), [.week: .hard2])
        suite.removePersistentDomain(forName: suiteName)
    }
}
