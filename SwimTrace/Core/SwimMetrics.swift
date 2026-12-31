import Foundation

/// 由划水次数与用时推算的游泳进阶指标。
enum SwimMetrics {
    /// 划水频率（次/分）
    static func strokeRate(strokes: Int?, durationSeconds: Double) -> Int? {
        guard let strokes, strokes > 0, durationSeconds > 0 else { return nil }
        return Int((Double(strokes) / durationSeconds * 60).rounded())
    }

    /// SWOLF = 每趟平均用时（秒）+ 每趟平均划水次数；公开水域或不足一趟返回 nil
    static func swolf(
        strokes: Int?,
        durationSeconds: Double,
        distanceMeters: Int,
        poolLengthMeters: Int
    ) -> Int? {
        guard let strokes, strokes > 0, durationSeconds > 0,
              poolLengthMeters > 0, distanceMeters >= poolLengthMeters else { return nil }
        let lengths = Double(distanceMeters) / Double(poolLengthMeters)
        return Int((durationSeconds / lengths + Double(strokes) / lengths).rounded())
    }
}
