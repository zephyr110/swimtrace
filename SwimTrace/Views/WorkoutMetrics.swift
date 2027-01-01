import SwiftUI

/// 训练详情指标（对齐健身 App 的彩色大数值网格）：用时黄 / 距离蓝 / 配速青 / 心率橙红 / 千卡粉 / 泳池紫 / 划水绿；
/// 详情页指标表与分享海报共用同一份取数与条件
enum WorkoutMetrics {
    static func detail(for workout: SwimWorkout, includesDistance: Bool = true) -> [StatMetric] {
        var items: [StatMetric] = []
        items.append(StatMetric(
            title: "用时",
            value: SwimFormat.durationLong(workout.durationSeconds),
            color: Theme.metricTime
        ))
        if includesDistance {
            items.append(StatMetric(
                title: "距离",
                value: SwimFormat.meters(workout.distanceMeters),
                unit: "米",
                color: Theme.metricDistance
            ))
        }
        let pace = PaceCalculator.avgPacePer100(workout.snapshot)
        items.append(StatMetric(
            title: "平均配速",
            value: pace.map { SwimFormat.pace($0) } ?? "—",
            unit: pace == nil ? nil : "/100米",
            color: Theme.metricPace
        ))
        if let heartRate = workout.averageHeartRate {
            items.append(StatMetric(
                title: "平均心率",
                value: "\(heartRate)",
                unit: "次/分",
                color: Theme.metricHeartRate
            ))
        }
        if let kcal = workout.activeEnergyKcal {
            items.append(StatMetric(title: "动态千卡", value: "\(kcal)", unit: "千卡", color: Theme.movePink))
        }
        // 圈数 / 泳池长度只有泳池训练才有（公开水域的 poolLengthMeters 存 0）
        if !workout.isOpenWater, workout.poolLengthMeters > 0 {
            let laps = Int((Double(workout.distanceMeters) / Double(workout.poolLengthMeters)).rounded())
            items.append(StatMetric(title: "圈数", value: "\(laps)", color: Theme.metricPool))
            items.append(StatMetric(
                title: "泳池长度",
                value: "\(workout.poolLengthMeters)",
                unit: "米",
                color: Theme.metricPool
            ))
        }
        if let strokes = workout.strokeCount {
            items.append(StatMetric(
                title: "划水次数",
                value: SwimFormat.meters(strokes),
                unit: "次",
                color: Theme.exerciseGreen
            ))
        }
        if let rate = SwimMetrics.strokeRate(strokes: workout.strokeCount, durationSeconds: workout.durationSeconds) {
            items.append(StatMetric(title: "划水频率", value: "\(rate)", unit: "次/分", color: Theme.exerciseGreen))
        }
        if let swolf = SwimMetrics.swolf(
            strokes: workout.strokeCount,
            durationSeconds: workout.durationSeconds,
            distanceMeters: workout.distanceMeters,
            poolLengthMeters: workout.poolLengthMeters
        ) {
            items.append(StatMetric(title: "SWOLF", value: "\(swolf)", color: Theme.exerciseGreen))
        }
        // °C 作为单位排小号字，与“次/分”等指标一致
        if let water = workout.waterTemperatureCelsius {
            items.append(StatMetric(
                title: "水温",
                value: SwimFormat.temperatureValue(water),
                unit: "°C",
                color: Theme.metricDistance
            ))
        }
        if let air = workout.airTemperatureCelsius {
            items.append(StatMetric(
                title: "气温",
                value: SwimFormat.temperatureValue(air),
                unit: "°C",
                color: Theme.metricTime
            ))
        }
        return items
    }
}
