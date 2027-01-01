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
            // 单遍按 100 米合并累计满块（不落中间数组），段长除不尽 100 时按总量折算
            var fullCount = 0
            var fullSeconds = 0.0
            var blockMeters = 0
            var blockSeconds = 0.0
            for split in workout.splits {
                guard split.distanceMeters > 0, 100 % split.distanceMeters == 0 else {
                    return splitsAverage(splits: workout.splits, per: 100)
                }
                if blockMeters + split.distanceMeters > 100 {
                    // 上一块是凑不满 100 米的尾段，丢弃后从这段重新起块
                    blockMeters = 0
                    blockSeconds = 0
                }
                blockMeters += split.distanceMeters
                blockSeconds += split.seconds
                if blockMeters == 100 {
                    fullCount += 1
                    fullSeconds += blockSeconds
                    blockMeters = 0
                    blockSeconds = 0
                }
            }
            guard fullCount > 0 else { return nil }
            return fullSeconds / Double(fullCount)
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
