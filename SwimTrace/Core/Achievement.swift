import Foundation

/// 徽章配色（视图层映射为渐变色，Core 不依赖 SwiftUI）
enum BadgeTint: String {
    case aqua, blue, green, teal, orange, yellow, red, pink, violet, gold
}

/// 奖牌轮廓（视图层映射为具体形状，同系列徽章共用一种）
enum BadgeForm: String {
    case circle
    case roundedRect
    case triangle
    case shield
    case hexagon
    case diamond
    /// 泳姿四式专属异形：圆形盾 / 瓦片 / 五边形 / 三角盾
    case roundShield
    case tile
    case pentagon
    case deltaShield
}

/// 奖牌金属档：同系列按成就等级升档，由低到高 = 铜 / 银 / 金
enum BadgeMetal: String {
    case bronze, silver, gold
}

/// 泳姿徽标（SF Symbols 没有分泳姿的符号，视图层把泳姿英文名排成双行艺术字）
enum BadgeGlyph: String {
    case freestyle, breaststroke, backstroke, butterfly
}

/// 手绘线条徽标（视图层用 Shape 描出，跟随 foregroundStyle 吃金属渐变）
enum BadgeMark: String {
    /// 一笔画五芒星：五角代表五种泳姿，一笔连成寓意全能
    case oneStrokeStar
}

enum BadgeCategory: String, CaseIterable, Identifiable {
    case milestone
    case record
    case stroke
    case streak
    case special
    case monthly

    var id: String { rawValue }

    var title: String {
        switch self {
        case .milestone: "里程碑"
        case .record: "纪录"
        case .stroke: "泳姿"
        case .streak: "连续"
        case .special: "特色"
        case .monthly: "月度挑战"
        }
    }
}

/// 一枚徽章的定义（不含获得状态）
struct AchievementBadge: Identifiable, Hashable {
    /// 奖牌正中的徽标：图标、紧凑文字（如 "1K"、"12月"）、自绘泳姿徽标或手绘线条
    enum Emblem: Hashable {
        case symbol(String)
        case text(String)
        case glyph(BadgeGlyph)
        case mark(BadgeMark)
    }

    let id: String
    let category: BadgeCategory
    let name: String
    /// 达成条件说明
    let detail: String
    let emblem: Emblem
    let tint: BadgeTint
    let form: BadgeForm
    /// 等级递进的系列徽章按档位取铜 / 银 / 金；独立徽章为 nil，沿用 tint
    var metal: BadgeMetal? = nil

    /// 月度挑战徽章的年份与月份（id 形如 "monthly-2026-12"）；其他徽章为 nil
    var monthlyYearMonth: (year: Int, month: Int)? {
        let parts = id.split(separator: "-")
        guard category == .monthly, parts.count == 3, parts[0] == "monthly",
              let year = Int(parts[1]), let month = Int(parts[2]) else { return nil }
        return (year, month)
    }
}

struct BadgeStatus: Identifiable {
    let badge: AchievementBadge
    let earnedDate: Date?
    /// 0...1，仅未获得且条件可量化时非空
    let progress: Double?
    /// 如 "44,348 / 50,000 米"、"已连续 11 / 12 周"
    let progressText: String?

    var id: String { badge.id }
    var isEarned: Bool { earnedDate != nil }
}

struct BadgeSection: Identifiable {
    let category: BadgeCategory
    let statuses: [BadgeStatus]

    var id: BadgeCategory { category }
}

enum AchievementCalculator {
    /// 月度挑战目标：当月累计里程
    static let monthlyTargetMeters = 10_000

