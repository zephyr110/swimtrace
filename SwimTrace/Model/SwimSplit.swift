import Foundation

/// 一个分段：默认 50 米，也可能按 100 / 25 米录入或来自 Apple 健康的原生趟长
struct SwimSplit: Codable, Hashable {
    var distanceMeters: Int = 50
    var seconds: Double = 0
    /// 本段开始前在池边休息的秒数（来自 Apple 健康相邻趟的间隔）；nil 表示没有休息数据
    var restSecondsBefore: Double? = nil
}
