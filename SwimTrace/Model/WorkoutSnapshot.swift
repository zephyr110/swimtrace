import Foundation

/// 纯值类型快照：让计算逻辑脱离 SwiftData，便于单元测试。
struct WorkoutSnapshot: Identifiable, Hashable {
    var id: UUID
    var date: Date
    var distanceMeters: Int
    var durationSeconds: Double
    var splits: [SwimSplit]
    var isOpenWater: Bool = false
    var stroke: SwimStroke = .unknown
    var activeEnergyKcal: Int? = nil
}
