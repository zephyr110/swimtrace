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
    /// 累计里程银段（400K–600K）：正八边形
    case octagon
    /// 累计里程金段（700K–1000K）：12 瓣花边圆
    case rosette
}

/// 徽章内芯的点缀元素（与徽标同色金属，随轮廓一起走）
enum BadgeAccent: String {
    /// 同心双圆环刻纹
    case rings
    /// 底部燕尾飘带横幅
    case ribbon
}

/// 奖牌金属档：同系列按成就等级升档，由低到高 = 铜 / 银 / 金
enum BadgeMetal: String {
    case bronze, silver, gold

    /// 海豚等级名的金属前缀（铜海豚 / 银海豚 / 金海豚）
    var gradePrefix: String {
        switch self {
        case .bronze: "铜"
        case .silver: "银"
        case .gold: "金"
        }
    }
}

/// 泳姿徽标（SF Symbols 没有分泳姿的符号，视图层把泳姿英文名排成双行艺术字）
enum BadgeGlyph: String {
    case freestyle, breaststroke, backstroke, butterfly

    /// 海豚等级（全国游泳锻炼等级标准）的泳姿吉祥物：自由泳海豚、蛙泳蹼蛙、仰泳海獭、蝶泳蝴蝶
    var mascot: String {
        switch self {
        case .freestyle: "海豚"
        case .breaststroke: "蹼蛙"
        case .backstroke: "海獭"
        case .butterfly: "蝴蝶"
        }
    }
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
    /// 奖牌正中的徽标：图标、紧凑文字（如 "1K"、"12月"）、泳姿字标 + 项目距离、手绘线条或海峡地图剪影
    enum Emblem: Hashable {
        case symbol(String)
        case text(String)
        /// 泳姿英文双行字标 + 奥运项目距离（米）
        case glyph(BadgeGlyph, distance: Int)
        case mark(BadgeMark)
        /// 海峡 id：地图剪影（MapSilhouettes）
        case strait(String)
        /// 大洋 id：地图剪影（MapSilhouettes）
        case ocean(String)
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
    /// 内芯点缀（累计里程按金属段：铜同心圆环、金飘带）；nil 为纯徽标
    var accent: BadgeAccent? = nil

    /// 月度挑战徽章的年份与月份（id 形如 "monthly-2026-12"）；其他徽章为 nil
    var monthlyYearMonth: (year: Int, month: Int)? {
        let parts = id.split(separator: "-")
        guard category == .monthly, parts.count == 3, parts[0] == "monthly",
              let year = Int(parts[1]), let month = Int(parts[2]) else { return nil }
        return (year, month)
    }

    /// 泳姿竞速徽章的等级名："铜海豚" / "银海獭" …；其他徽章为 nil
    var strokePaceGrade: String? {
        guard case .glyph(let glyph, _) = emblem, let metal else { return nil }
        return "\(metal.gradePrefix)\(glyph.mascot)"
    }

