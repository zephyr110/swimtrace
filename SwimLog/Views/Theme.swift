import SwiftUI

/// 对齐健身 App 的配色与卡片语言；App 强制深色，配色按深色底调校。
enum Theme {
    static let background = Color(uiColor: .systemGroupedBackground)
    static let card = Color(uiColor: .secondarySystemGroupedBackground)
    /// 卡片描边与格间细线
    static let hairline = Color.white.opacity(0.07)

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
    /// 统一卡片表面：深灰底 + 顶部微光 + 0.5pt 描边，在纯黑底上拉出层次
    func cardSurface(cornerRadius: CGFloat = 22) -> some View {
        background {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(Theme.card)
                .overlay {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color.white.opacity(0.045), .clear],
                                startPoint: .top,
                                endPoint: .center
                            )
                        )
                }
        }
        .overlay {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(Theme.hairline, lineWidth: 0.5)
        }
    }

    func cardStyle(cornerRadius: CGFloat = 22) -> some View {
        self
            .padding(16)
            .cardSurface(cornerRadius: cornerRadius)
    }
}
