import Foundation

/// 耗能评级：把周期内动态千卡折成日均来评档。
/// 每 143 千卡/天升一个级别（WHO 建议的每周 150 分钟中等强度 ≈ 1,000 千卡/周），级别内再均分三档，共 4 级别 12 档
enum EnergyRating {
    /// 评级级别，从低到高
    enum Level: Int, CaseIterable, Comparable {
        case easy, moderate, hard, allOut

        static func < (lhs: Level, rhs: Level) -> Bool { lhs.rawValue < rhs.rawValue }

        var name: String {
            switch self {
            case .easy: "轻松"
            case .moderate: "适中"
            case .hard: "困难"
            case .allOut: "竭尽全力"
            }
        }
    }

    /// 评级档位（4 级别 × 3 档），从低到高
    enum Tier: Int, CaseIterable, Comparable {
        case easy1, easy2, easy3
        case moderate1, moderate2, moderate3
        case hard1, hard2, hard3
        case allOut1, allOut2, allOut3

        init(level: Level, step: Int) {
            self = Tier(rawValue: level.rawValue * 3 + (step - 1)) ?? .easy1
        }

        static func < (lhs: Tier, rhs: Tier) -> Bool { lhs.rawValue < rhs.rawValue }

        var level: Level { Level(rawValue: rawValue / 3) ?? .easy }

        /// 级别内的第几档 1...3
        var step: Int { rawValue % 3 + 1 }

        /// 纯文本档位名，如 轻松第 3 档；界面上的带圈数字由视图自绘（圆圈不靠字体自带字形）
        var name: String { "\(level.name)第 \(step) 档" }

        /// 该档日均千卡下限：12 档平分 0 起、每级别 143 千卡/天
        var dailyFloorKcal: Int { Int((Double(rawValue) * 143 / 3).rounded()) }

        var next: Tier? { Tier(rawValue: rawValue + 1) }
    }

    static func tier(forDailyKcal daily: Double) -> Tier {
        Tier.allCases.last { daily >= Double($0.dailyFloorKcal) } ?? .easy1
    }

    /// 某周期的耗能评级快照
    struct Snapshot: Identifiable {
        let period: GoalPeriod
        /// 周期内动态千卡合计（只算填了千卡的训练）
        let kcal: Int
        /// 周期已过天数（含今天，至少 1）
        let days: Int
        /// 带千卡数据的训练次数
        let count: Int

        var id: String { period.id }

        var dailyKcal: Double { Double(kcal) / Double(max(days, 1)) }

        var tier: Tier { EnergyRating.tier(forDailyKcal: dailyKcal) }

        /// 升到下一档还差的千卡总量（顶档为 nil）
        var kcalToNextTier: Int? {
            guard let next = tier.next else { return nil }
            return max(0, next.dailyFloorKcal * max(days, 1) - kcal)
        }
    }

    /// 周期耗能快照；周期内没有一条带千卡数据的训练返回 nil
    static func snapshot(
        for period: GoalPeriod,
        workouts: [WorkoutSnapshot],
        now: Date = Date(),
        calendar: Calendar = GoalCalculator.makeCalendar()
    ) -> Snapshot? {
        let interval = GoalCalculator.interval(for: period, containing: now, calendar: calendar)
        let kcalList = workouts
            .filter { $0.date >= interval.start && $0.date < interval.end }
            .compactMap(\.activeEnergyKcal)
            .filter { $0 > 0 }
        guard !kcalList.isEmpty else { return nil }
        let elapsed = calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: interval.start),
            to: calendar.startOfDay(for: now)
        ).day ?? 0
        return Snapshot(
            period: period,
            kcal: kcalList.reduce(0, +),
            days: max(elapsed + 1, 1),
            count: kcalList.count
        )
    }
}

/// 手动改过的耗能评级：按周期存 UserDefaults，没存过就按数据自动评定
enum EnergyRatingManual {
    private static let storageKey = "energyRatingManual"

    static func load(from defaults: UserDefaults = .standard) -> [GoalPeriod: EnergyRating.Tier] {
        guard let raw = defaults.dictionary(forKey: storageKey) as? [String: Int] else { return [:] }
        var result: [GoalPeriod: EnergyRating.Tier] = [:]
        for (periodKey, tierRaw) in raw {
            guard let period = GoalPeriod(rawValue: periodKey), let tier = EnergyRating.Tier(rawValue: tierRaw) else { continue }
            result[period] = tier
        }
        return result
    }

    static func save(_ overrides: [GoalPeriod: EnergyRating.Tier], to defaults: UserDefaults = .standard) {
        let raw = Dictionary(uniqueKeysWithValues: overrides.map { ($0.key.rawValue, $0.value.rawValue) })
        defaults.set(raw, forKey: storageKey)
    }
}