    /// 泳姿竞速徽章的项目距离（米）；其他徽章为 nil
    var strokePaceDistance: Int? {
        guard case .glyph(_, let distance) = emblem else { return nil }
        return distance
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
            AchievementBadge(id: "all-distances", category: .record, name: "全距离制霸", detail: "10 个标准距离全部取得成绩", emblem: .symbol("checkmark"), tint: .green, form: .shield)
        ]
        // 泳姿：四式竞速按奥运距离 × 铜 / 银 / 金分档（轮廓与主色沿用四式异形）+ 全能泳士
        + strokePaceBadges
        + [
            AchievementBadge(id: "strokes-all", category: .stroke, name: "全能泳士", detail: "五种泳姿各完成至少一次训练", emblem: .mark(.oneStrokeStar), tint: .gold, form: .diamond),
            // 连续：铜 → 银 → 金 三档圆章，徽标依次是星火、新叶、骄阳；全年无休是最高荣誉，花边圆 + 飘带
            AchievementBadge(id: "streak-4", category: .streak, name: "坚持四周", detail: "连续 4 周每周至少训练一次", emblem: .symbol("flame.fill"), tint: .orange, form: .circle, metal: .bronze),
            AchievementBadge(id: "streak-12", category: .streak, name: "坚持一季", detail: "连续 12 周每周至少训练一次", emblem: .symbol("leaf.fill"), tint: .red, form: .circle, metal: .silver),
            AchievementBadge(id: "streak-26", category: .streak, name: "半载不辍", detail: "连续 26 周每周至少训练一次", emblem: .symbol("sun.max.fill"), tint: .gold, form: .circle, metal: .gold),
            AchievementBadge(id: "streak-52", category: .streak, name: "全年无休", detail: "连续 52 周每周至少训练一次", emblem: .symbol("infinity"), tint: .gold, form: .rosette, metal: .gold, accent: .ribbon),
            // 特色：公开水域圆角矩形，海峡横渡盾形（徽标是海峡地图剪影），晨泳三角（日出山峰）
            AchievementBadge(id: "open-water-first", category: .special, name: "公开水域初体验", detail: "完成第一次公开水域训练", emblem: .symbol("figure.open.water.swim"), tint: .aqua, form: .roundedRect)
        ]
        + straitBadges
        + oceanBadges
        + [
            AchievementBadge(id: "equator-loop", category: .special, name: "环绕地球", detail: "累计游泳满 40,075 公里，相当于环绕地球赤道一圈", emblem: .symbol("globe.asia.australia.fill"), tint: .blue, form: .circle),
            AchievementBadge(id: "early-bird", category: .special, name: "晨泳者", detail: "在早上 7 点前开始一次训练", emblem: .symbol("sunrise.fill"), tint: .yellow, form: .triangle)
        ]

    /// 累计里程里程碑：100 → 1,000 公里每 100 公里一档；前 3 档铜、中 3 档银、后 4 档金，
    /// 外形随段换：铜圆形配同心圆环、银八边形、金花边圆配飘带
    private static let cumulativeMilestones: [AchievementBadge] = (1...10).map { step in
        let km = step * 100
        let metal: BadgeMetal = step <= 3 ? .bronze : step <= 6 ? .silver : .gold
        let tint: BadgeTint = step <= 3 ? .teal : step <= 6 ? .pink : .gold
        let form: BadgeForm = step <= 3 ? .circle : step <= 6 ? .octagon : .rosette
        let accent: BadgeAccent? = step <= 3 ? .rings : step <= 6 ? nil : .ribbon
        return AchievementBadge(
            id: "total-\(km)k",
            category: .milestone,
            name: "\(milestoneKmName(step))公里里程碑",
            detail: "累计游泳满 \(SwimFormat.meters(km * 1_000)) 米",
            emblem: .text("\(km)K"),
            tint: tint,
            form: form,
            metal: metal,
            accent: accent
        )
    }

    /// 第 step 档的百公里数：百 / 二百 / … / 九百 / 千
    private static func milestoneKmName(_ step: Int) -> String {
        let names = ["百", "二百", "三百", "四百", "五百", "六百", "七百", "八百", "九百", "千"]
        return names[step - 1]
    }

    /// 海峡横渡徽章的主色，按最窄宽度三档：14–23 公里青、32–42 公里蓝、82–130 公里紫
    private static let straitTints: [String: BadgeTint] = [
        "gibraltar": .teal, "qiongzhou": .teal, "tsugaru": .teal, "cook": .teal,
        "catalina": .blue, "english": .blue, "northChannel": .blue, "molokai": .blue,
        "bering": .violet, "bohai": .violet, "taiwan": .violet
    ]

    /// 海峡横渡徽章（11 枚，按宽度升序）：阈值就是海峡最窄宽度
    private static let straitBadges: [AchievementBadge] = StraitCatalog.all.compactMap { strait in
        guard let tint = straitTints[strait.id] else { return nil }
        return AchievementBadge(
            id: "strait-\(strait.id)",
            category: .special,
            name: straitBadgeName(strait),
            detail: "累计游泳满 \(SwimFormat.meters(strait.widthMeters)) 米，相当于横渡\(strait.name)",
            emblem: .strait(strait.id),
            tint: tint,
            form: .shield
        )
    }

    /// 横渡徽章名去掉「海峡」二字；北海峡去掉只剩一个字，保留原名
    private static func straitBadgeName(_ strait: Strait) -> String {
        let name = strait.name
        let short = name.hasSuffix("海峡") && name.count > 3 ? String(name.dropLast(2)) : name
        return "横渡\(short)"
    }

