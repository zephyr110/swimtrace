import Foundation

/// 训练心率曲线的取数：详情卡、心率详情大窗与分享海报共用同一份点、峰值、均值与时间轴
struct HeartRateChartData {
    struct Point: Identifiable {
        let id: Int
        let date: Date
        let bpm: Int
    }

    /// 图表时间轴起点（训练开始）与终点
    let start: Date
    let end: Date
    let points: [Point]
    let peak: Point?
    /// 记录的均值优先，没有时退回样本均值（与指标网格的“平均心率”同口径）
    let average: Double

    init(workout: SwimWorkout) {
        let samples = workout.heartRateSamples
        points = samples.enumerated().map { index, sample in
            Point(id: index, date: workout.date.addingTimeInterval(sample.elapsedSeconds), bpm: sample.bpm)
        }
        peak = points.max { $0.bpm < $1.bpm }
        if let average = workout.averageHeartRate {
            self.average = Double(average)
        } else {
            self.average = Double(samples.reduce(0) { $0 + $1.bpm }) / Double(max(1, samples.count))
        }
        start = workout.date
        let lastElapsed = samples.last?.elapsedSeconds ?? 0
        end = workout.date.addingTimeInterval(max(workout.durationSeconds, lastElapsed, 1))
    }

    /// 离 date 最近的心率点（点选读数用）
    func nearestPoint(to date: Date) -> Point? {
        points.min { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) }
    }
}