    static let catalog: [AchievementBadge] =
        [
            // 里程碑：等级递进系列同轮廓，档位由低到高铜 → 银 → 金（单次距离圆角矩形、累计里程圆形）
            AchievementBadge(id: "first-swim", category: .milestone, name: "初次下水", detail: "完成第一次游泳训练", emblem: .symbol("figure.pool.swim"), tint: .aqua, form: .circle),
            AchievementBadge(id: "single-1k", category: .milestone, name: "首公里", detail: "单次游满 1,000 米", emblem: .text("1K"), tint: .blue, form: .roundedRect, metal: .bronze),
            AchievementBadge(id: "single-2k", category: .milestone, name: "两公里", detail: "单次游满 2,000 米", emblem: .text("2K"), tint: .green, form: .roundedRect, metal: .silver),
            AchievementBadge(id: "single-3k", category: .milestone, name: "三公里", detail: "单次游满 3,000 米", emblem: .text("3K"), tint: .orange, form: .roundedRect, metal: .gold)
        ]
        + cumulativeMilestones
        + [
            // 纪录：三角 = 刷新新高，菱形 = 纪录收割，盾形 = 制霸
            AchievementBadge(id: "first-pb", category: .record, name: "破纪录", detail: "首次刷新任意距离的个人最速", emblem: .symbol("bolt.fill"), tint: .yellow, form: .triangle),
            AchievementBadge(id: "pb-10", category: .record, name: "纪录收割者", detail: "累计刷新个人最速 10 次", emblem: .symbol("crown.fill"), tint: .red, form: .diamond),
            AchievementBadge(id: "all-distances", category: .record, name: "全距离制霸", detail: "10 个标准距离全部取得成绩", emblem: .symbol("checkmark"), tint: .green, form: .shield),
            // 泳姿：四式专项各用一种异形轮廓（圆形盾 / 瓦片 / 五边形 / 三角盾）+ 英文双行字标；全能用符号
            AchievementBadge(id: "stroke-freestyle", category: .stroke, name: "自由泳健将", detail: "累计自由泳游满 5,000 米", emblem: .glyph(.freestyle), tint: .blue, form: .roundShield),
            AchievementBadge(id: "stroke-breaststroke", category: .stroke, name: "蛙泳健将", detail: "累计蛙泳游满 2,000 米", emblem: .glyph(.breaststroke), tint: .green, form: .tile),
            AchievementBadge(id: "stroke-backstroke", category: .stroke, name: "仰泳健将", detail: "累计仰泳游满 1,000 米", emblem: .glyph(.backstroke), tint: .violet, form: .pentagon),
            AchievementBadge(id: "stroke-butterfly", category: .stroke, name: "蝶泳健将", detail: "累计蝶泳游满 500 米", emblem: .glyph(.butterfly), tint: .pink, form: .deltaShield),
            AchievementBadge(id: "strokes-all", category: .stroke, name: "泳姿全能", detail: "五种泳姿各完成至少一次训练", emblem: .mark(.oneStrokeStar), tint: .gold, form: .diamond),
            // 连续：档位同里程碑，铜 → 银 → 金
            AchievementBadge(id: "streak-4", category: .streak, name: "坚持四周", detail: "连续 4 周每周至少训练一次", emblem: .symbol("flame.fill"), tint: .orange, form: .circle, metal: .bronze),
            AchievementBadge(id: "streak-12", category: .streak, name: "坚持一季", detail: "连续 12 周每周至少训练一次", emblem: .symbol("flame.fill"), tint: .red, form: .circle, metal: .silver),
            AchievementBadge(id: "streak-26", category: .streak, name: "半载不辍", detail: "连续 26 周每周至少训练一次", emblem: .symbol("flame.fill"), tint: .gold, form: .circle, metal: .gold),
            // 特色：公开水域圆角矩形，横渡盾形，晨泳三角（日出山峰）
            AchievementBadge(id: "open-water-first", category: .special, name: "公开水域初体验", detail: "完成第一次公开水域训练", emblem: .symbol("figure.open.water.swim"), tint: .aqua, form: .roundedRect),
            AchievementBadge(id: "strait-english", category: .special, name: "横渡英吉利", detail: "累计游泳满 33,000 米，相当于横渡英吉利海峡", emblem: .symbol("water.waves"), tint: .blue, form: .shield),
            AchievementBadge(id: "equator-loop", category: .special, name: "环绕地球", detail: "累计游泳满 40,075 公里，相当于环绕地球赤道一圈", emblem: .symbol("globe.asia.australia.fill"), tint: .blue, form: .circle),
            AchievementBadge(id: "early-bird", category: .special, name: "晨泳者", detail: "在早上 7 点前开始一次训练", emblem: .symbol("sunrise.fill"), tint: .yellow, form: .triangle)
        ]

    /// 累计里程里程碑：100 → 1,000 公里每 100 公里一档；前 3 档铜、中 3 档银、后 4 档金
    private static let cumulativeMilestones: [AchievementBadge] = (1...10).map { step in
        let km = step * 100
        let metal: BadgeMetal = step <= 3 ? .bronze : step <= 6 ? .silver : .gold
        let tint: BadgeTint = step <= 3 ? .teal : step <= 6 ? .pink : .gold
        return AchievementBadge(
            id: "total-\(km)k",
            category: .milestone,
            name: "\(milestoneKmName(step))公里里程碑",
            detail: "累计游泳满 \(SwimFormat.meters(km * 1_000)) 米",
            emblem: .text("\(km)K"),
            tint: tint,
            form: .circle,
            metal: metal
        )
    }