    /// 横渡五大洋徽章的主色按洋的气质：南冰洋冰青、北冰洋极光绿、大西洋蓝、印度洋暖橙、太平洋靛紫
    private static let oceanTints: [String: BadgeTint] = [
        "southern": .aqua, "arctic": .green, "atlantic": .blue, "indian": .orange, "pacific": .violet
    ]

    /// 横渡五大洋徽章（5 枚，按横渡距离升序）：阈值就是东西横渡线的大圆距离
    private static let oceanBadges: [AchievementBadge] = OceanCatalog.all.compactMap { ocean in
        guard let tint = oceanTints[ocean.id] else { return nil }
        return AchievementBadge(
            id: "ocean-\(ocean.id)",
            category: .special,
            name: "横渡\(ocean.name)",
            detail: "累计游泳满 \(SwimFormat.meters(ocean.distanceMeters)) 米，相当于横渡\(ocean.name)",
            emblem: .ocean(ocean.id),
            tint: tint,
            form: .shield
        )
    }

    /// 泳姿竞速系列：四式各一种异形轮廓、主色与英文双行字标（沿用旧泳姿徽章的视觉）
    private struct StrokePaceSeries {
        let stroke: SwimStroke
        let glyph: BadgeGlyph
        let form: BadgeForm
        let tint: BadgeTint
        let events: [StrokePaceEvent]
    }

    /// 一个奥运项目的铜 / 银 / 金门槛（秒）
    private struct StrokePaceEvent: Hashable {
        let distanceMeters: Int
        let bronze: Double
        let silver: Double
        let gold: Double

        func threshold(for metal: BadgeMetal) -> Double {
            switch metal {
            case .bronze: bronze
            case .silver: silver
            case .gold: gold
            }
        }
    }

    /// 门槛换算：金 = 男子 50 米池三级运动员（2025 等级标准），银 = 成人男子金海豚，铜 = 银海豚。
    /// 50 / 100 米三档都有原值；200 米以上与蝶泳的业余档按三级在相邻距离的配速衰减比推算，取整到 5 秒。
    private static let strokePaceSeries: [StrokePaceSeries] = [
        StrokePaceSeries(stroke: .freestyle, glyph: .freestyle, form: .pentagon, tint: .blue, events: [
            StrokePaceEvent(distanceMeters: 50, bronze: 55, silver: 40, gold: 32),
            StrokePaceEvent(distanceMeters: 100, bronze: 118, silver: 100, gold: 70),
            StrokePaceEvent(distanceMeters: 200, bronze: 255, silver: 215, gold: 152),
            StrokePaceEvent(distanceMeters: 400, bronze: 555, silver: 470, gold: 328),
            StrokePaceEvent(distanceMeters: 800, bronze: 1140, silver: 965, gold: 675),
            StrokePaceEvent(distanceMeters: 1500, bronze: 2190, silver: 1855, gold: 1300)
        ]),
        StrokePaceSeries(stroke: .breaststroke, glyph: .breaststroke, form: .tile, tint: .green, events: [
            StrokePaceEvent(distanceMeters: 100, bronze: 125, silver: 110, gold: 85),
            StrokePaceEvent(distanceMeters: 200, bronze: 275, silver: 240, gold: 187)
        ]),
        StrokePaceSeries(stroke: .backstroke, glyph: .backstroke, form: .roundShield, tint: .violet, events: [
            StrokePaceEvent(distanceMeters: 100, bronze: 122, silver: 110, gold: 82),
            StrokePaceEvent(distanceMeters: 200, bronze: 270, silver: 240, gold: 180)
        ]),
        StrokePaceSeries(stroke: .butterfly, glyph: .butterfly, form: .deltaShield, tint: .pink, events: [
            StrokePaceEvent(distanceMeters: 100, bronze: 125, silver: 110, gold: 73),
            StrokePaceEvent(distanceMeters: 200, bronze: 280, silver: 245, gold: 164)
        ])
    ]

