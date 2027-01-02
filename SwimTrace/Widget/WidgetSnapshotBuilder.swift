import Foundation

/// 把训练快照压成小组件用的稀疏日汇总（纯函数，可单测）
enum WidgetSnapshotBuilder {
    /// 下界取今年 1 月 1 日与本周一里更早的那个：周跨年（如 1 月 1 日周五）时周目标还要算到去年 12 月
    static func build(
        workouts: [WorkoutSnapshot],
        goals: WidgetGoals,
        now: Date = Date(),
        calendar: Calendar = GoalCalculator.makeCalendar()
    ) -> WidgetSnapshot {
        let yearStart = GoalCalculator.interval(for: .year, containing: now, calendar: calendar).start
        let weekStart = GoalCalculator.interval(for: .week, containing: now, calendar: calendar).start
        let lowerBound = min(yearStart, weekStart)

        struct Accumulator {
            var distance = 0
            var count = 0
            var duration = 0.0
            var strokes: Int?
            var heartRateWeightedSum = 0.0
            var heartRateWeight = 0.0
            var heartRatePlainSum = 0
            var heartRateCount = 0
        }
        var byDay: [String: Accumulator] = [:]
        for workout in workouts where workout.date >= lowerBound {
            let key = WidgetDayTotal.key(for: workout.date, calendar: calendar)
            var acc = byDay[key] ?? Accumulator()
            acc.distance += workout.distanceMeters
            acc.count += 1
            acc.duration += workout.durationSeconds
            if let strokes = workout.strokeCount {
                acc.strokes = (acc.strokes ?? 0) + strokes
            }
            if let hr = workout.averageHeartRate {
                let weight = max(workout.durationSeconds, 0)
                acc.heartRateWeightedSum += Double(hr) * weight
                acc.heartRateWeight += weight
                acc.heartRatePlainSum += hr
                acc.heartRateCount += 1
            }
            byDay[key] = acc
        }

        let days: [WidgetDayTotal] = byDay.keys.sorted().compactMap { key in
            guard let acc = byDay[key] else { return nil }
            let averageHeartRate: Int?
            if acc.heartRateCount == 0 {
                averageHeartRate = nil
            } else if acc.heartRateWeight > 0 {
                averageHeartRate = Int((acc.heartRateWeightedSum / acc.heartRateWeight).rounded())
            } else {
                // 心率选中的训练时长都为 0 时退化成简单平均
                averageHeartRate = Int((Double(acc.heartRatePlainSum) / Double(acc.heartRateCount)).rounded())
            }
            return WidgetDayTotal(
                day: key,
                distanceMeters: acc.distance,
                count: acc.count,
                durationSeconds: acc.duration,
                strokeCount: acc.strokes,
                averageHeartRate: averageHeartRate
            )
        }
        return WidgetSnapshot(generatedAt: now, goals: goals, days: days)
    }
}
