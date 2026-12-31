import Foundation
import SwiftData

enum WorkoutSource: String, Codable {
    case manual
    case appleHealth
}

/// 一条游泳训练记录。
/// 为兼容 CloudKit：所有属性带默认值，不使用 unique 约束。
@Model
final class SwimWorkout {
    var id: UUID = UUID()
    var date: Date = Date()
    var distanceMeters: Int = 0
    var durationSeconds: Double = 0
    var poolLengthMeters: Int = 50
    var strokeRaw: String = SwimStroke.freestyle.rawValue
    /// 每 50 米分段（可空：无分段的训练只参与“整次恰好等于 D”的最速候选）
    var splits: [SwimSplit] = []
    /// 公开水域：没有泳池长度与分段，可带 GPS 轨迹
    var isOpenWater: Bool = false
    /// 公开水域 GPS 轨迹（泳池训练为空）
    var route: [SwimRoutePoint] = []
    /// 进阶指标（可空）：划水次数 / 平均心率（次/分）/ 动态千卡 / 水温 / 气温（°C）
    var strokeCount: Int?
    var averageHeartRate: Int?
    var activeEnergyKcal: Int?
    var waterTemperatureCelsius: Double?
    var airTemperatureCelsius: Double?
    var notes: String = ""
    var sourceRaw: String = WorkoutSource.manual.rawValue
    /// 来自 Apple 健康时记录 HKWorkout 的 UUID，用于去重
    var healthKitUUID: UUID?
    var createdAt: Date = Date()

    init(
        id: UUID = UUID(),
        date: Date = Date(),
        distanceMeters: Int,
        durationSeconds: Double,
        poolLengthMeters: Int = 50,
        stroke: SwimStroke = .freestyle,
        splits: [SwimSplit] = [],
        isOpenWater: Bool = false,
        route: [SwimRoutePoint] = [],
        strokeCount: Int? = nil,
        averageHeartRate: Int? = nil,
        activeEnergyKcal: Int? = nil,
        waterTemperatureCelsius: Double? = nil,
        airTemperatureCelsius: Double? = nil,
        notes: String = "",
        source: WorkoutSource = .manual,
        healthKitUUID: UUID? = nil
    ) {
        self.id = id
        self.date = date
        self.distanceMeters = distanceMeters
        self.durationSeconds = durationSeconds
        self.poolLengthMeters = poolLengthMeters
        self.strokeRaw = stroke.rawValue
        self.splits = splits
        self.isOpenWater = isOpenWater
        self.route = route
        self.strokeCount = strokeCount
        self.averageHeartRate = averageHeartRate
        self.activeEnergyKcal = activeEnergyKcal
        self.waterTemperatureCelsius = waterTemperatureCelsius
        self.airTemperatureCelsius = airTemperatureCelsius
        self.notes = notes
        self.sourceRaw = source.rawValue
        self.healthKitUUID = healthKitUUID
        self.createdAt = Date()
    }

    var stroke: SwimStroke {
        get { SwimStroke(rawValue: strokeRaw) ?? .unknown }
        set { strokeRaw = newValue.rawValue }
    }

    var source: WorkoutSource { WorkoutSource(rawValue: sourceRaw) ?? .manual }

    var snapshot: WorkoutSnapshot {
        WorkoutSnapshot(
            id: id,
            date: date,
            distanceMeters: distanceMeters,
            durationSeconds: durationSeconds,
            splits: splits,
            isOpenWater: isOpenWater,
            stroke: stroke,
            activeEnergyKcal: activeEnergyKcal
        )
    }
}