    /// 第 step 档的百公里数：百 / 二百 / … / 九百 / 千
    private static func milestoneKmName(_ step: Int) -> String {
        let names = ["百", "二百", "三百", "四百", "五百", "六百", "七百", "八百", "九百", "千"]
        return names[step - 1]
    }

    private static let orderedCategories: [BadgeCategory] = [.milestone, .record, .stroke, .streak, .special]

    private static let monthlyTints: [BadgeTint] = [.aqua, .green, .orange, .pink, .violet, .blue]

    /// 所有徽章分组状态；月度挑战每年 1–12 月全列（新到旧），最早训练那年起
    static func sections(
        for workouts: [WorkoutSnapshot],
        now: Date = Date(),
        calendar: Calendar = GoalCalculator.makeCalendar()
    ) -> [BadgeSection] {
        let sorted = workouts.sorted { $0.date < $1.date }
        let context = Context(sorted: sorted, now: now, calendar: calendar)
        let statuses = catalog.map { status(for: $0, context: context) }
        var sections = orderedCategories.map { category in
            BadgeSection(category: category, statuses: statuses.filter { $0.badge.category == category })
        }
        let monthly = monthlyStatuses(context: context)
        if !monthly.isEmpty {
            sections.append(BadgeSection(category: .monthly, statuses: monthly))
        }
        return sections
    }

    /// 已获得的徽章：按获得时间从新到旧，同日保持目录顺序
    static func earnedBadges(in sections: [BadgeSection]) -> [BadgeStatus] {
        sections.flatMap(\.statuses)
            .enumerated()
            .filter { $0.element.isEarned }
            .sorted { lhs, rhs in
                let left = lhs.element.earnedDate ?? .distantPast
                let right = rhs.element.earnedDate ?? .distantPast
                return left != right ? left > right : lhs.offset < rhs.offset
            }
            .map(\.element)
    }

    /// 某个月的挑战徽章，配色按月轮换；月度挑战统一六边形（活动徽章）
    static func monthlyBadge(year: Int, month: Int) -> AchievementBadge {
        AchievementBadge(
            id: String(format: "monthly-%04d-%02d", year, month),
            category: .monthly,
            name: "\(month) 月挑战",
            detail: "\(year) 年 \(month) 月累计游泳满 \(SwimFormat.meters(monthlyTargetMeters)) 米",
            emblem: .text("\(month)月"),
            tint: monthlyTints[(month - 1) % monthlyTints.count],
            form: .hexagon
        )
    }

    // MARK: - 状态计算

    private struct Context {
        let sorted: [WorkoutSnapshot]
        let now: Date
        let calendar: Calendar
        /// 个人最速刷新事件（各距离首次成绩不算刷新）
        let improvements: [PBEvent]

        init(sorted: [WorkoutSnapshot], now: Date, calendar: Calendar) {
            self.sorted = sorted
            self.now = now
            self.calendar = calendar
            var events: [PBEvent] = []
            for distance in PersonalBestCalculator.distances {
                let progression = PersonalBestCalculator.progression(for: distance, in: sorted)
                events.append(contentsOf: progression.dropFirst().map { PBEvent(date: $0.date) })
            }
            self.improvements = events.sorted { $0.date < $1.date }
        }
    }

    private struct PBEvent {
        let date: Date
    }

