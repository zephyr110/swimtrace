import Foundation

/// 真实海峡与最窄横渡线
struct Strait: Identifiable, Equatable {
    let id: String
    let name: String
    /// 最窄处宽度（米）
    let widthMeters: Int
    /// 最窄处横渡线：两端是真实岬角 / 渡口，中间是弧线
    let route: [SwimRoutePoint]

    /// "19.5"；整公里不带小数
    var widthKilometersText: String {
        widthMeters % 1000 == 0 ? "\(widthMeters / 1000)" : String(format: "%.1f", Double(widthMeters) / 1000)
    }
}

/// 周期里程换算出的一次横渡
struct StraitCrossing: Equatable {
    let strait: Strait
    /// 横渡次数（里程 ÷ 最窄宽度，可为小数）
    let count: Double

    /// 保留一位小数："1.1" / "1.0"
    var countText: String {
        String(format: "%.1f", count)
    }
}

enum StraitCatalog {
    /// 按最窄宽度升序；横渡线两端间距与最窄宽度一致
    static let all: [Strait] = [
        Strait(
            id: "bosphorus", name: "博斯普鲁斯海峡", widthMeters: 700,
            route: curve(
                from: (lat: 41.0858, lon: 29.0563), to: (lat: 41.0834, lon: 29.0640),  // Rumelihisarı ↔ Anadoluhisarı
                bend: 0.18
            )
        ),
        Strait(
            id: "dardanelles", name: "达达尼尔海峡", widthMeters: 1200,
            route: curve(
                from: (lat: 40.1483, lon: 26.3847), to: (lat: 40.1530, lon: 26.39735),  // Kilitbahir ↔ Çanakkale
                bend: -0.18
            )
        ),
        Strait(
            id: "messina", name: "墨西拿海峡", widthMeters: 3100,
            route: curve(
                from: (lat: 38.2660, lon: 15.6500), to: (lat: 38.2430, lon: 15.6700),  // Capo Peloro ↔ Punta Pezzo
                bend: 0.18
            )
        ),
        Strait(
            id: "gibraltar", name: "直布罗陀海峡", widthMeters: 14400,
            route: curve(
                from: (lat: 36.0005, lon: -5.6095), to: (lat: 35.9130, lon: -5.4900),  // Punta Marroquí ↔ Point Cires
                bend: -0.18
            )
        ),
        Strait(
            id: "qiongzhou", name: "琼州海峡", widthMeters: 18000,
            route: curve(
                from: (lat: 20.0700, lon: 110.3300), to: (lat: 20.2300, lon: 110.3000),  // 海口 ↔ 徐闻
                bend: 0.18
            )
        ),
        Strait(
            id: "tsugaru", name: "津轻海峡", widthMeters: 19500,
            route: curve(
                from: (lat: 41.2567, lon: 140.3431), to: (lat: 41.3974, lon: 140.1974),  // 龙飞崎 ↔ 白神岬
                bend: -0.18
            )
        ),
        Strait(
            id: "cook", name: "库克海峡", widthMeters: 22500,
            route: curve(
                from: (lat: 41.2250, lon: 174.6100), to: (lat: 41.2000, lon: 174.3450),  // Cape Terawhiti ↔ Perano Head
                bend: 0.18
            )
        ),
        Strait(
            id: "catalina", name: "卡塔利娜海峡", widthMeters: 32300,
            route: curve(
                from: (lat: 33.7050, lon: -118.2930), to: (lat: 33.4250, lon: -118.3850),  // Point Fermin ↔ 圣卡塔利娜岛
                bend: -0.18
            )
        ),
        Strait(
            id: "english", name: "英吉利海峡", widthMeters: 33000,
            route: curve(
                from: (lat: 51.1390, lon: 1.3710), to: (lat: 50.8713, lon: 1.5835),  // South Foreland ↔ Cap Gris-Nez
                bend: 0.18
            )
        ),
        Strait(
            id: "northChannel", name: "北海峡", widthMeters: 34500,
            route: curve(
                from: (lat: 54.8420, lon: -5.1170), to: (lat: 54.6400, lon: -5.5310),  // Portpatrick ↔ Donaghadee
                bend: -0.18
            )
        ),
        Strait(
            id: "molokai", name: "莫洛凯海峡", widthMeters: 42000,
            route: curve(
                from: (lat: 21.1900, lon: -157.2700), to: (lat: 21.3100, lon: -157.6500),  // 莫洛凯岛 ↔ 欧胡岛
                bend: 0.18
            )
        ),
        Strait(
            id: "bering", name: "白令海峡", widthMeters: 82000,
            route: curve(
                from: (lat: 66.0786, lon: -169.6522), to: (lat: 65.6500, lon: -168.1700),  // Cape Dezhnev ↔ Cape Prince of Wales
                bend: -0.18
            )
        ),
        Strait(
            id: "bohai", name: "渤海海峡", widthMeters: 106000,
            route: curve(
                from: (lat: 38.7200, lon: 121.1300), to: (lat: 37.8300, lon: 120.7500),  // 老铁山角 ↔ 蓬莱角
                bend: 0.18
            )
        ),
        Strait(
            id: "taiwan", name: "台湾海峡", widthMeters: 130000,
            route: curve(
                from: (lat: 25.5000, lon: 119.8500), to: (lat: 24.8200, lon: 120.9000),  // 平潭 ↔ 新竹
                bend: -0.18
            )
        )
    ]

    /// 里程能完整横渡的最宽海峡；不足最小海峡返回 nil
    static func crossing(for meters: Int) -> StraitCrossing? {
        guard let strait = all.last(where: { $0.widthMeters <= meters }) else { return nil }
        return StraitCrossing(strait: strait, count: Double(meters) / Double(strait.widthMeters))
    }

    /// 两端点间的弧线（二次贝塞尔，控制点沿弦的法线外推 bend 倍弦长）
    private static func curve(
        from a: (lat: Double, lon: Double),
        to b: (lat: Double, lon: Double),
        bend: Double
    ) -> [SwimRoutePoint] {
        let cosLat = cos((a.lat + b.lat) / 2 * .pi / 180)
        let ax = a.lon * cosLat, ay = a.lat
        let bx = b.lon * cosLat, by = b.lat
        let dx = bx - ax, dy = by - ay
        let cx = (ax + bx) / 2 - dy * bend
        let cy = (ay + by) / 2 + dx * bend
        return (0...24).map { i in
            let t = Double(i) / 24
            let u = 1 - t
            let x = u * u * ax + 2 * u * t * cx + t * t * bx
            let y = u * u * ay + 2 * u * t * cy + t * t * by
            return SwimRoutePoint(latitude: y, longitude: x / cosLat)
        }
    }
}
