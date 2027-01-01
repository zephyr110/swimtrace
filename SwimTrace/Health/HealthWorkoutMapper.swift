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

    /// 把“每趟时长”换算成每 50 米分段。
    /// - 25 米池：每 2 趟合一段；100 米池：每趟拆 2 段
    /// - 50 米池：1 趟 1 段
    /// - 除不尽或距离不足 50 米返回空
    static func splits(fromLapDurations durations: [Double], totalDistance: Int) -> [SwimSplit] {
        guard !durations.isEmpty, totalDistance >= 50 else { return [] }
        let lapLength = Double(totalDistance) / Double(durations.count)
        guard lapLength > 0 else { return [] }

        let lapsPerSplit = 50.0 / lapLength
        if lapsPerSplit >= 1 {
            let whole = Int(lapsPerSplit.rounded())
            guard abs(lapsPerSplit - Double(whole)) < 0.01, whole >= 1 else { return [] }
            guard durations.count % whole == 0 else { return [] }
            var splits: [SwimSplit] = []
            var i = 0
            while i < durations.count {
                let seconds = durations[i..<(i + whole)].reduce(0, +)
                splits.append(SwimSplit(distanceMeters: 50, seconds: seconds))
                i += whole
            }
            return splits
        } else {
            let splitsPerLap = lapLength / 50.0
            let whole = Int(splitsPerLap.rounded())
            guard abs(splitsPerLap - Double(whole)) < 0.01, whole >= 1 else { return [] }
            return durations.flatMap { duration in
                Array(repeating: SwimSplit(distanceMeters: 50, seconds: duration / Double(whole)), count: whole)
            }
        }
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
