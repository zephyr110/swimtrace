import Foundation

/// Apple 健康 → 泳迹 的纯映射逻辑（可单测）。
enum HealthWorkoutMapper {
    /// HKMetadataKeySwimmingStrokeStyle 原始值 → 泳姿
    static func stroke(fromHealthRaw raw: Int?) -> SwimStroke {
        switch raw {
        case 2: .freestyle
        case 3: .backstroke
        case 4: .breaststroke
        case 5: .butterfly
        case 6: .kickboard
        case 1: .medley
        default: .unknown
        }
    }

    /// HKMetadataKeySwimmingLocationType 原始值 → 是否公开水域（未知按泳池处理）
    static func isOpenWater(fromLocationRaw raw: Int?) -> Bool {
        raw == 2  // HKWorkoutSwimmingLocationType.openWater
    }

    /// 把每趟换算成分段：
    /// - 趟长就是 25 / 50 / 100 米：一趟一段，保留原生粒度，相邻趟的空档记为段前休息
    /// - 其他趟长退回 50 米口径：趟短于 50 米就整趟合并，长于 50 米就一趟拆多段
    /// - 除不尽或距离不足 50 米返回空
    static func splits(fromLaps laps: [LapInterval], totalDistance: Int) -> [SwimSplit] {
        guard !laps.isEmpty, totalDistance >= 50 else { return [] }
        let lapLength = Double(totalDistance) / Double(laps.count)
        guard lapLength > 0 else { return [] }

        if let native = SplitGranularity.all.first(where: { abs(lapLength - Double($0)) < 0.01 }) {
            return laps.enumerated().map { index, lap in
                SwimSplit(distanceMeters: native, seconds: lap.duration, restSecondsBefore: rest(before: lap, after: index > 0 ? laps[index - 1] : nil))
            }
        }

        let lapsPerSplit = 50.0 / lapLength
        if lapsPerSplit >= 1 {
            let whole = Int(lapsPerSplit.rounded())
            guard abs(lapsPerSplit - Double(whole)) < 0.01, whole >= 1, laps.count % whole == 0 else { return [] }
            var splits: [SwimSplit] = []
            var i = 0
            while i < laps.count {
                let group = laps[i..<(i + whole)]
                splits.append(SwimSplit(
                    distanceMeters: 50,
                    seconds: group.reduce(0) { $0 + $1.duration },
                    restSecondsBefore: rest(before: group.first!, after: i > 0 ? laps[i - 1] : nil)
                ))
                i += whole
            }
            return splits
        } else {
            let splitsPerLap = lapLength / 50.0
            let whole = Int(splitsPerLap.rounded())
            guard abs(splitsPerLap - Double(whole)) < 0.01, whole >= 1 else { return [] }
            var splits: [SwimSplit] = []
            for (index, lap) in laps.enumerated() {
                let restBefore = rest(before: lap, after: index > 0 ? laps[index - 1] : nil)
                for piece in 0..<whole {
                    splits.append(SwimSplit(
                        distanceMeters: 50,
                        seconds: lap.duration / Double(whole),
                        restSecondsBefore: piece == 0 ? restBefore : nil
                    ))
                }
            }
            return splits
        }
    }

    /// 上一趟结束到这一趟开始的空档（≥ 0.5 秒才算休息，贴边的转身不计）
    private static func rest(before lap: LapInterval, after previous: LapInterval?) -> Double? {
        guard let previous else { return nil }
        let gap = lap.start.timeIntervalSince(previous.end)
        guard gap >= 0.5 else { return nil }
        return (gap * 10).rounded() / 10
    }

    /// HKWorkout 关联统计值（划水总数 / 心率均值 / 动态千卡总量 / 水温均值）→ 进阶指标；缺失或越界返回 nil
    static func metrics(
        strokeSum: Double?,
        heartRateAverage: Double?,
        activeEnergySum: Double?,
        waterTemperature: Double? = nil
    ) -> HealthWorkoutMetrics {
        HealthWorkoutMetrics(
            strokeCount: positiveInt(strokeSum),
            averageHeartRate: positiveInt(heartRateAverage),
            activeEnergyKcal: positiveInt(activeEnergySum),
            waterTemperatureCelsius: temperature(waterTemperature)
        )
    }

    /// 与训练窗口 [start, end) 重叠的水温样本（Apple Watch Ultra 游泳时自动记录）→ 均值；无有效样本返回 nil
    static func averageWaterTemperature(of samples: [TemperatureSample], from start: Date, to end: Date) -> Double? {
        let values = samples
            .filter { $0.start >= start && $0.start < end }
            .map(\.value)
            .filter { $0.isFinite && (-2...45).contains($0) }
        guard !values.isEmpty else { return nil }
        return temperature(values.reduce(0, +) / Double(values.count))
    }

    /// 训练窗口 [start, end) 内的心率样本 → 相对训练开始的采样序列（按时间升序）。
    /// 30–230 之外的读数视为噪声丢弃；样本多于 maxCount 时按桶取均值降采样
    static func heartRateSeries(
        of samples: [HeartRateRawSample],
        from start: Date,
        to end: Date,
        maxCount: Int = 240
    ) -> [HeartRateSample] {
        let points = samples
            .filter { $0.start >= start && $0.start < end }
            .filter { $0.bpm.isFinite && (30...230).contains($0.bpm) }
            .sorted { $0.start < $1.start }
            .map {
                HeartRateSample(
                    elapsedSeconds: $0.start.timeIntervalSince(start),
                    bpm: Int($0.bpm.rounded())
                )
            }
        guard maxCount > 0, points.count > maxCount else { return points }
        let bucket = Int((Double(points.count) / Double(maxCount)).rounded(.up))
        return stride(from: 0, to: points.count, by: bucket).map { first in
            let slice = points[first..<min(first + bucket, points.count)]
            return HeartRateSample(
                elapsedSeconds: slice.reduce(0) { $0 + $1.elapsedSeconds } / Double(slice.count),
                bpm: slice.reduce(0) { $0 + $1.bpm } / slice.count
            )
        }
    }

    /// 训练结束后的心率回落序列：取 [end, end + 3 分钟) 窗口，用时相对训练结束
    static func postWorkoutHeartRateSeries(
        of samples: [HeartRateRawSample],
        from end: Date,
        maxCount: Int = 90
    ) -> [HeartRateSample] {
        heartRateSeries(of: samples, from: end, to: end.addingTimeInterval(PostWorkoutHeartRate.window), maxCount: maxCount)
    }

    private static func positiveInt(_ value: Double?) -> Int? {
        guard let value, value.isFinite, value > 0 else { return nil }
        let rounded = Int(value.rounded())
        return rounded > 0 ? rounded : nil
    }

    private static func temperature(_ value: Double?) -> Double? {
        guard let value, value.isFinite, (-2...45).contains(value) else { return nil }
        return (value * 10).rounded() / 10
    }
}

/// Apple 健康的一趟（lap）：起止时刻，相邻两趟之间的空档是池边休息
struct LapInterval: Equatable {
    var start: Date
    var end: Date
    var duration: Double { end.timeIntervalSince(start) }
}

/// Apple 健康的水温样本（摄入时已换算成 °C）
struct TemperatureSample: Equatable {
    var start: Date
    var value: Double
}

/// Apple 健康的心率样本（次/分）
struct HeartRateRawSample: Equatable {
    var start: Date
    var bpm: Double
}

/// Apple 健康导入的进阶指标
struct HealthWorkoutMetrics: Equatable {
    var strokeCount: Int?
    var averageHeartRate: Int?
    var activeEnergyKcal: Int?
    var waterTemperatureCelsius: Double? = nil
}