    private static func status(for badge: AchievementBadge, context: Context) -> BadgeStatus {
        switch badge.id {
        case "first-swim":
            return earned(badge, at: context.sorted.first?.date)

        case "single-1k":
            return singleDistance(badge, threshold: 1_000, context: context)
        case "single-2k":
            return singleDistance(badge, threshold: 2_000, context: context)
        case "single-3k":
            return singleDistance(badge, threshold: 3_000, context: context)

        case "strait-english":
            return cumulative(badge, threshold: englishStraitMeters, context: context)
        case "equator-loop":
            return equatorLoop(badge, context: context)

        case "first-pb":
            return earned(badge, at: context.improvements.first?.date)

        case "pb-10":
            let count = context.improvements.count
            if count >= 10 {
                return earned(badge, at: context.improvements[9].date)
            }
            return locked(badge, progress: Double(count) / 10, text: "已刷新 \(count) / 10 次")

        case "all-distances":
            let distances = PersonalBestCalculator.distances
            let firstDates = distances.compactMap { distance in
                context.sorted.first { PersonalBestCalculator.bestEffort(for: distance, in: $0) != nil }?.date
            }
            if firstDates.count == distances.count {
                return earned(badge, at: firstDates.max())
            }
            return locked(
                badge,
                progress: Double(firstDates.count) / Double(distances.count),
                text: "已覆盖 \(firstDates.count) / \(distances.count) 个距离"
            )

        case "stroke-freestyle":
            return strokeCumulative(badge, stroke: .freestyle, threshold: 5_000, context: context)
        case "stroke-breaststroke":
            return strokeCumulative(badge, stroke: .breaststroke, threshold: 2_000, context: context)
        case "stroke-backstroke":
            return strokeCumulative(badge, stroke: .backstroke, threshold: 1_000, context: context)
        case "stroke-butterfly":
            return strokeCumulative(badge, stroke: .butterfly, threshold: 500, context: context)

        case "strokes-all":
            let strokes = SwimStroke.classicStrokes
            let firstDates = strokes.compactMap { stroke in
                context.sorted.first { $0.allStrokes.contains(stroke) }?.date
            }
            if firstDates.count == strokes.count {
                return earned(badge, at: firstDates.max())
            }
            return locked(
                badge,
                progress: Double(firstDates.count) / Double(strokes.count),
                text: "已解锁 \(firstDates.count) / \(strokes.count) 种泳姿"
            )

        case "streak-4":
            return streak(badge, threshold: 4, context: context)
        case "streak-12":
            return streak(badge, threshold: 12, context: context)
        case "streak-26":
            return streak(badge, threshold: 26, context: context)

        case "open-water-first":
            return earned(badge, at: context.sorted.first { $0.isOpenWater }?.date)

        case "early-bird":
            return earned(
                badge,
                at: context.sorted.first { context.calendar.component(.hour, from: $0.date) < 7 }?.date
            )

        default:
            // 累计里程里程碑：id 里的公里数即阈值（total-100k → 100,000 米）
            if let threshold = cumulativeThreshold(for: badge.id) {
                return cumulative(badge, threshold: threshold, context: context)
            }
            return locked(badge, progress: nil, text: nil)
        }
    }

    /// 解析累计里程里程碑 id（"total-100k" ⇒ 100,000 米）；其他徽章返回 nil
    private static func cumulativeThreshold(for id: String) -> Int? {
        guard id.hasPrefix("total-"), id.hasSuffix("k"),
              let km = Int(id.dropFirst("total-".count).dropLast()) else { return nil }
        return km * 1_000
    }

    private static var englishStraitMeters: Int {
        StraitCatalog.all.first { $0.id == "english" }?.widthMeters ?? 33_000
    }

    /// 地球赤道周长 40,075 公里（累计里程类是米，这里的进度按公里显示）
    private static let equatorMeters = 40_075_000

    private static func equatorLoop(_ badge: AchievementBadge, context: Context) -> BadgeStatus {
        var sum = 0
        for workout in context.sorted {
            sum += workout.distanceMeters
            if sum >= equatorMeters {
                return earned(badge, at: workout.date)
            }
        }
        return locked(
            badge,
            progress: Double(sum) / Double(equatorMeters),
            text: "\(SwimFormat.meters(sum / 1_000)) / \(SwimFormat.meters(equatorMeters / 1_000)) 公里"
        )
    }

    private static func earned(_ badge: AchievementBadge, at date: Date?) -> BadgeStatus {
        BadgeStatus(badge: badge, earnedDate: date, progress: nil, progressText: nil)
    }

    private static func locked(_ badge: AchievementBadge, progress: Double?, text: String?) -> BadgeStatus {
        BadgeStatus(
            badge: badge,
            earnedDate: nil,
            progress: progress.map { min(max($0, 0), 1) },
            progressText: text
        )
    }

