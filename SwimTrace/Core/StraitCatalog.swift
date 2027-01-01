import Foundation

struct Strait: Identifiable, Equatable {
    let id: String
    let name: String
    /// 最窄处宽度（米）
    let widthMeters: Int
    /// 最窄处横渡线：两端贴在底图海岸线上，中间是弧线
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

/// 一座海峡的解锁状态：累计里程首次达到最窄宽度即解锁
struct StraitUnlock: Identifiable, Equatable {
    let strait: Strait
    /// 解锁那次训练的日期；未解锁为 nil
    let unlockedDate: Date?
    /// 当前累计里程
    let totalMeters: Int

    var id: String { strait.id }
    var isUnlocked: Bool { unlockedDate != nil }
}

enum StraitCatalog {
    /// 按最窄宽度升序；横渡线取底图两岸最窄处，长度与公开的“最窄宽度”同量级
    static let all: [Strait] = [
        Strait(
            id: "bosphorus", name: "博斯普鲁斯海峡", widthMeters: 700,
            route: curve(
                from: (lat: 41.09113, lon: 29.05982), to: (lat: 41.08918, lon: 29.06590),  // Fatih Sultan Mehmet 大桥 ↔ Anadolu Hisarı
                bend: 0.18
            )
        ),
        Strait(
            id: "dardanelles", name: "达达尼尔海峡", widthMeters: 1200,
            route: curve(
                from: (lat: 40.14419, lon: 26.38124), to: (lat: 40.14329, lon: 26.39749),  // Kilitbahir ↔ Çanakkale
                bend: -0.18
            )
        ),
        Strait(
            id: "messina", name: "墨西拿海峡", widthMeters: 3100,
            route: curve(
                from: (lat: 38.26470, lon: 15.65230), to: (lat: 38.24462, lon: 15.67633),  // Capo Peloro ↔ Punta Pezzo
                bend: 0.18
            )
        ),
        Strait(
            id: "gibraltar", name: "直布罗陀海峡", widthMeters: 14400,
            route: curve(
                from: (lat: 36.02106, lon: -5.55960), to: (lat: 35.90866, lon: -5.48269),  // Tarifa 东北海岸 ↔ Point Cires
                bend: -0.18
            )
        ),
        Strait(
            id: "qiongzhou", name: "琼州海峡", widthMeters: 18000,
            route: curve(
                from: (lat: 20.07802, lon: 110.32248), to: (lat: 20.24352, lon: 110.28334),  // 海口 ↔ 徐闻
                bend: 0.18
            )
        ),
        Strait(
            id: "tsugaru", name: "津轻海峡", widthMeters: 19500,
            route: curve(
                from: (lat: 41.25974, lon: 140.33884), to: (lat: 41.39806, lon: 140.19962),  // 龙飞崎 ↔ 白神岬
                bend: -0.18
            )
        ),
        Strait(
            id: "cook", name: "库克海峡", widthMeters: 22500,
            route: curve(
                from: (lat: -41.27342, lon: 174.61533), to: (lat: -41.19441, lon: 174.37363),  // Cape Terawhiti ↔ Perano Head
                bend: 0.18
            )
        ),
        Strait(
            id: "catalina", name: "卡塔利娜海峡", widthMeters: 32300,
            route: curve(
                from: (lat: 33.73662, lon: -118.40034), to: (lat: 33.47670, lon: -118.53699),  // Rancho Palos Verdes ↔ 圣卡塔利娜岛西端
                bend: -0.18
            )
        ),
        Strait(
            id: "english", name: "英吉利海峡", widthMeters: 33000,
            route: curve(
                from: (lat: 51.11430, lon: 1.31287), to: (lat: 50.87184, lon: 1.58237),  // Dover ↔ Cap Gris-Nez
                bend: 0.18
            )
        ),
        Strait(
            id: "northChannel", name: "北海峡", widthMeters: 34500,
            route: curve(
                from: (lat: 54.85112, lon: -5.13817), to: (lat: 54.65457, lon: -5.54157),  // Killantringan ↔ Donaghadee
                bend: -0.18
            )
        ),
        Strait(
            id: "molokai", name: "莫洛凯海峡", widthMeters: 42000,
            route: curve(
                from: (lat: 21.13318, lon: -157.29710), to: (lat: 21.29897, lon: -157.65072),  // 莫洛凯岛 ↔ 欧胡岛
                bend: 0.18
            )
        ),
        Strait(
            id: "bering", name: "白令海峡", widthMeters: 82000,
            route: curve(
                from: (lat: 66.00741, lon: -169.71542), to: (lat: 65.68260, lon: -168.10043),  // 楚科奇半岛（Naukan）↔ 苏厄德半岛
                bend: -0.18
            )
        ),
        Strait(
            id: "bohai", name: "渤海海峡", widthMeters: 106000,
            route: curve(
                from: (lat: 38.72302, lon: 121.14349), to: (lat: 37.83256, lon: 120.87982),  // 老铁山角 ↔ 蓬莱角
                bend: 0.18
            )
        ),
        Strait(
            id: "taiwan", name: "台湾海峡", widthMeters: 130000,
            route: curve(
                from: (lat: 25.47179, lon: 119.85947), to: (lat: 24.92007, lon: 120.96634),  // 平潭 ↔ 新竹
                bend: -0.18
            )
        )
    ]

    /// 里程能完整横渡的最宽海峡；不足最小海峡返回 nil
    static func crossing(for meters: Int) -> StraitCrossing? {
        guard let strait = all.last(where: { $0.widthMeters <= meters }) else { return nil }
        return StraitCrossing(strait: strait, count: Double(meters) / Double(strait.widthMeters))
    }

    /// 全部海峡的解锁状态（按最窄宽度升序）：累计里程首次达到海峡宽度的那次训练即解锁
    static func unlocks(for workouts: [WorkoutSnapshot]) -> [StraitUnlock] {
        let sorted = workouts.sorted { $0.date < $1.date }
        let totalMeters = sorted.reduce(0) { $0 + $1.distanceMeters }
        var unlockedDates: [Date?] = Array(repeating: nil, count: all.count)
        var sum = 0
        var next = 0
        for workout in sorted {
            sum += workout.distanceMeters
            while next < all.count, all[next].widthMeters <= sum {
                unlockedDates[next] = workout.date
                next += 1
            }
        }
        return zip(all, unlockedDates).map { strait, date in
            StraitUnlock(strait: strait, unlockedDate: date, totalMeters: totalMeters)
        }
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
