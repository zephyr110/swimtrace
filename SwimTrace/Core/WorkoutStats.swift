import Foundation

/// 区间汇总与活跃度统计
enum WorkoutStats {
    struct Summary {
        var count: Int = 0
        var distanceMeters: Int = 0
        var durationSeconds: Double = 0

        /// 汇总平均配速（每 100 米）
        var avgPacePer100: Double? {
            guard distanceMeters > 0, durationSeconds > 0 else { return nil }
            return durationSeconds / Double(distanceMeters) * 100
        }
    }

    /// 统计落在区间（左闭右开）内的训练
    static func summary(of workouts: [WorkoutSnapshot], in interval: DateInterval) -> Summary {
        totals(of: workouts.filter { $0.date >= interval.start && $0.date < interval.end })
    }

    static func totals(of workouts: [WorkoutSnapshot]) -> Summary {
        var summary = Summary()
        for w in workouts {
            summary.count += 1
            summary.distanceMeters += w.distanceMeters
            summary.durationSeconds += w.durationSeconds
        }
        return summary
    }

    /// 区间（左闭右开）内有训练的天数
    static func activeDays(
        of workouts: [WorkoutSnapshot],
        in interval: DateInterval,
        calendar: Calendar = GoalCalculator.makeCalendar()
    ) -> Int {
        let days = workouts
            .filter { $0.date >= interval.start && $0.date < interval.end }
            .map { calendar.startOfDay(for: $0.date) }
        return Set(days).count
    }

    struct WeekdayTotal: Equatable {
        var count: Int = 0
        var distanceMeters: Int = 0
    }

    /// 按周一到周日（下标 0...6）汇总训练次数与里程
    static func weekdayTotals(
        of workouts: [WorkoutSnapshot],
        calendar: Calendar = GoalCalculator.makeCalendar()
    ) -> [WeekdayTotal] {
        var totals = Array(repeating: WeekdayTotal(), count: 7)
        for w in workouts {
            // Calendar 的 weekday 周日为 1，换算成周一起始的 0...6
            let index = (calendar.component(.weekday, from: w.date) + 5) % 7
            totals[index].count += 1
            totals[index].distanceMeters += w.distanceMeters
        }
        return totals
    }

    /// 连续训练周数（周一开始）。本周还没练则从上周起算，遇到空周即停。
    static func consecutiveWeekStreak(
        of workouts: [WorkoutSnapshot],
        now: Date = Date(),
        calendar: Calendar = GoalCalculator.makeCalendar()
    ) -> Int {
        guard let currentStart = calendar.dateInterval(of: .weekOfYear, for: now)?.start else { return 0 }
        let activeWeeks = Set(workouts.compactMap { calendar.dateInterval(of: .weekOfYear, for: $0.date)?.start })
        var cursor = currentStart
        if !activeWeeks.contains(cursor) {
            guard let previous = calendar.date(byAdding: .weekOfYear, value: -1, to: cursor) else { return 0 }
            cursor = previous
        }
        var count = 0
        while activeWeeks.contains(cursor) {
            count += 1
            guard let previous = calendar.date(byAdding: .weekOfYear, value: -1, to: cursor) else { break }
            cursor = previous
        }
        return count
    }
}
