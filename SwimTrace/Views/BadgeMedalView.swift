import SwiftUI
import UIKit

/// 成就徽章奖牌：仿 Fitness 奖章的金属外环 + 暗色盘面 + 金属浮雕徽标，未获得是灰环黑盘
/// 轮廓按徽章系列分形（圆形 / 圆角矩形 / 三角形 / 盾形 / 六边形 / 菱形）
/// 有金银铜档位的系列用金属三色，其余徽章沿用配色做金属光泽；月度挑战另走搪瓷六边形
struct BadgeMedalView: View {
    let badge: AchievementBadge
    var size: CGFloat = 72
    var isEarned: Bool = true
    /// 详情页翻转时的受光角（度）：外环高光跟着徽章转
    var lightShift: Double = 0

    var body: some View {
        Group {
            if badge.category == .monthly {
                MonthlyChallengeMedal(badge: badge, size: size, isEarned: isEarned, lightShift: lightShift)
            } else {
                coin
            }
        }
        .accessibilityHidden(true)
    }

    private var coin: some View {
        let shading = badge.shading
        let metrics = badge.form.metrics
        let outline = badge.form.outline(size: size)
        return ZStack {
            if isEarned {
                outline.fill(metalRim(shading, lightShift: lightShift))
                face(outline: outline, shading: shading)
                    .scaleEffect(metrics.innerScale, anchor: metrics.anchor)
                outline.stroke(edgeBevel(shading), lineWidth: max(0.8, size * 0.012))
                emblem(shading: shading)
                    .scaleEffect(metrics.emblemScale)
                    .offset(x: metrics.emblemOffset.width * size, y: metrics.emblemOffset.height * size)
                DomeSheen(outline: outline, size: size, lightShift: lightShift)
            } else {
                locked(outline: outline, metrics: metrics)
            }
        }
        .frame(width: size, height: size)
        .shadow(color: isEarned ? shading.glow.opacity(0.28) : .clear, radius: size * 0.10, y: size * 0.035)
    }

    /// 内芯：左下暗 → 右上亮的暗色盘面（金铜偏暖灰、银偏冷蓝灰）+ 底部两道水波 + 贴环暗槽
    private func face(outline: AnyShape, shading: MedalShading) -> some View {
        let waves = badge.form.metrics.waveBaselines
        return ZStack {
            outline.fill(
                LinearGradient(
                    colors: [shading.faceDark, shading.faceLight],
                    startPoint: .bottomLeading,
                    endPoint: .topTrailing
                )
            )
            Group {
                WaveShape(phase: 0, baseline: waves.0, amplitude: 0.055)
                    .fill(Color.white.opacity(0.06))
                WaveShape(phase: 0.55, baseline: waves.1, amplitude: 0.045)
                    .fill(Color.white.opacity(0.10))
            }
            .clipShape(outline)
            outline.stroke(Color.black.opacity(0.55), lineWidth: max(1, size * 0.018))
        }
    }

