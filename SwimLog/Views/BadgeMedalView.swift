import SwiftUI
import UIKit

/// 成就徽章奖牌：金属渐变外轮廓 + 深色内芯 + 底部水波纹 + 徽标；未获得换成灰色
/// 轮廓按徽章系列分形（圆形 / 圆角矩形 / 三角形 / 盾形 / 六边形 / 菱形）
/// 有金银铜档位的系列用金属三色，其余徽章沿用配色做金属光泽
struct BadgeMedalView: View {
    let badge: AchievementBadge
    var size: CGFloat = 72
    var isEarned: Bool = true

    var body: some View {
        let shading = badge.shading
        let metrics = badge.form.metrics
        let outline = badge.form.outline(size: size)
        ZStack {
            if isEarned {
                outline
                    .fill(rimGradient(shading))
            } else {
                outline
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.24), Color.white.opacity(0.10)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            }
            disc(outline: outline, shading: isEarned ? shading : nil)
                .scaleEffect(metrics.innerScale, anchor: metrics.anchor)
            if isEarned {
                sheen(outline: outline)
            }
            emblem
                .scaleEffect(metrics.emblemScale)
                .offset(
                    x: metrics.emblemOffset.width * size,
                    y: metrics.emblemOffset.height * size
                )
        }
        .frame(width: size, height: size)
        .shadow(color: isEarned ? shading.glow.opacity(0.35) : .clear, radius: size * 0.08, y: size * 0.03)
        .accessibilityHidden(true)
    }

    /// 外轮廓的金属光泽：角向渐变，左上 / 右下两处高光，对角为暗部
    private func rimGradient(_ shading: MedalShading) -> AngularGradient {
        AngularGradient(
            stops: [
                .init(color: shading.highlight, location: 0.00),
                .init(color: shading.base, location: 0.09),
                .init(color: shading.deep, location: 0.24),
                .init(color: shading.base, location: 0.38),
                .init(color: shading.highlight, location: 0.50),
                .init(color: shading.base, location: 0.59),
                .init(color: shading.deep, location: 0.74),
                .init(color: shading.base, location: 0.88),
                .init(color: shading.highlight, location: 1.00)
            ],
            center: .center,
            angle: .degrees(225)
        )
    }

    /// 深色内芯 + 底部两道水波 + 左上亮右下暗的倒角描边；nil 配色表示未获得的灰态
    @ViewBuilder
    private func disc(outline: AnyShape, shading: MedalShading?) -> some View {
        let waves = badge.form.metrics.waveBaselines
        ZStack {
            outline
                .fill(
                    LinearGradient(
                        colors: shading.map { [$0.deep.opacity(0.95), $0.base.opacity(0.58)] }
                            ?? [Color.white.opacity(0.10), Color.white.opacity(0.04)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            Group {
                WaveShape(phase: 0, baseline: waves.0, amplitude: 0.055)
                    .fill(Color.white.opacity(shading == nil ? 0.03 : 0.10))
                WaveShape(phase: 0.55, baseline: waves.1, amplitude: 0.045)
                    .fill(Color.white.opacity(shading == nil ? 0.04 : 0.15))
            }
            .clipShape(outline)
            outline
                .stroke(
                    LinearGradient(
                        colors: shading == nil
                            ? [Color.white.opacity(0.06), Color.white.opacity(0.06)]
                            : [Color.white.opacity(0.55), Color.white.opacity(0.10), Color.black.opacity(0.30)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: max(1, size * 0.016)
                )
        }
    }

    /// 斜向高光带：像抛光表面斜掠过的一道反光
    private func sheen(outline: AnyShape) -> some View {
        outline
            .fill(
                LinearGradient(
                    stops: [
                        .init(color: .white.opacity(0), location: 0.18),
                        .init(color: .white.opacity(0.26), location: 0.27),
                        .init(color: .white.opacity(0), location: 0.36)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
    }

    /// 徽标浮雕：下方投影 + 上方提亮
    private var emblem: some View {
        emblemShape
            .foregroundStyle(isEarned ? Color.white : Color.white.opacity(0.42))
            .shadow(color: isEarned ? Color.black.opacity(0.30) : .clear, radius: 1, y: 1)
            .shadow(color: isEarned ? Color.white.opacity(0.28) : .clear, radius: 0.5, y: -0.6)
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
        case .glyph(let glyph):
            // emoji 自带颜色，未获得时去色变灰
            Text(glyph.emoji)
                .font(.system(size: size * glyph.emblemSize))
                .saturation(isEarned ? 1 : 0)
                .opacity(isEarned ? 1 : 0.45)
        }
    }

    /// 字数越多字号越小，保证 "100K" / "12月" 都装进内芯
    private func emblemFontSize(_ text: String) -> CGFloat {
        switch text.count {
        case ...2: size * 0.30
        case 3: size * 0.23
        default: size * 0.19
        }
    }
}

// MARK: - 金属着色

private extension BadgeGlyph {
    /// emoji 字号占奖牌边长的比例（构图宽窄不同，单独标定）
    var emblemSize: CGFloat {
        switch self {
        case .dolphin: 0.58
        case .butterfly: 0.58
        case .frog: 0.50
        case .otter: 0.54
        case .drop: 0.42
        case .bolt: 0.42
        case .crown: 0.46
        case .check: 0.42
        case .star: 0.44
        case .flame: 0.42
        case .splash: 0.48
        case .waves: 0.46
        case .sunrise: 0.48
        }
    }
}

/// 一枚奖牌的金属明暗：高光 / 本色 / 暗部 + 光晕
private struct MedalShading {
    let highlight: Color
    let base: Color
    let deep: Color
    let glow: Color
}

private extension BadgeMetal {
    /// 铜 / 银 / 金的 [高光, 本色, 暗部, 光晕]（深色底上调校）
    var colors: [Color] {
        switch self {
        case .gold:
            [
                Color(red: 1.0, green: 0.95, blue: 0.70),
                Color(red: 1.0, green: 0.78, blue: 0.27),
                Color(red: 0.60, green: 0.37, blue: 0.03),
                Color(red: 1.0, green: 0.72, blue: 0.20)
            ]
        case .silver:
            [
                Color(red: 0.98, green: 0.99, blue: 1.0),
                Color(red: 0.77, green: 0.80, blue: 0.86),
                Color(red: 0.36, green: 0.40, blue: 0.47),
                Color(red: 0.72, green: 0.78, blue: 0.88)
            ]
        case .bronze:
            [
                Color(red: 1.0, green: 0.82, blue: 0.64),
                Color(red: 0.86, green: 0.56, blue: 0.32),
                Color(red: 0.45, green: 0.25, blue: 0.10),
                Color(red: 0.85, green: 0.55, blue: 0.30)
            ]
        }
    }
}

private extension AchievementBadge {
    /// 金属档用金银铜；其余徽章从 tint 起止色派生高光 / 暗部，去掉塑料感的浅→深两色渐变
    var shading: MedalShading {
        if let metal {
            let c = metal.colors
            return MedalShading(highlight: c[0], base: c[1], deep: c[2], glow: c[3])
        }
        let c = tint.gradientColors
        return MedalShading(
            highlight: c[0].mixed(with: .white, ratio: 0.45),
            base: c[0],
            deep: c[1].mixed(with: .black, ratio: 0.35),
            glow: c[1]
        )
    }
}

private extension Color {
    /// 按比例混入另一色（ratio=1 取 other），派生金属高光 / 暗部
    func mixed(with other: Color, ratio: CGFloat) -> Color {
        let a = UIColor(self)
        let b = UIColor(other)
        var ar: CGFloat = 0, ag: CGFloat = 0, ab: CGFloat = 0, aa: CGFloat = 0
        var br: CGFloat = 0, bg: CGFloat = 0, bb: CGFloat = 0, ba: CGFloat = 0
        guard a.getRed(&ar, green: &ag, blue: &ab, alpha: &aa),
              b.getRed(&br, green: &bg, blue: &bb, alpha: &ba) else { return other }
        let t = min(max(ratio, 0), 1)
        return Color(
            red: ar + (br - ar) * t,
            green: ag + (bg - ag) * t,
            blue: ab + (bb - ab) * t,
            opacity: aa + (ba - aa) * t
        )
    }
}

// MARK: - 轮廓几何

/// 某轮廓下内芯 / 徽标的几何参数（比例均相对边长）
private struct FormMetrics {
    /// 内芯相对外轮廓的缩放，留出金属边
    var innerScale: CGFloat
    /// 内芯缩放锚点，取形心附近，保证四周留边均匀
    var anchor: UnitPoint
    /// 徽标相对画框中心的偏移
    var emblemOffset: CGSize
    var emblemScale: CGFloat
    /// 两道水波的基线高度占比
    var waveBaselines: (CGFloat, CGFloat)
}

extension BadgeForm {
    fileprivate var metrics: FormMetrics {
        switch self {
        case .circle:
            FormMetrics(innerScale: 0.79, anchor: .center, emblemOffset: .zero, emblemScale: 1, waveBaselines: (0.60, 0.72))
        case .roundedRect:
            FormMetrics(innerScale: 0.80, anchor: .center, emblemOffset: .zero, emblemScale: 1, waveBaselines: (0.60, 0.72))
        case .triangle:
            // 三角形形心偏下（0.633），绕形心缩内芯才能三边留边均匀
            FormMetrics(innerScale: 0.686, anchor: UnitPoint(x: 0.5, y: 0.633), emblemOffset: CGSize(width: 0, height: 0.12), emblemScale: 0.78, waveBaselines: (0.62, 0.72))
        case .shield:
            FormMetrics(innerScale: 0.80, anchor: .center, emblemOffset: .zero, emblemScale: 0.92, waveBaselines: (0.58, 0.70))
        case .hexagon:
            FormMetrics(innerScale: 0.775, anchor: .center, emblemOffset: .zero, emblemScale: 0.95, waveBaselines: (0.60, 0.72))
        case .diamond:
            // 菱形内芯只有中间一半宽，徽标缩小、水波上移才看得见
            FormMetrics(innerScale: 0.717, anchor: .center, emblemOffset: .zero, emblemScale: 0.76, waveBaselines: (0.56, 0.64))
        }
    }

    fileprivate func outline(size: CGFloat) -> AnyShape {
        switch self {
        case .circle:
            AnyShape(Circle())
        case .roundedRect:
            AnyShape(RoundedRectangle(cornerRadius: size * 0.24, style: .continuous))
        case .triangle:
            AnyShape(RoundedPolygon(points: Self.trianglePoints, corner: 0.11))
        case .shield:
            AnyShape(ShieldShape())
        case .hexagon:
            AnyShape(RoundedPolygon(points: Self.hexagonPoints, corner: 0.08))
        case .diamond:
            AnyShape(RoundedPolygon(points: Self.diamondPoints, corner: 0.10))
        }
    }

    /// 归一化顶点（0...1），按画框映射
    private static let trianglePoints: [CGPoint] = [
        CGPoint(x: 0.5, y: 0.06),
        CGPoint(x: 0.93, y: 0.92),
        CGPoint(x: 0.07, y: 0.92)
    ]

    private static let hexagonPoints: [CGPoint] = [
        CGPoint(x: 0.5, y: 0.04),
        CGPoint(x: 0.90, y: 0.27),
        CGPoint(x: 0.90, y: 0.73),
        CGPoint(x: 0.5, y: 0.96),
        CGPoint(x: 0.10, y: 0.73),
        CGPoint(x: 0.10, y: 0.27)
    ]

    private static let diamondPoints: [CGPoint] = [
        CGPoint(x: 0.5, y: 0.05),
        CGPoint(x: 0.95, y: 0.5),
        CGPoint(x: 0.5, y: 0.95),
        CGPoint(x: 0.05, y: 0.5)
    ]
}

/// 圆角多边形：每个顶点沿两条邻边各退让一段，再用二次曲线过原顶点
private struct RoundedPolygon: Shape {
    var points: [CGPoint]
    /// 圆角半径占短边比例
    var corner: CGFloat

    func path(in rect: CGRect) -> Path {
        let vertices = points.map {
            CGPoint(x: rect.minX + $0.x * rect.width, y: rect.minY + $0.y * rect.height)
        }
        guard vertices.count >= 3 else { return Path() }
        let cap = min(rect.width, rect.height) * corner
        var path = Path()
        for (index, vertex) in vertices.enumerated() {
            let previous = vertices[(index + vertices.count - 1) % vertices.count]
            let next = vertices[(index + 1) % vertices.count]
            let radius = min(cap, distance(vertex, previous) / 2, distance(vertex, next) / 2)
            let entry = point(vertex, toward: previous, by: radius)
            let exit = point(vertex, toward: next, by: radius)
            if index == 0 {
                path.move(to: entry)
            } else {
                path.addLine(to: entry)
            }
            path.addQuadCurve(to: exit, control: vertex)
        }
        path.closeSubpath()
        return path
    }

    private func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat {
        hypot(b.x - a.x, b.y - a.y)
    }

    private func point(_ origin: CGPoint, toward target: CGPoint, by length: CGFloat) -> CGPoint {
        let span = distance(origin, target)
        guard span > 0 else { return origin }
        return CGPoint(
            x: origin.x + (target.x - origin.x) / span * length,
            y: origin.y + (target.y - origin.y) / span * length
        )
    }
}

/// 盾形：顶部微拱、两肩圆润、两侧收拢到底部尖角
private struct ShieldShape: Shape {
    func path(in rect: CGRect) -> Path {
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * rect.width, y: rect.minY + y * rect.height)
        }
        var path = Path()
        path.move(to: point(0.07, 0.17))
        path.addQuadCurve(to: point(0.93, 0.17), control: point(0.5, -0.03))
        path.addCurve(to: point(0.5, 0.97), control1: point(0.97, 0.52), control2: point(0.83, 0.84))
        path.addCurve(to: point(0.07, 0.17), control1: point(0.17, 0.84), control2: point(0.03, 0.52))
        path.closeSubpath()
        return path
    }
}

extension BadgeTint {
    /// 奖牌渐变的起止色（深色底上调校）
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

/// 内芯底部的水波：一条正弦曲线封到底边
private struct WaveShape: Shape {
    var phase: CGFloat
    /// 波峰中线高度占内芯的比例
    var baseline: CGFloat
    /// 波幅占内芯高度的比例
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
