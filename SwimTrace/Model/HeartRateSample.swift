import Foundation

/// 训练过程中的心率采样点（SwiftData 里按 Codable 数组存）
struct HeartRateSample: Codable, Hashable {
    /// 距训练开始的秒数
    var elapsedSeconds: Double = 0
    /// 次/分
    var bpm: Int = 0
}
