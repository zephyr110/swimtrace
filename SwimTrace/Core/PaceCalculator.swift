import Foundation

enum PaceCalculator {
    /// 单次训练的 50 米平均配速（秒/50米）；有分段按分段算，否则按总量折算。
    static func avgPacePer50(_ workout: WorkoutSnapshot) -> Double? {
        if let splitPace = splitsAverage(splits: workout.splits, per: 50) { return splitPace }
        guard workout.distanceMeters >= 50, workout.durationSeconds > 0 else { return nil }
        return workout.durationSeconds / (Double(workout.distanceMeters) / 50)
    }

    /// 单次训练的 100 米平均配速（秒/100米）。
    /// 有分段时按每 100 米合并求平均（不因休息断开，不足 100 米的尾段不参与）。
    static func avgPacePer100(_ workout: WorkoutSnapshot) -> Double? {
        if !workout.splits.isEmpty {
            guard let blocks = SplitGranularity.aggregated(workout.splits, to: 100, respectRest: false) else {
                return splitsAverage(splits: workout.splits, per: 100)
            }
            let full = blocks.filter { $0.distanceMeters == 100 }
            guard !full.isEmpty else { return nil }
            return full.reduce(0.0) { $0 + $1.seconds } / Double(full.count)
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
