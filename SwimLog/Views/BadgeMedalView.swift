import SwiftUI

/// 成就徽章奖牌：金属渐变外环 + 深色内盘 + 底部水波纹 + 徽标；未获得换成灰色
struct BadgeMedalView: View {
    let badge: AchievementBadge
    var size: CGFloat = 72
    var isEarned: Bool = true

    var body: some View {
        let colors = badge.tint.gradientColors
        ZStack {
            // 外环
            Circle()
                .fill(
                    LinearGradient(
                        colors: isEarned ? colors : [Color.white.opacity(0.24), Color.white.opacity(0.10)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            disc(colors: isEarned ? colors : nil)
                .padding(size * 0.105)
            emblem
        }
        .frame(width: size, height: size)
        .shadow(color: isEarned ? colors[1].opacity(0.35) : .clear, radius: size * 0.08, y: size * 0.03)
        .accessibilityHidden(true)
    }

    /// 深色内盘 + 底部两道水波；nil 配色表示未获得的灰态
    @ViewBuilder
    private func disc(colors: [Color]?) -> some View {
        ZStack {
            Circle()
                .fill(
                    LinearGradient(
                        colors: colors.map { [$0[1].opacity(0.95), $0[0].opacity(0.62)] }
                            ?? [Color.white.opacity(0.10), Color.white.opacity(0.04)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            Group {
                WaveShape(phase: 0, baseline: 0.60, amplitude: 0.055)
                    .fill(Color.white.opacity(colors == nil ? 0.03 : 0.10))
                WaveShape(phase: 0.55, baseline: 0.72, amplitude: 0.045)
                    .fill(Color.white.opacity(colors == nil ? 0.04 : 0.15))
            }
            .clipShape(Circle())
            Circle()
                .strokeBorder(Color.white.opacity(colors == nil ? 0.06 : 0.18), lineWidth: max(1, size * 0.012))
        }
    }

    private var emblem: some View {
        emblemShape
            .foregroundStyle(isEarned ? Color.white : Color.white.opacity(0.42))
            .shadow(color: isEarned ? Color.black.opacity(0.28) : .clear, radius: 1, y: 1)
    }

    @ViewBuilder
    private var emblemShape: some View {
        switch badge.emblem {
        case .symbol(let name):
            Image(systemName: name)
                .font(.system(size: size * 0.34, weight: .bold))
        case .text(let text):
            Text(text)
                .font(.system(size: emblemFontSize(text), weight: .heavy, design: .rounded))
                .monospacedDigit()
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                .padding(.horizontal, size * 0.16)
        }
    }

    /// 字数越多字号越小，保证 "100K" / "12月" 都装进内盘
    private func emblemFontSize(_ text: String) -> CGFloat {
        switch text.count {
        case ...2: size * 0.30
        case 3: size * 0.23
        default: size * 0.19
        }
    }
}

extension BadgeTint {
    /// 奖牌外环渐变的起止色（深色底上调校）
    var gradientColors: [Color] {
        switch self {
        case .aqua: [Theme.standCyan, Theme.metricDistance]
        case .blue: [Theme.metricDistance, Theme.metricPool]
        case .green: [Theme.exerciseGreen, Theme.standCyan]
        case .teal: [Theme.metricPace, Theme.standCyan]
        case .orange: [Theme.metricTime, Color(red: 1.0, green: 0.584, blue: 0.243)]
        case .yellow: [Theme.metricTime, Theme.exerciseGreen]
        case .red: [Theme.metricHeartRate, Theme.movePink]
        case .pink: [Theme.movePink, Theme.metricPool]
        case .violet: [Theme.metricPool, Color(red: 0.322, green: 0.545, blue: 1.0)]
        case .gold: [Color(red: 1.0, green: 0.86, blue: 0.36), Color(red: 0.95, green: 0.60, blue: 0.12)]
        }
    }
}

/// 内盘底部的水波：一条正弦曲线封到底边
private struct WaveShape: Shape {
    var phase: CGFloat
    /// 波峰中线高度占内盘的比例
    var baseline: CGFloat
    /// 波幅占内盘高度的比例
    var amplitude: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let width = rect.width
        let height = rect.height
        let baselineY = height * baseline
        let amp = height * amplitude
        path.move(to: CGPoint(x: 0, y: height))
        var x: CGFloat = 0
        while x <= width {
            let y = baselineY + amp * sin(2 * .pi * (x / width) + phase * 2 * .pi)
            path.addLine(to: CGPoint(x: x, y: y))
            x += max(1, width / 40)
        }
        path.addLine(to: CGPoint(x: width, y: height))
        path.closeSubpath()
        return path
    }
}
