import XCTest
@testable import SwimTrace

final class AchievementCalculatorTests: XCTestCase {
    private var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        c.firstWeekday = 2
        return c
    }()

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    private func snap(
        _ date: Date,
        distance: Int,
        duration: Double = 0,
        isOpenWater: Bool = false,
        stroke: SwimStroke = .unknown,
        strokes: [SwimStroke] = []
    ) -> WorkoutSnapshot {
        WorkoutSnapshot(
            id: UUID(),
            date: date,
            distanceMeters: distance,
            durationSeconds: duration,
            splits: [],
            isOpenWater: isOpenWater,
            stroke: stroke,
            strokes: strokes
        )
    }

    private func statuses(_ workouts: [WorkoutSnapshot], now: Date) -> [String: BadgeStatus] {
        let sections = AchievementCalculator.sections(for: workouts, now: now, calendar: calendar)
        return Dictionary(uniqueKeysWithValues: sections.flatMap(\.statuses).map { ($0.id, $0) })
    }

    func testFirstSwimAndSingleDistanceMilestones() {
        // 乱序传入也能算
        let workouts = [
            snap(date(2026, 11, 20), distance: 3200),
            snap(date(2026, 11, 1), distance: 600),
            snap(date(2026, 11, 10), distance: 2500),
            snap(date(2026, 11, 3), distance: 1500)
        ]
        let s = statuses(workouts, now: date(2026, 12, 31))
        XCTAssertEqual(s["first-swim"]?.earnedDate, date(2026, 11, 1))
        XCTAssertEqual(s["single-1k"]?.earnedDate, date(2026, 11, 3))
        XCTAssertEqual(s["single-2k"]?.earnedDate, date(2026, 11, 10))
        XCTAssertEqual(s["single-3k"]?.earnedDate, date(2026, 11, 20))
        XCTAssertNil(s["single-3k"]?.progress)
    }

    func testCumulativeMilestonesEarnAtCrossing() {
        let workouts = [
            snap(date(2026, 11, 1), distance: 60_000),
            snap(date(2026, 11, 5), distance: 50_000),
            snap(date(2026, 11, 9), distance: 30_000)
        ]
        let s = statuses(workouts, now: date(2026, 12, 31))
        // 累计 110,000 米过 100 公里线
        XCTAssertEqual(s["total-100k"]?.earnedDate, date(2026, 11, 5))
        XCTAssertEqual(s["total-100k"]?.badge.name, "百公里里程碑")
        // 140,000 < 200,000：未获得但带进度
        XCTAssertNil(s["total-200k"]?.earnedDate)
        XCTAssertEqual(s["total-200k"]?.progress ?? 0, 0.7, accuracy: 0.0001)
        XCTAssertEqual(s["total-200k"]?.progressText, "140,000 / 200,000 米")
        XCTAssertEqual(s["total-1000k"]?.progressText, "140,000 / 1,000,000 米")
        XCTAssertEqual(s["total-1000k"]?.badge.name, "千公里里程碑")
    }

    func testLockedSingleDistanceShowsLongestProgress() {
        let workouts = [snap(date(2026, 11, 1), distance: 800)]
        let s = statuses(workouts, now: date(2026, 12, 31))
        XCTAssertNil(s["single-1k"]?.earnedDate)
        XCTAssertEqual(s["single-1k"]?.progress ?? 0, 0.8, accuracy: 0.0001)
        XCTAssertEqual(s["single-1k"]?.progressText, "单次最长 800 / 1,000 米")

        let empty = statuses([], now: date(2026, 12, 31))
        XCTAssertNil(empty["first-swim"]?.earnedDate)
        XCTAssertNil(empty["first-swim"]?.progress)
        XCTAssertEqual(empty["single-1k"]?.progress ?? -1, 0)
    }

    func testStraitCrossingUsesEnglishStraitWidth() {
        let under = [snap(date(2026, 11, 1), distance: 32_999)]
        let s = statuses(under, now: date(2026, 12, 31))
        XCTAssertNil(s["strait-english"]?.earnedDate)
        XCTAssertEqual(s["strait-english"]?.progressText, "32,999 / 33,000 米")

        let over = [
            snap(date(2026, 11, 1), distance: 20_000),
            snap(date(2026, 11, 8), distance: 13_000)
        ]
        XCTAssertEqual(statuses(over, now: date(2026, 12, 31))["strait-english"]?.earnedDate, date(2026, 11, 8))
    }

    func testEquatorLoopBadgeTracksCumulativeKilometers() {
        let under = [
            snap(date(2026, 11, 1), distance: 30_000),
            snap(date(2026, 11, 2), distance: 15_000)
        ]
        let s = statuses(under, now: date(2026, 12, 31))
        XCTAssertNil(s["equator-loop"]?.earnedDate)
        XCTAssertEqual(s["equator-loop"]?.progress ?? 0, 45_000.0 / 40_075_000.0, accuracy: 0.000001)
        XCTAssertEqual(s["equator-loop"]?.progressText, "45 / 40,075 公里")

        // 跨过 40,075 公里的那个训练获得
        let over = [
            snap(date(2026, 11, 1), distance: 40_000_000),
            snap(date(2026, 11, 8), distance: 75_000)
        ]
        XCTAssertEqual(statuses(over, now: date(2026, 12, 31))["equator-loop"]?.earnedDate, date(2026, 11, 8))
    }

    func testPBImprovementsBadges() {
        // 12 次 50 米成绩逐个变快：11 次刷新，第 10 次刷新发生在 11 月 11 日
        let improved = (0..<12).map { i in
            snap(date(2026, 11, 1 + i), distance: 50, duration: 100 - Double(i))
        }
        let s = statuses(improved, now: date(2026, 12, 31))
        XCTAssertEqual(s["first-pb"]?.earnedDate, date(2026, 11, 2))
        XCTAssertEqual(s["pb-10"]?.earnedDate, date(2026, 11, 11))

        // 只有 5 次递减成绩：刷新 4 次（首次不算），未获得但有进度
        let fewer = (0..<5).map { i in
            snap(date(2026, 11, 1 + i), distance: 50, duration: 100 - Double(i))
        }
        let partial = statuses(fewer, now: date(2026, 12, 31))
        XCTAssertEqual(partial["first-pb"]?.earnedDate, date(2026, 11, 2))
        XCTAssertNil(partial["pb-10"]?.earnedDate)
        XCTAssertEqual(partial["pb-10"]?.progress ?? 0, 0.4, accuracy: 0.0001)
        XCTAssertEqual(partial["pb-10"]?.progressText, "已刷新 4 / 10 次")
    }

    func testAllDistancesBadge() {
        let distances = PersonalBestCalculator.distances
        // 无分段训练：只有总距离恰好等于标准距离时才计入该距离成绩
        let full = distances.enumerated().map { i, d in
            snap(date(2026, 11, 1 + i), distance: d, duration: Double(d) * 1.2)
        }
        XCTAssertEqual(statuses(full, now: date(2026, 12, 31))["all-distances"]?.earnedDate, date(2026, 11, 10))

        let partial = statuses(Array(full.dropLast()), now: date(2026, 12, 31))
        XCTAssertNil(partial["all-distances"]?.earnedDate)
        XCTAssertEqual(partial["all-distances"]?.progress ?? 0, 0.9, accuracy: 0.0001)
        XCTAssertEqual(partial["all-distances"]?.progressText, "已覆盖 9 / 10 个距离")
    }

    func testStrokesBadge() {
        let all = SwimStroke.classicStrokes.enumerated().map { i, stroke in
            snap(date(2026, 11, 1 + i), distance: 100, stroke: stroke)
        }
        XCTAssertEqual(statuses(all, now: date(2026, 12, 31))["strokes-all"]?.earnedDate, date(2026, 11, 5))

        // 多泳姿训练计入它包含的每一种泳姿；浮板不算经典泳姿
        let multi = [
            snap(date(2026, 11, 1), distance: 600, stroke: .freestyle,
                 strokes: [.freestyle, .breaststroke, .backstroke, .butterfly, .kickboard, .medley])
        ]
        let multiStatuses = statuses(multi, now: date(2026, 12, 31))
        XCTAssertEqual(multiStatuses["strokes-all"]?.earnedDate, date(2026, 11, 1))
        XCTAssertEqual(multiStatuses["stroke-butterfly"]?.earnedDate, date(2026, 11, 1))
        let kickboardOnly = [
            snap(date(2026, 11, 1), distance: 100, stroke: .kickboard)
        ]
        XCTAssertEqual(statuses(kickboardOnly, now: date(2026, 12, 31))["strokes-all"]?.progress, 0)

        // 未知泳姿不计入
        let partialWorkouts = [
            snap(date(2026, 11, 1), distance: 100, stroke: .freestyle),
            snap(date(2026, 11, 2), distance: 100, stroke: .breaststroke),
            snap(date(2026, 11, 3), distance: 100, stroke: .backstroke),
            snap(date(2026, 11, 4), distance: 100, stroke: .unknown)
        ]
        let partial = statuses(partialWorkouts, now: date(2026, 12, 31))
        XCTAssertNil(partial["strokes-all"]?.earnedDate)
        XCTAssertEqual(partial["strokes-all"]?.progress ?? 0, 0.6, accuracy: 0.0001)
        XCTAssertEqual(partial["strokes-all"]?.progressText, "已解锁 3 / 5 种泳姿")
    }

    func testStreakBadgesCountConsecutiveWeeks() {
        // 11-02、11-09、11-16、11-23 都是周一
        let fourWeeks = [
            snap(date(2026, 11, 4), distance: 1000),
            snap(date(2026, 11, 11), distance: 1000),
            snap(date(2026, 11, 18), distance: 1000),
            snap(date(2026, 11, 25), distance: 1000)
        ]
        let s = statuses(fourWeeks, now: date(2026, 11, 28))
        XCTAssertEqual(s["streak-4"]?.earnedDate, date(2026, 11, 25))
        XCTAssertNil(s["streak-12"]?.earnedDate)
        XCTAssertEqual(s["streak-12"]?.progressText, "已连续 4 / 12 周")
        XCTAssertEqual(s["streak-12"]?.progress ?? 0, 4.0 / 12.0, accuracy: 0.0001)
    }

    func testStreakBreaksOnGapWeek() {
        // 缺 11-09 那一周，11-16 起重新计数
        let broken = [
            snap(date(2026, 11, 4), distance: 1000),
            snap(date(2026, 11, 17), distance: 1000),   // 11-16 周
            snap(date(2026, 11, 24), distance: 1000),   // 11-23 周
            snap(date(2026, 12, 1), distance: 1000),    // 11-30 周
            snap(date(2026, 12, 8), distance: 1000)     // 12-07 周
        ]
        let s = statuses(broken, now: date(2026, 12, 9))
        XCTAssertEqual(s["streak-4"]?.earnedDate, date(2026, 12, 8))

        // 去掉最后一练，当前只连续 3 周
        let partial = statuses(Array(broken.dropLast()), now: date(2026, 12, 9))
        XCTAssertNil(partial["streak-4"]?.earnedDate)
        XCTAssertEqual(partial["streak-4"]?.progressText, "已连续 3 / 4 周")
    }

    func testMonthlyChallengesPerMonth() {
        let workouts = [
            snap(date(2026, 10, 10), distance: 4000),
            snap(date(2026, 10, 20), distance: 3000),
            snap(date(2026, 11, 5), distance: 6000),
            snap(date(2026, 11, 15), distance: 6000),
            snap(date(2026, 12, 1), distance: 12_000)
        ]
        let sections = AchievementCalculator.sections(for: workouts, now: date(2026, 12, 20), calendar: calendar)
        let monthly = sections.first { $0.category == .monthly }?.statuses ?? []
        // 全年 12 个月全列（新到旧），没训练的月份也在
        XCTAssertEqual(monthly.map(\.id), (1...12).reversed().map { String(format: "monthly-2026-%02d", $0) })
        let byID = Dictionary(uniqueKeysWithValues: monthly.map { ($0.id, $0) })
        XCTAssertEqual(byID["monthly-2026-12"]?.earnedDate, date(2026, 12, 1))
        XCTAssertEqual(byID["monthly-2026-12"]?.badge.name, "12 月挑战")
        XCTAssertEqual(byID["monthly-2026-12"]?.badge.emblem, .text("12月"))
        XCTAssertEqual(byID["monthly-2026-11"]?.earnedDate, date(2026, 11, 15))
        XCTAssertNil(byID["monthly-2026-10"]?.earnedDate)
        XCTAssertEqual(byID["monthly-2026-10"]?.progress ?? 0, 0.7, accuracy: 0.0001)
        XCTAssertEqual(byID["monthly-2026-10"]?.progressText, "7,000 / 10,000 米")
        XCTAssertNil(byID["monthly-2026-09"]?.earnedDate)
        XCTAssertEqual(byID["monthly-2026-09"]?.progress, 0)
        XCTAssertEqual(byID["monthly-2026-09"]?.progressText, "0 / 10,000 米")
    }

    func testMonthlyListsFullYearsFromEarliestWorkout() {
        // 最早训练在 2025 年：2026、2025 两年各 12 个月；6 月之后是未来月份，只标未解锁
        let workouts = [
            snap(date(2025, 3, 10), distance: 12_000),
            snap(date(2026, 6, 5), distance: 4_000)
        ]
        let sections = AchievementCalculator.sections(for: workouts, now: date(2026, 6, 15), calendar: calendar)
        let monthly = sections.first { $0.category == .monthly }?.statuses ?? []
        XCTAssertEqual(monthly.count, 24)
        XCTAssertEqual(monthly.first?.id, "monthly-2026-12")
        XCTAssertEqual(monthly.last?.id, "monthly-2025-01")
        let byID = Dictionary(uniqueKeysWithValues: monthly.map { ($0.id, $0) })
        XCTAssertEqual(byID["monthly-2025-03"]?.earnedDate, date(2025, 3, 10))
        XCTAssertEqual(byID["monthly-2026-06"]?.progress ?? 0, 0.4, accuracy: 0.0001)
        // 未来月份：无进度条、无进度文案
        XCTAssertNil(byID["monthly-2026-12"]?.progress)
        XCTAssertNil(byID["monthly-2026-12"]?.progressText)
        XCTAssertNil(byID["monthly-2026-12"]?.earnedDate)
    }

    func testMonthlyChallengeMonthBoundariesAndCurrentMonth() {
        // 10-31 深夜与 11-01 凌晨分属两个月；12 月没训练也列出当前月
        let workouts = [
            snap(date(2026, 10, 31, 23, 30), distance: 6000),
            snap(date(2026, 11, 1, 0, 30), distance: 4000)
        ]
        let sections = AchievementCalculator.sections(for: workouts, now: date(2026, 12, 5), calendar: calendar)
        let monthly = sections.first { $0.category == .monthly }?.statuses ?? []
        XCTAssertEqual(monthly.count, 12)
        XCTAssertEqual(monthly.first?.id, "monthly-2026-12")
        XCTAssertEqual(monthly.last?.id, "monthly-2026-01")
        let byID = Dictionary(uniqueKeysWithValues: monthly.map { ($0.id, $0) })
        XCTAssertNil(byID["monthly-2026-11"]?.earnedDate)
        XCTAssertEqual(byID["monthly-2026-11"]?.progressText, "4,000 / 10,000 米")
        XCTAssertEqual(byID["monthly-2026-10"]?.progressText, "6,000 / 10,000 米")
        XCTAssertNil(byID["monthly-2026-12"]?.earnedDate)
        XCTAssertEqual(byID["monthly-2026-12"]?.progress ?? -1, 0)
        XCTAssertEqual(byID["monthly-2026-12"]?.progressText, "0 / 10,000 米")
    }

    func testEarlyBirdRequiresStartBeforeSeven() {
        let late = [snap(date(2026, 11, 1, 7, 0), distance: 1000)]
        let lateStatus = statuses(late, now: date(2026, 12, 31))["early-bird"]
        XCTAssertNil(lateStatus?.earnedDate)
        XCTAssertNil(lateStatus?.progress)
        XCTAssertNil(lateStatus?.progressText)

        let early = [
            snap(date(2026, 11, 2, 19, 0), distance: 1000),
            snap(date(2026, 11, 3, 6, 30), distance: 1000),
            snap(date(2026, 11, 4, 6, 0), distance: 1000)
        ]
        XCTAssertEqual(statuses(early, now: date(2026, 12, 31))["early-bird"]?.earnedDate, date(2026, 11, 3, 6, 30))
    }

    func testOpenWaterFirstBadge() {
        let workouts = [
            snap(date(2026, 11, 1), distance: 1000),
            snap(date(2026, 11, 8), distance: 2200, isOpenWater: true),
            snap(date(2026, 11, 15), distance: 2500, isOpenWater: true)
        ]
        XCTAssertEqual(statuses(workouts, now: date(2026, 12, 31))["open-water-first"]?.earnedDate, date(2026, 11, 8))
        let poolOnly = [snap(date(2026, 11, 1), distance: 1000)]
        XCTAssertNil(statuses(poolOnly, now: date(2026, 12, 31))["open-water-first"]?.earnedDate)
    }

    func testStrokeBadges() {
        let workouts = [
            snap(date(2026, 11, 1), distance: 3000, stroke: .freestyle),
            snap(date(2026, 11, 2), distance: 2500, stroke: .freestyle),   // 自由泳累计 5,500 过线
            snap(date(2026, 11, 3), distance: 2000, stroke: .medley),      // 混合泳不计入任何专项
            snap(date(2026, 11, 4), distance: 800, stroke: .breaststroke),
            snap(date(2026, 11, 5), distance: 300, stroke: .backstroke)
        ]
        let s = statuses(workouts, now: date(2026, 12, 31))
        XCTAssertEqual(s["stroke-freestyle"]?.earnedDate, date(2026, 11, 2))
        XCTAssertNil(s["stroke-breaststroke"]?.earnedDate)
        XCTAssertEqual(s["stroke-breaststroke"]?.progress ?? 0, 0.4, accuracy: 0.0001)
        XCTAssertEqual(s["stroke-breaststroke"]?.progressText, "800 / 2,000 米")
        XCTAssertEqual(s["stroke-backstroke"]?.progressText, "300 / 1,000 米")
        XCTAssertEqual(s["stroke-butterfly"]?.progress ?? -1, 0)
        XCTAssertEqual(s["stroke-butterfly"]?.progressText, "0 / 500 米")
        XCTAssertEqual(s["strokes-all"]?.badge.category, .stroke)
    }

    func testBadgeFormsSpreadAcrossCatalog() {
        let forms = Set(AchievementCalculator.catalog.map(\.form))
        XCTAssertEqual(forms, Set([.circle, .roundedRect, .triangle, .shield, .diamond, .roundShield, .tile, .pentagon, .deltaShield]))
        XCTAssertEqual(AchievementCalculator.monthlyBadge(year: 2026, month: 12).form, .hexagon)
        // 同一等级系列共用一种轮廓
        let byID = Dictionary(uniqueKeysWithValues: AchievementCalculator.catalog.map { ($0.id, $0) })
        XCTAssertEqual(byID["single-1k"]?.form, byID["single-3k"]?.form)
        XCTAssertEqual(byID["total-100k"]?.form, byID["total-1000k"]?.form)
        XCTAssertEqual(byID["streak-4"]?.form, byID["streak-26"]?.form)
        // 四枚泳姿专项各用一种异形轮廓，不重样
        let strokeForms = Set(
            ["stroke-freestyle", "stroke-breaststroke", "stroke-backstroke", "stroke-butterfly"]
                .compactMap { byID[$0]?.form }
        )
        XCTAssertEqual(strokeForms, [.roundShield, .tile, .pentagon, .deltaShield])
    }

    func testMetalTiersAndStrokeGlyphs() {
        let byID = Dictionary(uniqueKeysWithValues: AchievementCalculator.catalog.map { ($0.id, $0) })
        // 三个等级递进系列都是铜 → 银 → 金
        for ids in [
            ["single-1k", "single-2k", "single-3k"],
            ["streak-4", "streak-12", "streak-26"]
        ] {
            XCTAssertEqual(ids.compactMap { byID[$0]?.metal }, [.bronze, .silver, .gold])
        }
        // 累计里程 100 → 1,000 公里共 10 档：前 3 铜、中 3 银、后 4 金
        let totals = (1...10).compactMap { byID["total-\($0 * 100)k"] }
        XCTAssertEqual(totals.count, 10)
        XCTAssertEqual(
            totals.compactMap(\.metal),
            Array(repeating: BadgeMetal.bronze, count: 3)
                + Array(repeating: .silver, count: 3)
                + Array(repeating: .gold, count: 4)
        )
        XCTAssertEqual(totals.map(\.emblem), (1...10).map { .text("\($0 * 100)K") })
        // 独立徽章没有金属档
        for id in ["first-swim", "first-pb", "pb-10", "all-distances", "strokes-all", "open-water-first", "strait-english", "early-bird"] {
            XCTAssertNil(byID[id]?.metal, id)
        }
        // 四式泳姿专项用英文双行字标
        XCTAssertEqual(byID["stroke-freestyle"]?.emblem, .glyph(.freestyle))
        XCTAssertEqual(byID["stroke-breaststroke"]?.emblem, .glyph(.breaststroke))
        XCTAssertEqual(byID["stroke-backstroke"]?.emblem, .glyph(.backstroke))
        XCTAssertEqual(byID["stroke-butterfly"]?.emblem, .glyph(.butterfly))
        XCTAssertNil(AchievementCalculator.monthlyBadge(year: 2026, month: 12).metal)
    }

    func testCatalogUsesSFSymbolsAndCustomMarks() {
        let byID = Dictionary(uniqueKeysWithValues: AchievementCalculator.catalog.map { ($0.id, $0) })
        let symbols: [String: String] = [
            "first-swim": "figure.pool.swim",
            "first-pb": "bolt.fill",
            "pb-10": "crown.fill",
            "all-distances": "checkmark",
            "streak-4": "flame.fill",
            "streak-12": "flame.fill",
            "streak-26": "flame.fill",
            "open-water-first": "figure.open.water.swim",
            "strait-english": "water.waves",
            "equator-loop": "globe.asia.australia.fill",
            "early-bird": "sunrise.fill"
        ]
        for (id, name) in symbols {
            XCTAssertEqual(byID[id]?.emblem, .symbol(name), id)
        }
        // 四式泳姿专项的 SF Symbols 没有，走英文双行字标
        for id in ["stroke-freestyle", "stroke-breaststroke", "stroke-backstroke", "stroke-butterfly"] {
            guard case .glyph = byID[id]?.emblem else {
                return XCTFail("\(id) 应为泳姿字标")
            }
        }
        // 泳姿全能是一笔画五芒星手绘线条
        XCTAssertEqual(byID["strokes-all"]?.emblem, .mark(.oneStrokeStar))
    }

    func testSectionsGroupCatalogAndOrderEarnedBadges() {
        // 空数据：六个分组都在（月度列全年 12 个月），全部未获得
        let emptySections = AchievementCalculator.sections(for: [], now: date(2026, 12, 31), calendar: calendar)
        XCTAssertEqual(emptySections.map(\.category), [.milestone, .record, .stroke, .streak, .special, .monthly])
        XCTAssertEqual(emptySections.map { $0.statuses.count }, [14, 3, 5, 3, 4, 12])
        XCTAssertTrue(AchievementCalculator.earnedBadges(in: emptySections).isEmpty)

        let workouts = [
            snap(date(2026, 11, 1), distance: 600),
            snap(date(2026, 11, 8), distance: 1200, stroke: .freestyle),
            snap(date(2026, 11, 15), distance: 2500, isOpenWater: true)
        ]
        let sections = AchievementCalculator.sections(for: workouts, now: date(2026, 11, 20), calendar: calendar)
        let earned = AchievementCalculator.earnedBadges(in: sections)
        let dates = earned.compactMap(\.earnedDate)
        XCTAssertEqual(dates, dates.sorted(by: >), "已获得徽章按获得时间从新到旧")
        XCTAssertEqual(Set(earned.map(\.id)), ["first-swim", "single-1k", "single-2k", "open-water-first"])
        // 同日多枚保持目录顺序：两公里（里程碑）排在公开水域（特色）前
        XCTAssertEqual(earned.filter { $0.earnedDate == date(2026, 11, 15) }.map(\.id), ["single-2k", "open-water-first"])
    }

    func testMonthlyYearMonthParsesOnlyMonthlyIDs() {
        let monthly = AchievementCalculator.monthlyBadge(year: 2026, month: 12)
        XCTAssertEqual(monthly.monthlyYearMonth?.year, 2026)
        XCTAssertEqual(monthly.monthlyYearMonth?.month, 12)
        XCTAssertNil(AchievementCalculator.catalog[0].monthlyYearMonth)
        let malformed = AchievementBadge(id: "monthly-2026", category: .monthly, name: "", detail: "", emblem: .text(""), tint: .aqua, form: .hexagon)
        XCTAssertNil(malformed.monthlyYearMonth)
    }

    func testBadgeSpinNormalizesAndSettles() {
        XCTAssertEqual(BadgeSpin.normalized(0), 0)
        XCTAssertEqual(BadgeSpin.normalized(360), 0)
        XCTAssertEqual(BadgeSpin.normalized(180), 180)
        XCTAssertEqual(BadgeSpin.normalized(-180), 180)
        XCTAssertEqual(BadgeSpin.normalized(190), -170)
        XCTAssertEqual(BadgeSpin.normalized(-190), 170)
        XCTAssertEqual(BadgeSpin.normalized(540), 180)

        // 过了侧面（±90°）才翻到背面
        XCTAssertFalse(BadgeSpin.showsBack(0))
        XCTAssertFalse(BadgeSpin.showsBack(90))
        XCTAssertTrue(BadgeSpin.showsBack(91))
        XCTAssertTrue(BadgeSpin.showsBack(-120))
        XCTAssertTrue(BadgeSpin.showsBack(180))

        // 甩动落点停到最近的整面（180° 的整数倍）
        XCTAssertEqual(BadgeSpin.settlement(projected: 0), 0)
        XCTAssertEqual(BadgeSpin.settlement(projected: 89), 0)
        XCTAssertEqual(BadgeSpin.settlement(projected: 91), 180)
        XCTAssertEqual(BadgeSpin.settlement(projected: -91), -180)
        XCTAssertEqual(BadgeSpin.settlement(projected: 300), 360)
        XCTAssertEqual(BadgeSpin.settlement(projected: -300), -360)
        XCTAssertEqual(BadgeSpin.settlement(projected: 269), 180)
    }
}