    /// 泳姿竞速徽章（36 枚）：逐项目、逐档（铜 → 银 → 金）展开；档位沿用海豚等级命名（铜海豚 / 银海豚 / 金海豚）
    private static let strokePaceBadges: [AchievementBadge] = strokePaceSeries.flatMap { series in
        series.events.flatMap { event in
            [BadgeMetal.bronze, .silver, .gold].map { metal in
                let threshold = event.threshold(for: metal)
                let pace = threshold / Double(event.distanceMeters) * 100
                return AchievementBadge(
                    id: strokePaceID(series.stroke, distance: event.distanceMeters, metal: metal),
                    category: .stroke,
                    name: "\(series.stroke.displayName) \(event.distanceMeters) 米\(metal.gradePrefix)\(series.glyph.mascot)",
                    detail: "\(event.distanceMeters) 米\(series.stroke.displayName)游进 \(SwimFormat.raceTime(threshold)) 秒（百米配速 \(SwimFormat.pace(pace))）",
                    emblem: .glyph(series.glyph, distance: event.distanceMeters),
                    tint: series.tint,
                    form: series.form,
                    metal: metal
                )
            }
        }
    }

    /// 泳姿竞速徽章 id：stroke-<泳姿>-<距离>-<金属>
    private static func strokePaceID(_ stroke: SwimStroke, distance: Int, metal: BadgeMetal) -> String {
        "stroke-\(stroke.rawValue)-\(distance)-\(metal.rawValue)"
    }

    /// 泳姿竞速徽章 id → 判定条件（泳姿、项目与门槛）
    private struct StrokePaceTarget {
        let stroke: SwimStroke
        let event: StrokePaceEvent
        let threshold: Double
    }

    private static let strokePaceTargets: [String: StrokePaceTarget] = {
        var targets: [String: StrokePaceTarget] = [:]
        for series in strokePaceSeries {
            for event in series.events {
                for metal in [BadgeMetal.bronze, .silver, .gold] {
                    let id = strokePaceID(series.stroke, distance: event.distanceMeters, metal: metal)
                    targets[id] = StrokePaceTarget(stroke: series.stroke, event: event, threshold: event.threshold(for: metal))
                }
            }
        }
        return targets
    }()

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
        case "streak-52":
            return streak(badge, threshold: 52, context: context)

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
            if let strait = strait(for: badge.id) {
                return cumulative(badge, threshold: strait.widthMeters, context: context)
            }
            if let ocean = ocean(for: badge.id) {
                return cumulative(badge, threshold: ocean.distanceMeters, context: context)
            }
            if let target = strokePaceTargets[badge.id] {
                return strokePace(badge, target: target, context: context)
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

    /// "strait-<id>" → 海峡；只认已在横渡徽章表里的 id
    private static func strait(for badgeID: String) -> Strait? {
        guard badgeID.hasPrefix("strait-"),
              straitTints[String(badgeID.dropFirst("strait-".count))] != nil else { return nil }
        return StraitCatalog.all.first { badgeID == "strait-\($0.id)" }
    }

    /// "ocean-<id>" → 大洋；只认已在横渡徽章表里的 id
    private static func ocean(for badgeID: String) -> OceanCrossing? {
        guard badgeID.hasPrefix("ocean-"),
              oceanTints[String(badgeID.dropFirst("ocean-".count))] != nil else { return nil }
        return OceanCatalog.all.first { badgeID == "ocean-\($0.id)" }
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

    /// 泳姿竞速：只看单一泳姿训练在该距离的最快成绩（混合泳、公开水域不计）；
    /// 分段成绩走滚动窗口，无分段需总距离恰好等于项目距离
    private static func strokePace(_ badge: AchievementBadge, target: StrokePaceTarget, context: Context) -> BadgeStatus {
        var best: Double?
        for workout in context.sorted where workout.allStrokes == [target.stroke] {
            guard let time = PersonalBestCalculator.bestEffort(for: target.event.distanceMeters, in: workout) else { continue }
            if time <= target.threshold {
                return earned(badge, at: workout.date)
            }
            best = min(best ?? .greatestFiniteMagnitude, time)
        }
        guard let best else {
            return locked(badge, progress: 0, text: "尚无成绩")
        }
        return locked(badge, progress: target.threshold / best, text: "最佳 \(SwimFormat.raceTime(best)) 秒")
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
