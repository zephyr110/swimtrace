import XCTest
@testable import SwimTrace

final class WidgetSnapshotTests: XCTestCase {
    private let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        c.locale = Locale(identifier: "zh_CN")
        c.firstWeekday = 2
        return c
    }()

    private func date(_ y: Int, _ m: Int, _ d: Int, hour: Int = 9, minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: hour, minute: minute))!
    }

    private func workout(
        _ date: Date,
        meters: Int = 1000,
        seconds: Double = 1200,
        strokeCount: Int? = nil,
        heartRate: Int? = nil
    ) -> WorkoutSnapshot {
        WorkoutSnapshot(
            id: UUID(),
            date: date,
            distanceMeters: meters,
            durationSeconds: seconds,
            splits: [],
            strokeCount: strokeCount,
            averageHeartRate: heartRate
        )
    }

    // MARK: - Builder

    func testBuilderAggregatesSameDayAndDropsWorkoutsBeforeLowerBound() {
        let now = date(2026, 12, 31, hour: 12)
        let snapshot = WidgetSnapshotBuilder.build(
            workouts: [
                workout(date(2025, 12, 31, hour: 23), meters: 9999),   // 去年，丢弃
                workout(date(2026, 1, 1, hour: 8), meters: 800),        // 今年第一条，保留
                workout(date(2026, 12, 30, hour: 9), meters: 1500, seconds: 1800, strokeCount: 300, heartRate: 130),
                workout(date(2026, 12, 30, hour: 18), meters: 500, seconds: 600, heartRate: 150),
                workout(date(2026, 12, 31, hour: 7), meters: 2000, seconds: 2460, strokeCount: 1140, heartRate: 136),
            ],
            goals: WidgetGoals(weeklyMeters: 5000, monthlyMeters: 20000, yearlyMeters: 120000),
            now: now,
            calendar: calendar
        )

        XCTAssertEqual(snapshot.days.map(\.day), ["2026-01-01", "2026-12-30", "2026-12-31"])
        let dec30 = snapshot.days[1]
        XCTAssertEqual(dec30.distanceMeters, 2000)
        XCTAssertEqual(dec30.count, 2)
        XCTAssertEqual(dec30.durationSeconds, 2400, accuracy: 0.001)
        // 只有一次记了划水，另一条 nil 不参与求和
        XCTAssertEqual(dec30.strokeCount, 300)
        // 心率按时长加权：(130×1800 + 150×600) / 2400 = 135
        XCTAssertEqual(dec30.averageHeartRate, 135)

        let dec31 = snapshot.days[2]
        XCTAssertEqual(dec31.strokeCount, 1140)
        XCTAssertEqual(dec31.averageHeartRate, 136)
        XCTAssertEqual(dec31.count, 1)

        let jan1 = snapshot.days[0]
        XCTAssertNil(jan1.strokeCount)
        XCTAssertNil(jan1.averageHeartRate)
    }

    func testBuilderHeartRateFallsBackToPlainMeanWhenDurationsAreZero() {
        let snapshot = WidgetSnapshotBuilder.build(
            workouts: [
                workout(date(2026, 12, 31, hour: 7), seconds: 0, heartRate: 120),
                workout(date(2026, 12, 31, hour: 8), seconds: 0, heartRate: 141),
            ],
            goals: .zero,
            now: date(2026, 12, 31, hour: 12),
            calendar: calendar
        )
        // (120 + 141) / 2 = 130.5 → 131
        XCTAssertEqual(snapshot.days.first?.averageHeartRate, 131)
        XCTAssertNil(snapshot.days.first?.strokeCount)
    }

    func testWeekLowerBoundReachesIntoPreviousYear() {
        // 2027-01-01 是周五，本周从 2026-12-28（周一）开始；只存今年会丢掉周里的去年 12 月
        let now = date(2027, 1, 1, hour: 12)
        let snapshot = WidgetSnapshotBuilder.build(
            workouts: [
                workout(date(2026, 12, 20, hour: 9), meters: 1000),  // 上周，丢弃
                workout(date(2026, 12, 27, hour: 18), meters: 1000), // 周日，仍属上周，丢弃
                workout(date(2026, 12, 28, hour: 8), meters: 1500),  // 本周一，保留
                workout(date(2027, 1, 1, hour: 7), meters: 2000),
            ],
            goals: .zero,
            now: now,
            calendar: calendar
        )
        XCTAssertEqual(snapshot.days.map(\.day), ["2026-12-28", "2027-01-01"])
        XCTAssertEqual(snapshot.days.reduce(0) { $0 + $1.distanceMeters }, 3500)
    }

    // MARK: - Snapshot

    func testEqualityIgnoresGeneratedAt() {
        let workouts = [workout(date(2026, 12, 31, hour: 7), meters: 2000)]
        let goals = WidgetGoals(weeklyMeters: 5000, monthlyMeters: 0, yearlyMeters: 0)
        let morning = WidgetSnapshotBuilder.build(workouts: workouts, goals: goals, now: date(2026, 12, 31, hour: 9), calendar: calendar)
        let evening = WidgetSnapshotBuilder.build(workouts: workouts, goals: goals, now: date(2026, 12, 31, hour: 21), calendar: calendar)

        XCTAssertNotEqual(morning.generatedAt, evening.generatedAt)
        XCTAssertEqual(morning, evening)

        var changedGoals = evening
        changedGoals.goals.monthlyMeters = 20000
        XCTAssertNotEqual(morning, changedGoals)

        var changedDays = evening
        changedDays.days[0].distanceMeters += 50
        XCTAssertNotEqual(morning, changedDays)
    }

    func testSnapshotCodableRoundTrip() throws {
        let snapshot = WidgetSnapshotBuilder.build(
            workouts: [workout(date(2026, 12, 31, hour: 7), meters: 2000, strokeCount: 1140, heartRate: 136)],
            goals: WidgetGoals(weeklyMeters: 5000, monthlyMeters: 20000, yearlyMeters: 120000),
            now: date(2026, 12, 31, hour: 12),
            calendar: calendar
        )
        let data = try JSONEncoder().encode(snapshot)
        let decoded = try JSONDecoder().decode(WidgetSnapshot.self, from: data)
        XCTAssertEqual(decoded, snapshot)
        XCTAssertEqual(decoded.version, WidgetSnapshot.currentVersion)
        XCTAssertEqual(decoded.days.first?.day, "2026-12-31")
    }

    func testDayKeyAndDateRoundTrip() {
        let day = date(2026, 3, 5, hour: 23, minute: 30)
        let key = WidgetDayTotal.key(for: day, calendar: calendar)
        XCTAssertEqual(key, "2026-03-05")

        let total = WidgetDayTotal(day: key, distanceMeters: 100, count: 1, durationSeconds: 60, strokeCount: nil, averageHeartRate: nil)
        let restored = total.date(calendar: calendar)
        XCTAssertEqual(restored, calendar.startOfDay(for: day))
    }

    // MARK: - WorkoutSnapshot 新字段

    func testWorkoutSnapshotCarriesStrokeCountAndHeartRate() {
        let workout = SwimWorkout(distanceMeters: 1500, durationSeconds: 1800, strokeCount: 820, averageHeartRate: 142)
        XCTAssertEqual(workout.snapshot.strokeCount, 820)
        XCTAssertEqual(workout.snapshot.averageHeartRate, 142)

        let empty = SwimWorkout(distanceMeters: 1500, durationSeconds: 1800)
        XCTAssertNil(empty.snapshot.strokeCount)
        XCTAssertNil(empty.snapshot.averageHeartRate)
    }

    func testWorkoutSnapshotHeartRateFallsBackToSampleMean() {
        let workout = SwimWorkout(
            distanceMeters: 1500,
            durationSeconds: 1800,
            heartRateSamples: [
                HeartRateSample(elapsedSeconds: 0, bpm: 120),
                HeartRateSample(elapsedSeconds: 60, bpm: 141),
            ]
        )
        // (120 + 141) / 2 = 130.5 → 131，与心率详情的大数字同口径
        XCTAssertEqual(workout.snapshot.averageHeartRate, 131)

        // 记录值优先于样本
        let recorded = SwimWorkout(
            distanceMeters: 1500,
            durationSeconds: 1800,
            heartRateSamples: [HeartRateSample(elapsedSeconds: 0, bpm: 120)],
            averageHeartRate: 128
        )
        XCTAssertEqual(recorded.snapshot.averageHeartRate, 128)
    }
}
