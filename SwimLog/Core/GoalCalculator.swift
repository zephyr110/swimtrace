import Foundation

enum GoalPeriod: String, CaseIterable, Identifiable {
    case week
    case month
    case year

    var id: String { rawValue }

    /// 环上的短名
    var shortTitle: String {
        switch self {
        case .week: "周"
        case .month: "月"
        case .year: "年"
        }
    }

    var title: String {
        switch self {
        case .week: "本周"
        case .month: "本月"
        case .year: "今年"
        }
    }

    var component: Calendar.Component {
        switch self {
        case .week: .weekOfYear
        case .month: .month
        case .year: .year
        }
    }
}

struct GoalProgress {
    var period: GoalPeriod
    var goalMeters: Int
    var currentMeters: Int
    var interval: DateInterval

    var isSet: Bool { goalMeters > 0 }

    /// 0...1 封顶，用于圆环
    var fraction: Double {
        guard goalMeters > 0 else { return 0 }
        return min(1, Double(currentMeters) / Double(goalMeters))
    }

    var ratio: Double {
        guard goalMeters > 0 else { return 0 }
        return Double(currentMeters) / Double(goalMeters)
    }

    var remainingMeters: Int { max(0, goalMeters - currentMeters) }
}

enum GoalCalculator {
    /// 周从周一开始（中文习惯）
    static func makeCalendar() -> Calendar {
        var c = Calendar.autoupdatingCurrent
        c.firstWeekday = 2
        return c
    }

    static func interval(for period: GoalPeriod, containing date: Date, calendar: Calendar) -> DateInterval {
        calendar.dateInterval(of: period.component, for: date) ?? DateInterval(start: date, duration: 0)
    }

    /// 当前周期内的累计里程（区间为左闭右开）
    static func progress(
        for period: GoalPeriod,
        goalMeters: Int,
        workouts: [WorkoutSnapshot],
        now: Date = Date(),
        calendar: Calendar = GoalCalculator.makeCalendar()
    ) -> GoalProgress {
        let interval = interval(for: period, containing: now, calendar: calendar)
        let total = workouts.reduce(0) { sum, w in
            sum + (w.date >= interval.start && w.date < interval.end ? w.distanceMeters : 0)
        }
        return GoalProgress(period: period, goalMeters: goalMeters, currentMeters: total, interval: interval)
    }

    /// 周期剩余天数（含今天）
    static func daysRemaining(
        in interval: DateInterval,
        now: Date = Date(),
        calendar: Calendar = GoalCalculator.makeCalendar()
    ) -> Int {
        let today = calendar.startOfDay(for: now)
        let end = calendar.startOfDay(for: interval.end)
        return max(0, calendar.dateComponents([.day], from: today, to: end).day ?? 0)
    }
}