    /// 外沿细亮线：左上受光、右下背光，给金属切面一圈锐边
    private func edgeBevel(_ shading: MedalShading) -> LinearGradient {
        LinearGradient(
            colors: [shading.highlight.opacity(0.9), shading.highlight.opacity(0.12), Color.black.opacity(0.35)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    /// 未获得：灰环 + 纯黑盘面 + 平涂灰徽标，无光晕（与 Fitness 锁定徽章一致）
    private func locked(outline: AnyShape, metrics: FormMetrics) -> some View {
        let ring = Color(white: 0.23)
        return ZStack {
            outline.fill(Color(white: 0.02))
            // 环是细描边而非填充：缩 4% 让描边落在轮廓内侧，不越出画框
            outline
                .stroke(ring, lineWidth: size * 0.038)
                .scaleEffect(0.96, anchor: metrics.anchor)
            emblem(shading: nil)
                .scaleEffect(metrics.emblemScale)
                .offset(x: metrics.emblemOffset.width * size, y: metrics.emblemOffset.height * size)
        }
    }

    /// 徽标浮雕：金属渐变填充（上亮下暗）+ 下方投影 + 上方提亮；nil 为未获得的平涂灰
    @ViewBuilder
    private func emblem(shading: MedalShading?) -> some View {
        if let shading {
            emblemShape
                .foregroundStyle(
                    LinearGradient(
                        stops: [
                            .init(color: shading.highlight, location: 0.0),
                            .init(color: shading.base, location: 0.55),
                            .init(color: shading.base.mixed(with: shading.deep, ratio: 0.30), location: 1.0)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .shadow(color: Color.black.opacity(0.45), radius: size * 0.02, y: size * 0.016)
                .shadow(color: shading.highlight.opacity(0.22), radius: 0.5, y: -0.6)
        } else {
            emblemShape
                .foregroundStyle(Color(white: 0.23))
        }
    }

    @ViewBuilder
    private var emblemShape: some View {
        switch badge.emblem {
        case .symbol(let name):
            Image(systemName: name)
                .font(.system(size: size * 0.37, weight: .bold))
        case .text(let text):
            Text(text)
                .font(.system(size: emblemFontSize(text), weight: .heavy))
                .monospacedDigit()
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                .padding(.horizontal, size * 0.12)
        case .glyph(let glyph, let distance):
            StrokeWordmarkView(glyph: glyph, distance: distance, size: size)
        case .mark(let mark):
            BadgeMarkView(mark: mark, size: size)
        case .strait(let id):
            StraitEmblemView(straitID: id, size: size)
        }
    }

    /// 字数越多字号越小，保证 "100K" / "3K" 都装进内芯
    private func emblemFontSize(_ text: String) -> CGFloat {
        switch text.count {
        case ...2: size * 0.32
        case 3: size * 0.25
        default: size * 0.20
        }
    }
}

// MARK: - 月度挑战

/// 月度挑战徽章：银边六边形 + 搪瓷盘面 + 银描边大月份数字，右下钢灰斜切角刻年份；未获得是灰框灰线
struct MonthlyChallengeMedal: View {
    let badge: AchievementBadge
    var size: CGFloat = 72
    var isEarned: Bool = true
    var lightShift: Double = 0

    /// 盘面边长占整枚徽章的比例：外轮廓与盘面之间留出银边
    private static let faceScale: CGFloat = 0.93
    /// 已获得态嵌线的暗边：银色数字对青/青柠/黄搪瓷只有 1.0–1.2:1 对比，垫暗边才浮得出来
    private static let inlayBevel = Color.black.opacity(0.5)
    /// 暗边相对银面的右下偏移（占盘面边长）
    private static let inlayOffset = CGSize(width: 0.0028, height: 0.0062)
    /// 年份刻字的暗边偏移（占盘面边长，屏幕坐标：光从左上来，暗边在左上）
    private static let yearBevelOffset = CGSize(width: -0.0011, height: -0.0038)

    var body: some View {
        let hex = RoundedPolygon(points: BadgeForm.hexagonPoints, corner: BadgeForm.hexagonCorner)
        ZStack {
            if isEarned {
                hex.fill(monthlyRim(BadgeMetal.silver.shading, lightShift: lightShift))
                face(month: badge.monthlyYearMonth?.month ?? 0, year: badge.monthlyYearMonth?.year ?? 0)
                hex.stroke(
                    LinearGradient(
                        colors: [Color.white.opacity(0.55), Color.white.opacity(0.05), Color.black.opacity(0.30)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: max(0.8, size * 0.01)
                )
                DomeSheen(outline: AnyShape(hex), size: size, lightShift: lightShift)
            } else {
                locked(month: badge.monthlyYearMonth?.month ?? 0, year: badge.monthlyYearMonth?.year ?? 0)
            }
        }
        .frame(width: size, height: size)
        .shadow(color: isEarned ? Color.white.opacity(0.10) : .clear, radius: size * 0.07, y: size * 0.02)
    }

    /// 已获得盘面：搪瓷渐变底 + 银描边大月份数字 + 右下钢灰斜切角（刻年份）+ 分隔银缝
    private func face(month: Int, year: Int) -> some View {
        let faceSize = size * Self.faceScale
        let hex = RoundedPolygon(points: BadgeForm.hexagonPoints, corner: BadgeForm.hexagonCorner)
        let tint = badge.tint.gradientColors[0]
        let silver = BadgeMetal.silver.shading
        return ZStack {
            // 搪瓷受光：右上亮、左下暗
            LinearGradient(
                colors: [tint.mixed(with: .white, ratio: 0.20), tint, tint.mixed(with: .black, ratio: 0.18)],
                startPoint: .topTrailing,
                endPoint: .bottomLeading
            )
            monthNumbers(month, faceSize: faceSize, fill: nil, stroke: silver.base, bevel: Self.inlayBevel)
            MonthlyPlateShape()
                .fill(plateShading)
            yearMark(year, faceSize: faceSize, stroke: silver.base.mixed(with: silver.highlight, ratio: 0.35), bevel: Self.inlayBevel)
            MonthlySeams()
                .stroke(silver.base.mixed(with: .white, ratio: 0.35), lineWidth: faceSize * 0.021)
        }
        .frame(width: faceSize, height: faceSize)
        .clipShape(hex)
        .overlay {
            hex.stroke(Color.black.opacity(0.35), lineWidth: size * 0.012)
        }
    }

    /// 未获得：灰框灰面，月份数字、斜缝与年份都是暗灰浮雕
    private func locked(month: Int, year: Int) -> some View {
        let hex = RoundedPolygon(points: BadgeForm.hexagonPoints, corner: BadgeForm.hexagonCorner)
        let faceSize = size * Self.faceScale
        let gray = Color(white: 0.23)
        return ZStack {
            hex.fill(Color(white: 0.115))
            ZStack {
                monthNumbers(month, faceSize: faceSize, fill: gray, stroke: gray, bevel: nil)
                MonthlyPlateShape()
                    .fill(Color(white: 0.01))
                yearMark(year, faceSize: faceSize, stroke: gray, bevel: nil)
                MonthlySeams()
                    .stroke(gray, lineWidth: faceSize * 0.021)
            }
            .frame(width: faceSize, height: faceSize)
            .clipShape(hex)
            hex.stroke(gray, lineWidth: size * 0.028)
        }
    }

    /// 银环受光：亮弧只占右上到顶一面，从右下急转暗（参考图逐角度实测），随翻转转动
    private func monthlyRim(_ silver: MedalShading, lightShift: Double) -> AngularGradient {
        let dark = silver.deep.mixed(with: .black, ratio: 0.3)
        return AngularGradient(
            stops: [
                .init(color: silver.highlight, location: 0.00),
                .init(color: silver.highlight, location: 0.19),
                .init(color: silver.base.mixed(with: dark, ratio: 0.55), location: 0.30),
                .init(color: silver.base.mixed(with: dark, ratio: 0.95), location: 0.42),
                .init(color: dark, location: 0.53),
                .init(color: silver.base.mixed(with: dark, ratio: 0.85), location: 0.64),
                .init(color: silver.base.mixed(with: dark, ratio: 0.25), location: 0.75),
                .init(color: silver.highlight, location: 0.81),
                .init(color: silver.highlight, location: 1.00)
            ],
            center: .center,
            angle: .degrees(310 + lightShift)
        )
    }

    /// 钢灰斜切角：左下暗、往右上渐亮
    private var plateShading: LinearGradient {
        LinearGradient(
            stops: [
                .init(color: Color(white: 0.29), location: 0.0),
                .init(color: Color(white: 0.40), location: 0.5),
                .init(color: Color(white: 0.52), location: 1.0)
            ],
            startPoint: .bottomLeading,
            endPoint: .topTrailing
        )
    }

    /// 斜切角上的年份：圆体描边字沿斜缝倾斜（约与缝平行），两端和字顶被盘缘、斜缝裁掉
    /// bevel 暗边在屏幕上是左上方向；文字转了 −30°，先把偏移折回文字本地坐标
    private func yearMark(_ year: Int, faceSize: CGFloat, stroke: Color, bevel: Color?) -> some View {
        let half: CGFloat = .pi / 6
        let screen = CGSize(width: faceSize * Self.yearBevelOffset.width, height: faceSize * Self.yearBevelOffset.height)
        let local = CGSize(
            width: screen.width * cos(half) - screen.height * sin(half),
            height: screen.width * sin(half) + screen.height * cos(half)
        )
        return BadgeOutlineText(
            text: "\(year)",
            fontSize: faceSize * 0.30,
            weight: .heavy,
            design: .rounded,
            fill: nil,
            stroke: stroke,
            strokeWidth: faceSize * 0.013,
            bevel: bevel,
            bevelOffset: local
        )
        .rotationEffect(.degrees(-30))
        .position(x: faceSize * 0.60, y: faceSize * 0.67)
        .clipShape(MonthlyPlateShape())
    }

    /// 月份数字按 Fitness 的排法：「1」是整高竖条，「0」是圆环，其余是窄体粗描边数字；
    /// 一位数撑满盘面，两位数沿左条右字排
    @ViewBuilder
    private func monthNumbers(_ month: Int, faceSize: CGFloat, fill: Color?, stroke: Color, bevel: Color?) -> some View {
        let edge = CGSize(width: faceSize * Self.inlayOffset.width, height: faceSize * Self.inlayOffset.height)
        switch month {
        case 1:
            bar(cx: 0.358, faceSize: faceSize, color: stroke, bevel: bevel)
        case 10:
            ZStack(alignment: .topLeading) {
                if let bevel {
                    ring(faceSize: faceSize, color: bevel, offset: edge)
                }
                bar(cx: 0.228, faceSize: faceSize, color: stroke, bevel: bevel)
                ring(faceSize: faceSize, color: stroke)
            }
        case 11:
            ZStack(alignment: .topLeading) {
                bar(cx: 0.228, faceSize: faceSize, color: stroke, bevel: bevel)
                bar(cx: 0.50, faceSize: faceSize, color: stroke, bevel: bevel)
            }
        case 12:
            ZStack(alignment: .topLeading) {
                bar(cx: 0.228, faceSize: faceSize, color: stroke, bevel: bevel)
                BadgeOutlineText(
                    text: "2",
                    fontSize: faceSize * 0.78,
                    weight: .semibold,
                    design: .default,
                    fontWidth: .condensed,
                    fill: fill,
                    stroke: stroke,
                    strokeWidth: faceSize * 0.032,
                    bevel: bevel,
                    bevelOffset: edge
                )
                .position(x: faceSize * 0.47, y: faceSize * 0.25)
            }
        default:
            BadgeOutlineText(
                text: "\(month)",
                fontSize: faceSize * 0.78,
                weight: .semibold,
                design: .default,
                fontWidth: .condensed,
                fill: fill,
                stroke: stroke,
                strokeWidth: faceSize * 0.032,
                bevel: bevel,
                bevelOffset: edge
            )
            .position(x: faceSize * 0.391, y: faceSize * 0.426)
        }
    }

    /// 「1」的竖条：上下都被盘面轮廓裁掉，只留中间一段；bevel 非空时先垫一条右下偏移的暗条
    private func bar(cx: CGFloat, faceSize: CGFloat, color: Color, bevel: Color?, width: CGFloat = 0.032) -> some View {
        ZStack(alignment: .topLeading) {
            if let bevel {
                Rectangle()
                    .fill(bevel)
                    .frame(width: faceSize * width, height: faceSize * 1.2)
                    .position(
                        x: faceSize * cx + faceSize * Self.inlayOffset.width,
                        y: faceSize * 0.5 + faceSize * Self.inlayOffset.height
                    )
            }
            Rectangle()
                .fill(color)
                .frame(width: faceSize * width, height: faceSize * 1.2)
                .position(x: faceSize * cx, y: faceSize * 0.5)
        }
    }

    /// 「0」的圆环：直径 0.49、描边与竖条同宽 0.032 盘面，右上被盘缘裁、左下被斜缝裁
    private func ring(faceSize: CGFloat, color: Color, offset: CGSize = .zero) -> some View {
        Circle()
            .stroke(color, lineWidth: faceSize * 0.032)
            .frame(width: faceSize * 0.49, height: faceSize * 0.49)
            .position(x: faceSize * 0.600 + offset.width, y: faceSize * 0.356 + offset.height)
    }
}

/// 月度徽章盘面上的斜缝：左下到右上，分隔搪瓷面与钢灰斜切角
private struct MonthlySeams: Shape {
    func path(in rect: CGRect) -> Path {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * rect.width, y: rect.minY + y * rect.height)
        }
        var path = Path()
        path.move(to: p(-0.10, 0.996))
        path.addLine(to: p(1.10, 0.307))
        return path
    }
}

/// 月度徽章右下角的钢灰斜切角：斜缝以下区域
private struct MonthlyPlateShape: Shape {
    func path(in rect: CGRect) -> Path {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * rect.width, y: rect.minY + y * rect.height)
        }
        var path = Path()
        path.move(to: p(-0.10, 0.996))
        path.addLine(to: p(1.10, 0.307))
        path.addLine(to: p(1.10, 1.10))
        path.addLine(to: p(-0.10, 1.10))
        path.closeSubpath()
        return path
    }
}

/// 描边文字：Canvas 里沿圆周先铺一圈描边色再盖面色——月度徽章的大数字与年份
/// fill 为 nil 时把中间挖空，只留描边透出底下的搪瓷色（参考 Fitness 月份数字）
/// bevel 非空时在银面下先垫一圈同形状的暗色（偏移 bevelOffset），亮色搪瓷上也能浮出来
private struct BadgeOutlineText: View {
    let text: String
    let fontSize: CGFloat
    let weight: Font.Weight
    let design: Font.Design
    var fontWidth: Font.Width = .standard
    let fill: Color?
    let stroke: Color
    let strokeWidth: CGFloat
    var bevel: Color? = nil
    var bevelOffset: CGSize = .zero

    var body: some View {
        Canvas { context, size in
            let font = Font.system(size: fontSize, weight: weight, design: design).width(fontWidth)
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            // 步长取 1.2pt 让相邻描边副本略有重叠，小字号也描得实
            let steps = max(8, Int(2 * .pi * max(strokeWidth, 1) / 1.2))
            let outline = context.resolve(Text(text).font(font).foregroundStyle(stroke))
            let body = context.resolve(Text(text).font(font).foregroundStyle(fill ?? .white))
            let edge = bevel.map { context.resolve(Text(text).font(font).foregroundStyle($0)) }
            context.drawLayer { layer in
                if let edge {
                    for i in 0..<steps {
                        let angle = Double(i) / Double(steps) * 2 * .pi
                        layer.draw(
                            edge,
                            at: CGPoint(
                                x: center.x + bevelOffset.width + strokeWidth * cos(angle),
                                y: center.y + bevelOffset.height + strokeWidth * sin(angle)
                            ),
                            anchor: .center
                        )
                    }
                }
                for i in 0..<steps {
                    let angle = Double(i) / Double(steps) * 2 * .pi
                    layer.draw(
                        outline,
                        at: CGPoint(x: center.x + strokeWidth * cos(angle), y: center.y + strokeWidth * sin(angle)),
                        anchor: .center
                    )
                }
                if fill == nil {
                    layer.blendMode = .destinationOut
                }
                layer.draw(body, at: center, anchor: .center)
            }
        }
        .frame(width: width, height: height)
    }

    /// 圆体粗数字每字约占 0.66 字号宽，两侧各留描边与余量
    private var width: CGFloat {
        fontSize * (CGFloat(text.count) * 0.66 + 0.24) + strokeWidth * 2
    }

    private var height: CGFloat {
        fontSize * 1.3 + strokeWidth * 2
    }
}

// MARK: - 金属着色

/// 一枚奖牌的金属明暗：高光 / 本色 / 暗部 + 光晕，以及暗色盘面渐变的亮端与暗端
struct MedalShading {
    let highlight: Color
    let base: Color
    let deep: Color
    let glow: Color
    let faceLight: Color
    let faceDark: Color
}

/// 外环的金属光泽：角向渐变，对角两处高光；lightShift 让高光随徽章翻转转动
private func metalRim(_ shading: MedalShading, lightShift: Double) -> AngularGradient {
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
        angle: .degrees(225 + lightShift)
    )
}

extension BadgeMetal {
    /// 铜 / 银 / 金的金属色 + 对应盘面（金铜暖灰、银冷蓝灰，取自 Fitness 徽章实测配色）
    var shading: MedalShading {
        switch self {
        case .gold:
            MedalShading(
                highlight: Color(red: 1.0, green: 0.97, blue: 0.66),
                base: Color(red: 0.96, green: 0.80, blue: 0.32),
                deep: Color(red: 0.47, green: 0.39, blue: 0.15),
                glow: Color(red: 1.0, green: 0.80, blue: 0.28),
                faceLight: Color(red: 0.20, green: 0.185, blue: 0.155),
                faceDark: Color(red: 0.105, green: 0.098, blue: 0.083)
            )
        case .silver:
            MedalShading(
                highlight: Color(red: 0.97, green: 0.98, blue: 1.0),
                base: Color(red: 0.78, green: 0.82, blue: 0.88),
                deep: Color(red: 0.36, green: 0.40, blue: 0.47),
                glow: Color(red: 0.72, green: 0.78, blue: 0.88),
                faceLight: Color(red: 0.155, green: 0.18, blue: 0.195),
                faceDark: Color(red: 0.082, green: 0.098, blue: 0.107)
            )
        case .bronze:
            MedalShading(
                highlight: Color(red: 1.0, green: 0.86, blue: 0.68),
                base: Color(red: 0.86, green: 0.57, blue: 0.32),
                deep: Color(red: 0.42, green: 0.24, blue: 0.10),
                glow: Color(red: 0.86, green: 0.55, blue: 0.30),
                faceLight: Color(red: 0.20, green: 0.165, blue: 0.13),
                faceDark: Color(red: 0.105, green: 0.085, blue: 0.065)
            )
        }
    }
}

extension AchievementBadge {
    /// 金属档用金银铜；其余徽章从 tint 派生金属三色，盘面带一点色调
    var shading: MedalShading {
        if let metal { return metal.shading }
        let c = tint.gradientColors
        return MedalShading(
            highlight: c[0].mixed(with: .white, ratio: 0.5),
            base: c[0],
            deep: c[1].mixed(with: .black, ratio: 0.35),
            glow: c[1],
            faceLight: Color(red: 0.15, green: 0.155, blue: 0.165).mixed(with: c[0], ratio: 0.08),
            faceDark: Color(red: 0.085, green: 0.088, blue: 0.095).mixed(with: c[0], ratio: 0.04)
        )
    }
}

extension Color {
    /// 按比例混入另一色（ratio=1 取 other），派生金属高光 / 暗部 / 盘面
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

extension UnitPoint {
    /// 屏幕坐标（y 向下、正角顺时针）里从中心指向 angle 方向的单位点：225° 为左上、45° 为右下
    init(angle: Double, radius: Double = 0.5) {
        let radians = angle * .pi / 180
        self.init(x: 0.5 + radius * cos(radians), y: 0.5 + radius * sin(radians))
    }
}

/// 正面鼓起的受光（圆底锅的锅底）：左上亮斑 + 右下弧边压暗，让平面盘面读出凸面曲率；光向随 lightShift 转
struct DomeSheen: View {
    let outline: AnyShape
    let size: CGFloat
    var lightShift: Double = 0

    var body: some View {
        ZStack {
            outline.fill(
                RadialGradient(
                    colors: [Color.white.opacity(0.18), Color.white.opacity(0.05), .clear],
                    center: UnitPoint(angle: 225 + lightShift, radius: 0.30),
                    startRadius: 0,
                    endRadius: size * 0.55
                )
            )
            outline.fill(
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0.5),
                        .init(color: Color.black.opacity(0.16), location: 0.84),
                        .init(color: Color.black.opacity(0.28), location: 1.0)
                    ],
                    startPoint: UnitPoint(angle: 225 + lightShift),
                    endPoint: UnitPoint(angle: 45 + lightShift)
                )
            )
        }
    }
}

// MARK: - 轮廓几何

/// 某轮廓下内芯 / 徽标的几何参数（比例均相对边长）
private struct FormMetrics {
    /// 内芯相对外轮廓的缩放，留出约 4% 的细金属环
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
            FormMetrics(innerScale: 0.92, anchor: .center, emblemOffset: .zero, emblemScale: 1, waveBaselines: (0.60, 0.72))
        case .roundedRect:
            FormMetrics(innerScale: 0.92, anchor: .center, emblemOffset: .zero, emblemScale: 1, waveBaselines: (0.60, 0.72))
        case .triangle:
            // 三角形形心偏下（0.633），绕形心缩内芯才能三边留边均匀
            FormMetrics(innerScale: 0.85, anchor: UnitPoint(x: 0.5, y: 0.633), emblemOffset: CGSize(width: 0, height: 0.12), emblemScale: 0.90, waveBaselines: (0.62, 0.72))
        case .shield:
            FormMetrics(innerScale: 0.91, anchor: .center, emblemOffset: .zero, emblemScale: 0.98, waveBaselines: (0.58, 0.70))
        case .hexagon:
            FormMetrics(innerScale: 0.90, anchor: .center, emblemOffset: .zero, emblemScale: 1, waveBaselines: (0.60, 0.72))
        case .diamond:
            // 菱形内芯只有中间一半宽，徽标缩小、水波上移才看得见
            FormMetrics(innerScale: 0.875, anchor: .center, emblemOffset: .zero, emblemScale: 0.88, waveBaselines: (0.56, 0.64))
        case .roundShield:
            FormMetrics(innerScale: 0.88, anchor: UnitPoint(x: 0.5, y: 0.48), emblemOffset: CGSize(width: 0, height: 0.015), emblemScale: 0.98, waveBaselines: (0.60, 0.72))
        case .tile:
            FormMetrics(innerScale: 0.88, anchor: UnitPoint(x: 0.5, y: 0.54), emblemOffset: CGSize(width: 0, height: 0.045), emblemScale: 0.98, waveBaselines: (0.60, 0.72))
        case .pentagon:
            FormMetrics(innerScale: 0.88, anchor: UnitPoint(x: 0.5, y: 0.50), emblemOffset: CGSize(width: 0, height: 0.05), emblemScale: 0.98, waveBaselines: (0.60, 0.72))
        case .deltaShield:
            // 下尖三角形：三行字标（含距离行）要落在收窄之前，上移并缩一圈
            FormMetrics(innerScale: 0.88, anchor: UnitPoint(x: 0.5, y: 0.46), emblemOffset: CGSize(width: 0, height: -0.075), emblemScale: 0.86, waveBaselines: (0.60, 0.72))
        }
    }

    func outline(size: CGFloat) -> AnyShape {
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
            AnyShape(RoundedPolygon(points: Self.hexagonPoints, corner: Self.hexagonCorner))
        case .diamond:
            AnyShape(RoundedPolygon(points: Self.diamondPoints, corner: 0.10))
        case .roundShield:
            AnyShape(RoundShieldShape())
        case .tile:
            AnyShape(TileShape())
        case .pentagon:
            AnyShape(RoundedPolygon(points: Self.pentagonPoints, corner: Self.pentagonCorner))
        case .deltaShield:
            AnyShape(DeltaShieldShape())
        }
    }

    /// 归一化顶点（0...1），按画框映射
    private static let trianglePoints: [CGPoint] = [
        CGPoint(x: 0.5, y: 0.06),
        CGPoint(x: 0.93, y: 0.92),
        CGPoint(x: 0.07, y: 0.92)
    ]

    /// 尖顶六边形：圆角裁后可见高宽比 1.108、竖边占可见高三成、斜边外推断角在 0.257，按 Fitness 月度徽章实测
    fileprivate static let hexagonPoints: [CGPoint] = [
        CGPoint(x: 0.5, y: 0.040),
        CGPoint(x: 0.90, y: 0.285),
        CGPoint(x: 0.90, y: 0.715),
        CGPoint(x: 0.5, y: 0.960),
        CGPoint(x: 0.10, y: 0.715),
        CGPoint(x: 0.10, y: 0.285)
    ]

    fileprivate static let hexagonCorner: CGFloat = 0.066

    private static let diamondPoints: [CGPoint] = [
        CGPoint(x: 0.5, y: 0.05),
        CGPoint(x: 0.95, y: 0.5),
        CGPoint(x: 0.5, y: 0.95),
        CGPoint(x: 0.05, y: 0.5)
    ]

    /// 尖顶房形五边形：屋顶两坡 + 直立两侧 + 平底，底宽给「BACK / STROKE」字标留位
    fileprivate static let pentagonPoints: [CGPoint] = [
        CGPoint(x: 0.50, y: 0.050),
        CGPoint(x: 0.94, y: 0.360),
        CGPoint(x: 0.94, y: 0.930),
        CGPoint(x: 0.06, y: 0.930),
        CGPoint(x: 0.06, y: 0.360)
    ]

    fileprivate static let pentagonCorner: CGFloat = 0.095
}

