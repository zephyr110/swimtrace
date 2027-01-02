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
    /// 多泳姿训练的全部泳姿；空表示旧快照或未知
    var strokes: [SwimStroke] = []
    var activeEnergyKcal: Int? = nil
    /// 划水次数（可空）
    var strokeCount: Int? = nil
    /// 平均心率（次/分，可空）
    var averageHeartRate: Int? = nil

    /// 训练包含的泳姿（旧快照只有 stroke 时退回单泳姿）
    var allStrokes: [SwimStroke] {
        if !strokes.isEmpty { return strokes }
        return stroke == .unknown ? [] : [stroke]
    }
}
