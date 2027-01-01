import Foundation
import CoreLocation

/// 泳池训练的场馆位置：名称 + 地址 + 坐标，由表单的游泳馆选择器写入
struct PoolVenue: Codable, Hashable {
    var name: String
    var address: String = ""
    var latitude: Double
    var longitude: Double

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}
