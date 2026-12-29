import Foundation
import SwiftData

/// 周/月/年里程目标（米）。0 表示未设定。
@Model
final class SwimGoals {
    var id: UUID = UUID()
    var weeklyMeters: Int = 0
    var monthlyMeters: Int = 0
    var yearlyMeters: Int = 0
    var updatedAt: Date = Date()

    init(weeklyMeters: Int = 0, monthlyMeters: Int = 0, yearlyMeters: Int = 0) {
        self.weeklyMeters = weeklyMeters
        self.monthlyMeters = monthlyMeters
        self.yearlyMeters = yearlyMeters
    }
}
