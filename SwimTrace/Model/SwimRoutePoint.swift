import Foundation
import CoreLocation

/// 公开水域轨迹点（SwiftData 里按 Codable 数组存）
struct SwimRoutePoint: Codable, Hashable {
    var latitude: Double
    var longitude: Double
    /// 距训练开始的秒数
    var elapsedSeconds: Double = 0

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}
