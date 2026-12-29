import SwiftUI

/// 对齐健身 App 的配色与卡片语言；App 强制深色，配色按深色底调校。
enum Theme {
    static let background = Color(uiColor: .systemGroupedBackground)
    static let card = Color(uiColor: .secondarySystemGroupedBackground)

    // 活动圆环三色（对齐健身 App）
    static let movePink = Color(red: 0.980, green: 0.067, blue: 0.310)
    static let exerciseGreen = Color(red: 0.573, green: 0.910, blue: 0.165)
    static let standCyan = Color(red: 0.118, green: 0.918, blue: 0.937)

    static let accent = standCyan

    /// 主色填充上的前景色：亮青底上白字对比不足，统一配黑字
    static let onAccent = Color.black

    static let weekColor = movePink
    static let monthColor = exerciseGreen
    static let yearColor = standCyan

    static func strokeColor(_ stroke: SwimStroke) -> Color {
        switch stroke {
        case .freestyle: standCyan
        case .breaststroke: exerciseGreen
        case .backstroke: Color(red: 0.322, green: 0.545, blue: 1.0)
        case .butterfly: Color(red: 1.0, green: 0.584, blue: 0.243)
        case .medley: Color(red: 0.749, green: 0.514, blue: 1.0)
        case .unknown: Color(uiColor: .systemGray)
        }
    }
}

extension Font {
    /// 等宽数字的大号指标字体
    static func metric(_ size: CGFloat, weight: Font.Weight = .heavy) -> Font {
        .system(size: size, weight: weight).monospacedDigit()
    }
}

extension View {
    func cardStyle(cornerRadius: CGFloat = 22) -> some View {
        self
            .padding(16)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }
}
