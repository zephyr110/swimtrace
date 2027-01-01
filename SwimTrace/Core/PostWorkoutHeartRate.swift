import Foundation

/// 体能训练后心率：训练结束起 3 分钟窗口内的回落采样（HRR1 / HRR2 是常用的恢复指标，Apple Watch 也测到 3 分钟）
struct PostWorkoutHeartRate {
    struct Point: Identifiable {
        let id: Int
        let date: Date
        /// 距训练结束的秒数
        let seconds: Double
        let bpm: Int
    }

    /// 回落窗口长度（秒）
    static let window: TimeInterval = 3 * 60
    /// 图下读数档位：训练结束 / 1 分钟 / 2 分钟
    static let readingOffsets: [TimeInterval] = [0, 60, 120]
    /// 读数取离档位最近的心率点，偏差超过 30 秒视为该档位没有读数
    static let readingTolerance: TimeInterval = 30

    /// 窗口起点（训练结束）与终点
    let start: Date
    let end: Date
    let points: [Point]

    init?(workout: SwimWorkout) {
        let samples = workout.postWorkoutHeartRateSamples
            .filter { $0.elapsedSeconds >= 0 && $0.elapsedSeconds < Self.window }
            .sorted { $0.elapsedSeconds < $1.elapsedSeconds }
        guard !samples.isEmpty else { return nil }
        let anchor = workout.date.addingTimeInterval(workout.durationSeconds)
        start = anchor
        end = anchor.addingTimeInterval(Self.window)
        points = samples.enumerated().map { index, sample in
            Point(
                id: index,
                date: anchor.addingTimeInterval(sample.elapsedSeconds),
                seconds: sample.elapsedSeconds,
                bpm: sample.bpm
            )
        }
    }

    /// 训练结束 offset 秒后的心率；最近的点超出容忍范围返回 nil
    func recovery(at offset: TimeInterval) -> Int? {
        guard let nearest = points.min(by: { abs($0.seconds - offset) < abs($1.seconds - offset) }),
              abs(nearest.seconds - offset) <= Self.readingTolerance else { return nil }
        return nearest.bpm
    }
}
