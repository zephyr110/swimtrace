import XCTest
@testable import SwimTrace

final class WidgetRenderModelTests: XCTestCase {
    private let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        c.locale = Locale(identifier: "zh_CN")
        c.firstWeekday = 2
        return c
    }()

    private func date(_ y: Int, _ m: Int, _ d: Int, hour: Int = 9) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: hour))!
    }

    private func model(
        workouts: [WorkoutSnapshot],
        goals: WidgetGoals = WidgetGoals(weeklyMeters: 5000, monthlyMeters: 20000, yearlyMeters: 120000),
        now: Date
    ) -> WidgetRenderModel {
        let snapshot = WidgetSnapshotBuilder.build(workouts: workouts, goals: goals, now: now, calendar: calendar)
        return WidgetRenderModel(snapshot: snapshot, now: now, calendar: calendar)
    }

    private func workout(_ date: Date, meters: Int, seconds: Double = 1200, strokeCount: Int? = nil, heartRate: Int? = nil) -> WorkoutSnapshot {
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

    // MARK: - 周期进度

    func testPeriodProgressesUseDayTotals() {
        // 2027-01-01（周五）：本周一 = 2026-12-28；去年 12 月里本周的训练也算进周目标
        let now = date(2027, 1, 1, hour: 12)
        let m = model(
            workouts: [
                workout(date(2026, 12, 28), meters: 600),
                workout(date(2026, 12, 30), meters: 1500),
                workout(date(2026, 12, 31), meters: 900),
                workout(date(2027, 1, 1, hour: 7), meters: 2000, seconds: 2460, strokeCount: 1140, heartRate: 136),
            ],
            now: now
        )
        XCTAssertEqual(m.weekProgress.currentMeters, 5000)
        XCTAssertEqual(m.weekProgress.fraction, 1.0, accuracy: 0.0001)
        XCTAssertEqual(m.monthProgress.currentMeters, 2000)
        XCTAssertEqual(m.monthProgress.fraction, 0.1, accuracy: 0.0001)
        XCTAssertEqual(m.yearProgress.currentMeters, 2000)
        // 今年 365 天，1 月 1 日剩 365 天（含今天）
        XCTAssertEqual(m.daysRemaining(in: m.yearProgress), 365)
        XCTAssertEqual(m.daysRemaining(in: m.monthProgress), 31)
    }

    func testUnsetGoalHasZeroFractionAndReportsNotSet() {
        let now = date(2026, 12, 31, hour: 12)
        let m = model(workouts: [workout(now, meters: 2000)], goals: .zero, now: now)
        XCTAssertFalse(m.monthProgress.isSet)
        XCTAssertEqual(m.monthProgress.fraction, 0)
        XCTAssertEqual(m.monthProgress.currentMeters, 2000)
    }

    // MARK: - 今日汇总

    func testTodaySummaryAndPace() {
        let now = date(2026, 12, 31, hour: 12)
        let m = model(
            workouts: [
                workout(date(2026, 12, 30), meters: 1500),
                workout(date(2026, 12, 31, hour: 7), meters: 2000, seconds: 2460, strokeCount: 1140, heartRate: 136),
            ],
            now: now
        )
        let today = m.today
        XCTAssertEqual(today?.distanceMeters, 2000)
        XCTAssertEqual(today?.strokeCount, 1140)
        XCTAssertEqual(today?.averageHeartRate, 136)
        XCTAssertEqual(m.todayPacePer100 ?? 0, 123, accuracy: 0.001)
        XCTAssertEqual(SwimFormat.pace(m.todayPacePer100 ?? 0), "2:03")
    }

    func testTodayIsNilWhenNothingToday() {
        let now = date(2026, 12, 31, hour: 12)
        let m = model(workouts: [workout(date(2026, 12, 30), meters: 1500)], now: now)
        XCTAssertNil(m.today)
        XCTAssertNil(m.todayPacePer100)
    }

    // MARK: - 月历与月累计

    func testMonthDurationSumsOnlyDaysInCurrentMonth() {
        let now = date(2027, 1, 1, hour: 12)
        let m = model(
            workouts: [
                workout(date(2026, 12, 30), meters: 1500, seconds: 1800),
                workout(date(2026, 12, 31), meters: 900, seconds: 900),
                workout(date(2027, 1, 1, hour: 7), meters: 2000, seconds: 2460),
            ],
            now: now
        )
        XCTAssertEqual(m.monthDurationSeconds, 2460, accuracy: 0.001)
    }

    func testMonthDaysBackfillDistanceAndCount() {
        let now = date(2026, 12, 31, hour: 12)
        let m = model(
            workouts: [
                workout(date(2026, 12, 30, hour: 9), meters: 1500),
                workout(date(2026, 12, 30, hour: 18), meters: 500),
                workout(date(2026, 12, 31, hour: 7), meters: 2000),
                // 11 月的训练不在当月格子里
                workout(date(2026, 11, 20), meters: 3000),
            ],
            now: now
        )
        let days = m.monthDays
        // MonthGrid 带前置空白格，只数真实日期
        XCTAssertEqual(days.filter { $0.date != nil }.count, 31)
        let dec30 = days.first { $0.dayNumber == 30 }
        XCTAssertEqual(dec30?.distanceMeters, 2000)
        // 同一天两次训练：次数要回补成 2，不是还原快照误数的 1
        XCTAssertEqual(dec30?.workoutCount, 2)
        let dec31 = days.first { $0.dayNumber == 31 }
        XCTAssertEqual(dec31?.distanceMeters, 2000)
        XCTAssertEqual(dec31?.workoutCount, 1)
        let dec29 = days.first { $0.dayNumber == 29 }
        XCTAssertEqual(dec29?.distanceMeters, 0)
        XCTAssertEqual(dec29?.workoutCount, 0)
    }

    // MARK: - 横渡状态

    func testStraitStateUsesWidestReachableStrait() {
        let now = date(2026, 12, 31, hour: 12)
        let m = model(workouts: [workout(now, meters: 45000)], now: now)
        let state = m.straitState
        XCTAssertEqual(state?.strait.id, "molokai")
        XCTAssertEqual(state?.crossing?.strait.id, "molokai")
        XCTAssertEqual(state?.meters, 45000)
        XCTAssertNil(state?.remainingMeters)
    }

    func testStraitStateFallsBackToFirstStraitBelowMinimum() {
        let now = date(2026, 12, 31, hour: 12)
        let m = model(workouts: [workout(now, meters: 300)], now: now)
        let state = m.straitState
        XCTAssertEqual(state?.strait.id, "bosphorus")
        XCTAssertNil(state?.crossing)
        XCTAssertEqual(state?.remainingMeters, 400)
        XCTAssertEqual(state?.fraction ?? 0, 300.0 / 700.0, accuracy: 0.001)

        let zero = model(workouts: [], now: now)
        XCTAssertEqual(zero.straitState?.remainingMeters, 700)
        XCTAssertEqual(zero.straitState?.fraction, 0)
    }

    // MARK: - 横渡条取景

    func testStraitStripPlacesRouteCenterAt78PercentWidth() {
        let fraction = WidgetStraitStrip.centerXFraction
        for strait in [StraitCatalog.all[0], StraitCatalog.all[10], StraitCatalog.all[13]] {
            let route = strait.route
            let box = RouteCalculator.boundingBox(of: route)!
            let region = WidgetStraitStrip.region(for: route)
            let center = CLLocationCoordinate2D(latitude: box.centerLat, longitude: box.centerLon)
            let projected = MapProjection.project(center, in: region, size: WidgetStraitStrip.canvasSize)
            // 路线中心落在画布宽 78% 处、高度居中
            XCTAssertEqual(projected.x, WidgetStraitStrip.canvasSize.width * fraction, accuracy: 0.5, strait.name)
            XCTAssertEqual(projected.y, WidgetStraitStrip.canvasSize.height * 0.5, accuracy: 0.5, strait.name)
        }
    }

    func testStraitStripNormalizedPointsStayInsideUnitSquare() {
        let fraction = WidgetStraitStrip.centerXFraction
        for strait in StraitCatalog.all {
            let points = WidgetStraitStrip.normalizedPoints(for: strait.route)
            XCTAssertEqual(points.count, strait.route.count)
            for point in points {
                XCTAssertTrue((0...1).contains(point.x), "\(strait.name) x=\(point.x)")
                XCTAssertTrue((0...1).contains(point.y), "\(strait.name) y=\(point.y)")
            }
            // 归一化后路线中心仍在 74% 附近，与预渲染底图对齐
            let meanX = points.reduce(0) { $0 + $1.x } / CGFloat(points.count)
            XCTAssertEqual(meanX, fraction, accuracy: 0.02, strait.name)
        }
    }

    func testStraitStripFillRectKeepsRouteInsideWidget() {
        // 全出血中卡真机约 346×160，Pro Max 更宽、mini 更窄：aspect-fill 裁切后路线点不能出框
        let sizes = [
            CGSize(width: 346, height: 160),
            CGSize(width: 364, height: 170),
            CGSize(width: 384, height: 160),
            CGSize(width: 329, height: 155),
        ]
        for size in sizes {
            let rect = WidgetStraitStrip.fillRect(for: size)
            // 盖满内容区，且至少一边刚好贴合
            XCTAssertLessThanOrEqual(rect.minX, 0.001)
            XCTAssertLessThanOrEqual(rect.minY, 0.001)
            XCTAssertGreaterThanOrEqual(rect.maxX, size.width - 0.001)
            XCTAssertGreaterThanOrEqual(rect.maxY, size.height - 0.001)
            XCTAssertTrue(abs(rect.width - size.width) < 0.001 || abs(rect.height - size.height) < 0.001)
            for strait in StraitCatalog.all {
                for point in WidgetStraitStrip.normalizedPoints(for: strait.route) {
                    let mapped = CGPoint(x: rect.minX + point.x * rect.width, y: rect.minY + point.y * rect.height)
                    XCTAssertTrue((0...size.width).contains(mapped.x), "\(strait.name) \(size) x=\(mapped.x)")
                    XCTAssertTrue((0...size.height).contains(mapped.y), "\(strait.name) \(size) y=\(mapped.y)")
                }
            }
        }
    }

    // MARK: - 样例与重建

    func testSampleSnapshotHasRichTodayAndGoals() {
        let now = date(2026, 12, 31, hour: 12)
        let snapshot = WidgetSnapshot.sample(now: now, calendar: calendar)
        let m = WidgetRenderModel(snapshot: snapshot, now: now, calendar: calendar)
        XCTAssertEqual(m.today?.distanceMeters, 2000)
        XCTAssertEqual(m.today?.strokeCount, 1140)
        XCTAssertEqual(m.today?.averageHeartRate, 136)
        XCTAssertTrue(m.weekProgress.isSet)
        XCTAssertEqual(m.weekProgress.currentMeters, 5000)
    }

    func testRebuiltWorkoutsMatchDayTotals() {
        let now = date(2026, 12, 31, hour: 12)
        let snapshot = WidgetSnapshotBuilder.build(
            workouts: [
                workout(date(2026, 12, 30, hour: 9), meters: 1500, seconds: 1800),
                workout(date(2026, 12, 30, hour: 18), meters: 500, seconds: 600),
            ],
            goals: .zero,
            now: now,
            calendar: calendar
        )
        let rebuilt = snapshot.rebuiltWorkouts(calendar: calendar)
        XCTAssertEqual(rebuilt.count, 1)
        XCTAssertEqual(rebuilt[0].date, calendar.startOfDay(for: date(2026, 12, 30)))
        XCTAssertEqual(rebuilt[0].distanceMeters, 2000)
        XCTAssertEqual(rebuilt[0].durationSeconds, 2400, accuracy: 0.001)
    }

    // MARK: - 圆弧几何

    func testTriArcGeometryLeavesBottomOpenAndTailsFollowBrightArcs() {
        // 三段弧（上、右、左）：亮弧等长，尾轨紧接亮弧顺时针端
        for index in 0..<3 {
            let brightStart = WidgetArcGeometry.triBrightStart(index)
            let tailStart = WidgetArcGeometry.triTailStart(index)
            XCTAssertEqual(tailStart, brightStart + WidgetArcGeometry.triBrightSpan, accuracy: 0.001)
        }
        // 顶部段（含尾轨）在右侧段亮弧开始前收住；左右两段都止于下半圆之前，底部敞开
        let topEnd = WidgetArcGeometry.triTailStart(0) + WidgetArcGeometry.triTailSpan
        XCTAssertLessThan(topEnd, WidgetArcGeometry.triBrightStart(1))
        XCTAssertLessThan(WidgetArcGeometry.triTailStart(1) + WidgetArcGeometry.triTailSpan, 180)
        XCTAssertGreaterThan(WidgetArcGeometry.triBrightStart(2), 180)
    }

    func testOpenRingIsSymmetricAboutTopWithBottomOpening() {
        let start = WidgetArcGeometry.openStart
        let end = start + WidgetArcGeometry.openSweep
        // 起点在左下、终点在右下，关于正上方对称
        XCTAssertEqual(start - 360, -(end - 360), accuracy: 0.001)
        // 底部开口 = 360° − 扫过角度
        XCTAssertEqual(start - (end - 360), 360 - WidgetArcGeometry.openSweep, accuracy: 0.001)
    }
}
