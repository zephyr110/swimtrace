import Foundation

/// 男子长池（50 米）自由泳世界纪录，按距离索引；只收录有官方纪录的标准项目
enum WorldRecords {
    static let menLongCourseFreestyle: [Int: Double] = [
        50: 20.88,     // McEvoy, 2026
        100: 46.40,    // 潘展乐, 2024
        200: 102.00,   // Biedermann, 2009
        400: 219.96,   // Märtens, 2025
        800: 452.12,   // 张琳, 2009
        1500: 866.79,  // Liebmann, 2026
    ]
}
