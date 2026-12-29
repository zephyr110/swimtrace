import Foundation

/// 配速计算：50 / 100 米平均配速。
enum PaceCalculator {
    /// 单次训练的 50 米平均配速（秒/50米）；有分段按分段算，否则按总量折算。
    static func avgPacePer50(_ workout: WorkoutSnapshot) -> Double? {
        if let splitPace = splitsAverage(splits: workout.splits, per: 50) { return splitPace }
        guard workout.distanceMeters >= 50, workout.durationSeconds > 0 else { return nil }
        return workout.durationSeconds / (Double(workout.distanceMeters) / 50)
    }

    /// 单次训练的 100 米平均配速（秒/100米）。
    /// 有分段时按连续两个 50 米分段配对求平均（不足 100 米的尾段不参与）。
    static func avgPacePer100(_ workout: WorkoutSnapshot) -> Double? {
        if !workout.splits.isEmpty {
            let splits = workout.splits
            guard splits.count >= 2 else { return nil }
            var total = 0.0
            var count = 0
            var i = 0
            while i + 1 < splits.count {
                total += splits[i].seconds + splits[i + 1].seconds
                count += 1
                i += 2
            }
            return total / Double(count)
        }
        guard workout.distanceMeters >= 100, workout.durationSeconds > 0 else { return nil }
        return workout.durationSeconds / (Double(workout.distanceMeters) / 100)
    }

    private static func splitsAverage(splits: [SwimSplit], per: Int) -> Double? {
        let totalDistance = splits.reduce(0) { $0 + $1.distanceMeters }
        let totalSeconds = splits.reduce(0.0) { $0 + $1.seconds }
        guard totalDistance >= per, totalSeconds > 0 else { return nil }
        return totalSeconds / (Double(totalDistance) / Double(per))
    }
}