/// 圆形盾：上半圆 + 两侧弧边收到底部尖角（自由泳徽章轮廓）
private struct RoundShieldShape: Shape {
    func path(in rect: CGRect) -> Path {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * rect.width, y: rect.minY + y * rect.height)
        }
        var path = Path()
        path.move(to: p(0.06, 0.46))
        path.addArc(
            center: p(0.50, 0.46),
            radius: rect.width * 0.44,
            startAngle: .degrees(180),
            endAngle: .degrees(360),
            clockwise: false
        )
        path.addCurve(to: p(0.50, 0.95), control1: p(0.94, 0.66), control2: p(0.70, 0.90))
        path.addCurve(to: p(0.06, 0.46), control1: p(0.30, 0.90), control2: p(0.06, 0.66))
        path.closeSubpath()
        return path
    }
}

/// 瓦片形：平顶圆角 + 直侧边 + 下垂弧底，像一张挂着的屋瓦（蛙泳徽章轮廓）
private struct TileShape: Shape {
    func path(in rect: CGRect) -> Path {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * rect.width, y: rect.minY + y * rect.height)
        }
        var path = Path()
        path.move(to: p(0.17, 0.14))
        path.addLine(to: p(0.83, 0.14))
        path.addQuadCurve(to: p(0.94, 0.25), control: p(0.94, 0.14))
        path.addLine(to: p(0.94, 0.66))
        path.addCurve(to: p(0.50, 0.95), control1: p(0.94, 0.86), control2: p(0.76, 0.95))
        path.addCurve(to: p(0.06, 0.66), control1: p(0.24, 0.95), control2: p(0.06, 0.86))
        path.addLine(to: p(0.06, 0.25))
        path.addQuadCurve(to: p(0.17, 0.14), control: p(0.06, 0.14))
        path.closeSubpath()
        return path
    }
}

/// 三角盾：微拱平顶 + 外鼓弧侧收到底部尖角，倒三角的盾式变体（蝶泳徽章轮廓）
private struct DeltaShieldShape: Shape {
    func path(in rect: CGRect) -> Path {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * rect.width, y: rect.minY + y * rect.height)
        }
        var path = Path()
        path.move(to: p(0.50, 0.955))
        path.addCurve(to: p(0.915, 0.185), control1: p(0.68, 0.74), control2: p(0.87, 0.44))
        path.addQuadCurve(to: p(0.855, 0.108), control: p(0.945, 0.115))
        path.addQuadCurve(to: p(0.145, 0.108), control: p(0.50, 0.045))
        path.addQuadCurve(to: p(0.085, 0.185), control: p(0.055, 0.115))
        path.addCurve(to: p(0.50, 0.955), control1: p(0.13, 0.44), control2: p(0.32, 0.74))
        path.closeSubpath()
        return path
    }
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
