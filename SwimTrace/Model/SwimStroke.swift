import Foundation

enum SwimStroke: String, CaseIterable, Codable, Identifiable {
    case freestyle
    case breaststroke
    case backstroke
    case butterfly
    case kickboard
    case medley
    case unknown

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .freestyle: "自由泳"
        case .breaststroke: "蛙泳"
        case .backstroke: "仰泳"
        case .butterfly: "蝶泳"
        case .kickboard: "浮板"
        case .medley: "混合泳"
        case .unknown: "未知"
        }
    }

    /// 录入表单里可选的泳姿（不含“未知”，它只会来自健康导入）
    static let pickerCases: [SwimStroke] = [.freestyle, .breaststroke, .backstroke, .butterfly, .kickboard, .medley]

    /// 全能泳士徽章统计的五种泳姿（浮板是练习手段，不计入）
    static let classicStrokes: [SwimStroke] = [.freestyle, .breaststroke, .backstroke, .butterfly, .medley]
}
