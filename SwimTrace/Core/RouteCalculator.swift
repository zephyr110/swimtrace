import Foundation

/// 轨迹包围盒（地图取景用）
struct RouteBoundingBox: Equatable {
    var centerLat: Double
    var centerLon: Double
    var latDelta: Double
    var lonDelta: Double
}

/// 轨迹的几何计算：大圆距离累加与包围盒（纯逻辑，可单测）
enum RouteCalculator {
    /// 轨迹总里程（米）：相邻点大圆距离累加后取整
    static func distanceMeters(of route: [SwimRoutePoint]) -> Int {
        guard route.count > 1 else { return 0 }
        var total = 0.0
        for index in 1..<route.count {
            total += haversineMeters(route[index - 1], route[index])
        }
        return Int(total.rounded())
    }

    /// 两点间大圆距离（米）
    static func haversineMeters(_ a: SwimRoutePoint, _ b: SwimRoutePoint) -> Double {
        let earthRadius = 6_371_000.0
        let lat1 = a.latitude * .pi / 180
        let lat2 = b.latitude * .pi / 180
        let dLat = lat2 - lat1
        let dLon = (b.longitude - a.longitude) * .pi / 180
        let h = sin(dLat / 2) * sin(dLat / 2) + cos(lat1) * cos(lat2) * sin(dLon / 2) * sin(dLon / 2)
        return 2 * earthRadius * asin(min(1, sqrt(h)))
    }

    /// 轨迹包围盒；空轨迹返回 nil。单点也给最小跨度，避免地图缩到无意义
    static func boundingBox(of route: [SwimRoutePoint]) -> RouteBoundingBox? {
        guard let first = route.first else { return nil }
        var minLat = first.latitude
        var maxLat = first.latitude
        var minLon = first.longitude
        var maxLon = first.longitude
        for point in route.dropFirst() {
            minLat = min(minLat, point.latitude)
            maxLat = max(maxLat, point.latitude)
            minLon = min(minLon, point.longitude)
            maxLon = max(maxLon, point.longitude)
        }
        return RouteBoundingBox(
            centerLat: (minLat + maxLat) / 2,
            centerLon: (minLon + maxLon) / 2,
            latDelta: max(maxLat - minLat, 0.0008),
            lonDelta: max(maxLon - minLon, 0.0008)
        )
    }
}
