import Foundation

/// 小组件用的目标副本（App 的目标表是 SwiftData 模型，小组件进程读不到）
struct WidgetGoals: Codable, Equatable {
    var weeklyMeters: Int
    var monthlyMeters: Int
    var yearlyMeters: Int

    static let zero = WidgetGoals(weeklyMeters: 0, monthlyMeters: 0, yearlyMeters: 0)
}

/// 某一天有训练的汇总；只在有训练的日子出现
struct WidgetDayTotal: Codable, Equatable {
    /// 本地日期 "2026-12-31"（字符串键跨时区/旅行不漂移）
    var day: String
    var distanceMeters: Int
    var count: Int
    var durationSeconds: Double
    /// 各次训练划水次数之和；都没有为 nil
    var strokeCount: Int?
    /// 平均心率：按训练时长加权；都没测为 nil
    var averageHeartRate: Int?

    static func key(for date: Date, calendar: Calendar) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// 该日零点（按传入的 calendar 还原）
    func date(calendar: Calendar) -> Date? {
        let parts = day.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }
}

/// 小组件的全部数据：目标 + 自今年年初（本周跨年时提前到本周一）以来有训练的日子
struct WidgetSnapshot: Codable, Equatable {
    static let currentVersion = 1

    var version: Int = WidgetSnapshot.currentVersion
    var generatedAt: Date
    var goals: WidgetGoals
    /// 稀疏升序，只含有训练的日子
    var days: [WidgetDayTotal]

    /// generatedAt 不参与比较：每次刷新都是新时间，否则时间线永远重载
    static func == (lhs: WidgetSnapshot, rhs: WidgetSnapshot) -> Bool {
        lhs.version == rhs.version && lhs.goals == rhs.goals && lhs.days == rhs.days
    }
}

extension WidgetSnapshot {
    /// 把有训练日还原成 WorkoutSnapshot（每天一条）：GoalCalculator / MonthGrid 只用到日期与里程
    func rebuiltWorkouts(calendar: Calendar) -> [WorkoutSnapshot] {
        days.compactMap { total in
            guard let date = total.date(calendar: calendar) else { return nil }
            return WorkoutSnapshot(
                id: UUID(),
                date: date,
                distanceMeters: total.distanceMeters,
                durationSeconds: total.durationSeconds,
                splits: []
            )
        }
    }

    /// 占位与预览用的示例快照
    static func sample(now: Date = Date(), calendar: Calendar = GoalCalculator.makeCalendar()) -> WidgetSnapshot {
        let today = calendar.startOfDay(for: now)
        let plan: [(daysAgo: Int, meters: Int, seconds: Double, strokeCount: Int?, hr: Int?)] = [
            (0, 2000, 2460, 1140, 136),
            (1, 1500, 1890, 880, 132),
            (2, 900, 1140, nil, 128),
            (3, 600, 780, 360, nil),
        ]
        let workouts: [WorkoutSnapshot] = plan.compactMap { item in
            guard let day = calendar.date(byAdding: .day, value: -item.daysAgo, to: today) else { return nil }
            let date = calendar.date(byAdding: .hour, value: 7, to: day) ?? day
            return WorkoutSnapshot(
                id: UUID(),
                date: date,
                distanceMeters: item.meters,
                durationSeconds: item.seconds,
                splits: [],
                strokeCount: item.strokeCount,
                averageHeartRate: item.hr
            )
        }
        return WidgetSnapshotBuilder.build(
            workouts: workouts,
            goals: WidgetGoals(weeklyMeters: 5000, monthlyMeters: 20000, yearlyMeters: 120000),
            now: now,
            calendar: calendar
        )
    }
}
