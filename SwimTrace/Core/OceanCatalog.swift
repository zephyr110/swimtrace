import Foundation

struct OceanCrossing: Identifiable, Equatable {
    let id: String
    let name: String
    /// 东西横渡线的大圆距离（米，取整到 10 公里）：两端点取两岸突出部，不取最宽处
    let distanceMeters: Int
}

enum OceanCatalog {
    /// 按横渡距离升序；横渡线剪影见 MapSilhouettes（同 id）
    static let all: [OceanCrossing] = [
        OceanCrossing(id: "southern", name: "南冰洋", distanceMeters: 970_000),   // 合恩角 → 南极半岛普赖姆角
        OceanCrossing(id: "arctic", name: "北冰洋", distanceMeters: 1_960_000),   // 格陵兰东北 → 泰梅尔切柳斯金角
        OceanCrossing(id: "atlantic", name: "大西洋", distanceMeters: 2_840_000), // 巴西东北 → 几内亚比绍
        OceanCrossing(id: "indian", name: "印度洋", distanceMeters: 7_550_000),   // 莫桑比克 → 西澳 Steep Point
        OceanCrossing(id: "pacific", name: "太平洋", distanceMeters: 8_180_000)   // 日本犬吠埼 → 旧金山金门
    ]
}
