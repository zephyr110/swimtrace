import SwiftUI

/// 对齐健身 App 的配色与卡片语言；App 强制深色，配色按深色底调校。
/// 表面色写死深色系统的值：动态 UIColor 在 ImageRenderer 离屏渲染里会解析成浅色，分享长图必须固定
enum Theme {
    static let background = Color(red: 0, green: 0, blue: 0)
    static let card = Color(red: 28 / 255, green: 28 / 255, blue: 30 / 255)
    /// 卡片描边与格间细线
    static let hairline = Color.white.opacity(0.07)

    /// 进度条底轨、日历空日格等系统填充色（深色值）
    static let tertiaryFill = Color(red: 118 / 255, green: 118 / 255, blue: 128 / 255).opacity(0.24)
    static let quaternaryFill = Color(red: 118 / 255, green: 118 / 255, blue: 128 / 255).opacity(0.18)
    /// 未来日期等弱化文字（深色 tertiaryLabel）
    static let tertiaryLabel = Color(red: 235 / 255, green: 235 / 255, blue: 245 / 255).opacity(0.3)
    /// 浮层与图表标注的底色（深色 tertiarySystemBackground）
    static let tertiaryCard = Color(red: 44 / 255, green: 44 / 255, blue: 46 / 255)

    // 活动圆环三色（对齐健身 App）
    static let movePink = Color(red: 0.980, green: 0.067, blue: 0.310)
    static let exerciseGreen = Color(red: 0.573, green: 0.910, blue: 0.165)
    static let standCyan = Color(red: 0.118, green: 0.918, blue: 0.937)

    static let accent = standCyan

    /// 主色填充上的前景色：亮青底上白字对比不足，统一配黑字
    static let onAccent = Color.black

    // 指标配色（吸取健身 App 训练详情截图的值，深色底）：用时黄、距离蓝、配速青、心率橙红
    static let metricTime = Color(red: 1.0, green: 0.902, blue: 0.125)       // #FFE620
    static let metricDistance = Color(red: 0.0, green: 0.718, blue: 1.0)     // #00B7FF
    static let metricPace = Color(red: 0.227, green: 0.914, blue: 0.902)     // #3AE9E6
    static let metricHeartRate = Color(red: 1.0, green: 0.22, blue: 0.098)   // #FF3819
    static let metricPool = Color(red: 0.635, green: 0.545, blue: 1.0)       // #A28BFF

    static let weekColor = movePink
    static let monthColor = exerciseGreen
    static let yearColor = standCyan

    static func strokeColor(_ stroke: SwimStroke) -> Color {
        switch stroke {
        case .freestyle: standCyan
        case .breaststroke: exerciseGreen
        case .backstroke: Color(red: 0.322, green: 0.545, blue: 1.0)
        case .butterfly: Color(red: 1.0, green: 0.584, blue: 0.243)
        case .kickboard: Color(red: 1.0, green: 0.902, blue: 0.125)
        case .medley: Color(red: 0.749, green: 0.514, blue: 1.0)
        case .unknown: Color(uiColor: .systemGray)
        }
    }
}

extension Font {
    /// 大号等宽重体数字的唯一入口（重体数字的单位约取字号一半、加粗）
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

/// 0.5pt 分隔线；inset 为左右内缩
struct Hairline: View {
    var inset: CGFloat = 0
    var body: some View {
        Rectangle()
            .fill(Theme.hairline)
            .frame(height: 0.5)
            .padding(.horizontal, inset)
    }
}
