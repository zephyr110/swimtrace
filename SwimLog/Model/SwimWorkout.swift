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
    /// 每 50 米分段（可空：无分段的训练只参与「整次恰好等于 D」的最速候选）
    var splits: [SwimSplit] = []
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
            splits: splits
        )
    }
}
