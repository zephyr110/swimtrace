import Foundation

/// 一个 50 米分段
struct SwimSplit: Codable, Hashable {
    var distanceMeters: Int = 50
    var seconds: Double = 0
}