    private static func singleDistance(_ badge: AchievementBadge, threshold: Int, context: Context) -> BadgeStatus {
        if let date = context.sorted.first(where: { $0.distanceMeters >= threshold })?.date {
            return earned(badge, at: date)
        }
        let longest = context.sorted.map(\.distanceMeters).max() ?? 0
        return locked(
            badge,
            progress: Double(longest) / Double(threshold),
            text: "单次最长 \(SwimFormat.meters(longest)) / \(SwimFormat.meters(threshold)) 米"
        )
    }

    /// 累计里程类徽章：返回累计首次达到阈值的那个训练
    private static func cumulative(_ badge: AchievementBadge, threshold: Int, context: Context) -> BadgeStatus {
        var sum = 0
        for workout in context.sorted {
            sum += workout.distanceMeters
            if sum >= threshold {
                return earned(badge, at: workout.date)
            }
        }
        return locked(
            badge,
            progress: Double(sum) / Double(threshold),
            text: "\(SwimFormat.meters(sum)) / \(SwimFormat.meters(threshold)) 米"
        )
    }

    /// 泳姿专项：包含该泳姿的训练都计入，混合泳不计入
    private static func strokeCumulative(
        _ badge: AchievementBadge,
        stroke: SwimStroke,
        threshold: Int,
        context: Context
    ) -> BadgeStatus {
        var sum = 0
        for workout in context.sorted where workout.allStrokes.contains(stroke) {
            sum += workout.distanceMeters
            if sum >= threshold {
                return earned(badge, at: workout.date)
            }
        }
        return locked(
            badge,
            progress: Double(sum) / Double(threshold),
            text: "\(SwimFormat.meters(sum)) / \(SwimFormat.meters(threshold)) 米"
        )
    }

    private static func streak(_ badge: AchievementBadge, threshold: Int, context: Context) -> BadgeStatus {
        if let date = streakEarnedDate(threshold: threshold, context: context) {
            return earned(badge, at: date)
        }
        let current = WorkoutStats.consecutiveWeekStreak(of: context.sorted, now: context.now, calendar: context.calendar)
        return locked(
            badge,
            progress: Double(current) / Double(threshold),
            text: "已连续 \(current) / \(threshold) 周"
        )
    }

    /// 首次把连续周数推到 threshold 的那次训练（该周第一练）的日期
    private static func streakEarnedDate(threshold: Int, context: Context) -> Date? {
        var active = Set<Date>()
        for workout in context.sorted {
            guard let week = context.calendar.dateInterval(of: .weekOfYear, for: workout.date)?.start else { continue }
            guard active.insert(week).inserted else { continue }
            var count = 1
            var cursor = week
            while let previous = context.calendar.date(byAdding: .weekOfYear, value: -1, to: cursor), active.contains(previous) {
                count += 1
                cursor = previous
            }
            if count >= threshold { return workout.date }
        }
        return nil
    }

    /// 月度挑战：每年 1–12 月全列（新到旧）；已到的月份按实际里程算进度，未到的月份只标未解锁
    private static func monthlyStatuses(context: Context) -> [BadgeStatus] {
        let calendar = context.calendar
        let nowYear = calendar.component(.year, from: context.now)
        let nowMonth = calendar.component(.month, from: context.now)
        let firstYear = context.sorted.first
            .flatMap { calendar.dateComponents([.year], from: $0.date).year } ?? nowYear
        var statuses: [BadgeStatus] = []
        for year in stride(from: nowYear, through: min(firstYear, nowYear), by: -1) {
            for month in stride(from: 12, through: 1, by: -1) {
                let badge = monthlyBadge(year: year, month: month)
                if year == nowYear && month > nowMonth {
                    statuses.append(locked(badge, progress: nil, text: nil))
                    continue
                }
                guard let start = calendar.date(from: DateComponents(year: year, month: month, day: 1)),
                      let interval = calendar.dateInterval(of: .month, for: start) else { continue }
                var sum = 0
                var earnedDate: Date?
                for workout in context.sorted where workout.date >= interval.start && workout.date < interval.end {
                    sum += workout.distanceMeters
                    if sum >= monthlyTargetMeters {
                        earnedDate = workout.date
                        break
                    }
                }
                if let earnedDate {
                    statuses.append(earned(badge, at: earnedDate))
                } else {
                    statuses.append(locked(
                        badge,
                        progress: Double(sum) / Double(monthlyTargetMeters),
                        text: "\(SwimFormat.meters(sum)) / \(SwimFormat.meters(monthlyTargetMeters)) 米"
                    ))
                }
            }
        }
        return statuses
    }
}
