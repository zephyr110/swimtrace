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
                grain(outline: outline)
            } else {
                locked(outline: outline, metrics: metrics)
            }
        }
        .frame(width: size, height: size)
        // 缎面金属不发光：收掉霓虹光晕，只留一圈很淡的边光托色 + 落地暗影
        .shadow(color: isEarned ? shading.glow.opacity(0.15) : .clear, radius: size * 0.055, y: size * 0.02)
        .shadow(color: isEarned ? Color.black.opacity(0.32) : .clear, radius: size * 0.05, y: size * 0.028)
    }

    /// 缎面细颗粒，裁到轮廓里给金属面一层磨砂微纹
    private func grain(outline: AnyShape) -> some View {
        MetalGrain.tile
            .frame(width: size, height: size)
            .clipShape(outline)
            .allowsHitTesting(false)
    }

    /// 内芯：左上受光、右下背光的暗色盘面（金铜偏暖灰、银偏冷蓝灰）+ 底部两道水波 + 贴环暗槽
    private func face(outline: AnyShape, shading: MedalShading) -> some View {
        let waves = badge.form.metrics.waveBaselines
        return ZStack {
            outline.fill(
                LinearGradient(
                    colors: [shading.faceDark, shading.faceLight],
                    startPoint: .bottomTrailing,
                    endPoint: .topLeading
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
            stops: [
                .init(color: shading.highlight.opacity(0.85), location: 0.0),
                .init(color: shading.highlight.opacity(0.28), location: 0.34),
                .init(color: shading.highlight.opacity(0.06), location: 0.58),
                .init(color: Color.black.opacity(0.32), location: 1.0)
            ],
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

    /// 徽标浮雕：由左上受光的缎面金属渐变（不是上亮下暗的釉面反光）+ 下方投影 + 上方提亮；nil 为未获得的平涂灰
    @ViewBuilder
    private func emblem(shading: MedalShading?) -> some View {
        if let shading {
            emblemShape
                .foregroundStyle(
                    LinearGradient(
                        stops: [
                            .init(color: shading.highlight, location: 0.0),
                            .init(color: shading.highlight.mixed(with: shading.base, ratio: 0.55), location: 0.20),
                            .init(color: shading.base, location: 0.46),
                            .init(color: shading.base.mixed(with: shading.deep, ratio: 0.42), location: 0.74),
                            .init(color: shading.base.mixed(with: shading.deep, ratio: 0.70), location: 1.0)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .shadow(color: Color.black.opacity(0.45), radius: size * 0.02, y: size * 0.016)
                .shadow(color: shading.highlight.opacity(0.18), radius: 0.5, y: -0.6)
        } else {
            emblemShape
                .foregroundStyle(Color(white: 0.23))
        }
    }

    @ViewBuilder
    private var emblemShape: some View {
        ZStack {
            if let accent = badge.accent {
                BadgeAccentView(accent: accent, size: size)
            }
            emblemCore
                // 飘带占内芯下部，徽标上提让位
                .offset(y: badge.accent == .ribbon ? -size * 0.075 : 0)
        }
    }

    @ViewBuilder
    private var emblemCore: some View {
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
        case .strait(let id), .ocean(let id):
            MapSilhouetteView(silhouetteID: id, size: size)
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
        let silver = BadgeMetal.silver.shading
        ZStack {
            if isEarned {
                hex.fill(monthlyRim(silver, lightShift: lightShift))
                // 颗粒垫在盘面前面，只在银边一圈露出来（搪瓷面不能被磨砂）
                MetalGrain.tile
                    .frame(width: size, height: size)
                    .clipShape(hex)
                face(month: badge.monthlyYearMonth?.month ?? 0, year: badge.monthlyYearMonth?.year ?? 0)
                hex.stroke(
                    LinearGradient(
                        colors: [silver.highlight.opacity(0.60), silver.highlight.opacity(0.08), Color.black.opacity(0.30)],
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
        .shadow(color: isEarned ? Color.white.opacity(0.06) : .clear, radius: size * 0.05, y: size * 0.02)
        .shadow(color: isEarned ? Color.black.opacity(0.30) : .clear, radius: size * 0.05, y: size * 0.028)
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

    /// 银环缎面受光：右上到顶一道宽亮带，向右下放缓转暗，随翻转转动
    private func monthlyRim(_ silver: MedalShading, lightShift: Double) -> AngularGradient {
        let dark = silver.deep.mixed(with: .black, ratio: 0.25)
        return AngularGradient(
            stops: [
                .init(color: silver.highlight, location: 0.00),
                .init(color: silver.highlight, location: 0.17),
                .init(color: silver.highlight.mixed(with: silver.base, ratio: 0.50), location: 0.28),
                .init(color: silver.base.mixed(with: dark, ratio: 0.50), location: 0.40),
                .init(color: dark, location: 0.54),
                .init(color: silver.base.mixed(with: dark, ratio: 0.70), location: 0.66),
                .init(color: silver.base.mixed(with: dark, ratio: 0.18), location: 0.78),
                .init(color: silver.highlight.mixed(with: silver.base, ratio: 0.45), location: 0.88),
                .init(color: silver.highlight, location: 0.94),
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

    /// 月份数字一律是窄体粗描边数字（「1」也用字形，不再画竖条圆环）；
    /// 一位数撑满盘面，两位数缩小字号、整体略靠上，上下被盘缘与斜切角裁掉
    private func monthNumbers(_ month: Int, faceSize: CGFloat, fill: Color?, stroke: Color, bevel: Color?) -> some View {
        let edge = CGSize(width: faceSize * Self.inlayOffset.width, height: faceSize * Self.inlayOffset.height)
        let twoDigits = month >= 10
        return BadgeOutlineText(
            text: "\(month)",
            fontSize: faceSize * (twoDigits ? 0.64 : 0.78),
            weight: .semibold,
            design: .default,
            fontWidth: .condensed,
            fill: fill,
            stroke: stroke,
            strokeWidth: faceSize * 0.032,
            bevel: bevel,
            bevelOffset: edge
        )
        .position(x: faceSize * (twoDigits ? 0.44 : 0.391), y: faceSize * (twoDigits ? 0.345 : 0.426))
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

/// 外环的缎面光泽：左上受光一道宽而柔的亮带，平缓落到右下暗面（不是镜面式双高光）；
/// lightShift 让受光随徽章翻转转动
private func metalRim(_ shading: MedalShading, lightShift: Double) -> AngularGradient {
    AngularGradient(
        stops: [
            .init(color: shading.highlight, location: 0.00),
            .init(color: shading.highlight.mixed(with: shading.base, ratio: 0.45), location: 0.08),
            .init(color: shading.base, location: 0.20),
            .init(color: shading.base.mixed(with: shading.deep, ratio: 0.40), location: 0.34),
            .init(color: shading.deep, location: 0.52),
            .init(color: shading.base.mixed(with: shading.deep, ratio: 0.65), location: 0.66),
            .init(color: shading.base.mixed(with: shading.deep, ratio: 0.12), location: 0.82),
            .init(color: shading.highlight.mixed(with: shading.base, ratio: 0.50), location: 0.94),
            .init(color: shading.highlight, location: 1.00)
        ],
        center: .center,
        angle: .degrees(225 + lightShift)
    )
}

extension BadgeMetal {
    /// 铜 / 银 / 金的缎面氧化铝色 + 对应盘面（金铜暖灰、银冷蓝灰）：
    /// 高光掺白但不打满纯白，本色略收饱和，明暗对比比镜面金属平
    var shading: MedalShading {
        switch self {
        case .gold:
            MedalShading(
                highlight: Color(red: 1.0, green: 0.95, blue: 0.74),
                base: Color(red: 0.90, green: 0.77, blue: 0.40),
                deep: Color(red: 0.47, green: 0.38, blue: 0.18),
                glow: Color(red: 1.0, green: 0.80, blue: 0.28),
                faceLight: Color(red: 0.20, green: 0.185, blue: 0.155),
                faceDark: Color(red: 0.105, green: 0.098, blue: 0.083)
            )
        case .silver:
            MedalShading(
                highlight: Color(red: 0.94, green: 0.96, blue: 0.99),
                base: Color(red: 0.73, green: 0.77, blue: 0.83),
                deep: Color(red: 0.35, green: 0.39, blue: 0.45),
                glow: Color(red: 0.72, green: 0.78, blue: 0.88),
                faceLight: Color(red: 0.155, green: 0.18, blue: 0.195),
                faceDark: Color(red: 0.082, green: 0.098, blue: 0.107)
            )
        case .bronze:
            MedalShading(
                highlight: Color(red: 0.97, green: 0.85, blue: 0.68),
                base: Color(red: 0.80, green: 0.55, blue: 0.33),
                deep: Color(red: 0.40, green: 0.25, blue: 0.13),
                glow: Color(red: 0.86, green: 0.55, blue: 0.30),
                faceLight: Color(red: 0.20, green: 0.165, blue: 0.13),
                faceDark: Color(red: 0.105, green: 0.085, blue: 0.065)
            )
        }
    }
}

extension AchievementBadge {
    /// 金属档用金银铜；其余徽章从 tint 派生缎面金属三色：本色掺一点氧化铝冷灰，高光掺灰白不掺纯白
    var shading: MedalShading {
        if let metal { return metal.shading }
        let c = tint.gradientColors
        let satin = Color(red: 0.80, green: 0.83, blue: 0.88)
        return MedalShading(
            highlight: c[0].mixed(with: satin, ratio: 0.58),
            base: c[0].mixed(with: satin, ratio: 0.14),
            deep: c[1].mixed(with: .black, ratio: 0.42),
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

/// 缎面受光：左上到右下一条宽而柔的受光带 + 背光侧压暗，让平面盘面读出微凸曲率；光向随 lightShift 转
/// 不用白亮斑——那是釉面/塑料的点状反光，缎面氧化铝是漫反射的宽带
struct DomeSheen: View {
    let outline: AnyShape
    let size: CGFloat
    var lightShift: Double = 0

    var body: some View {
        ZStack {
            outline.fill(
                LinearGradient(
                    stops: [
                        .init(color: Color.white.opacity(0.04), location: 0.0),
                        .init(color: Color.white.opacity(0.10), location: 0.24),
                        .init(color: Color.white.opacity(0.05), location: 0.46),
                        .init(color: .clear, location: 0.62),
                        .init(color: Color.black.opacity(0.10), location: 0.84),
                        .init(color: Color.black.opacity(0.22), location: 1.0)
                    ],
                    startPoint: UnitPoint(angle: 225 + lightShift),
                    endPoint: UnitPoint(angle: 45 + lightShift)
                )
            )
            // 盘面边缘法线转离镜头，反光变暗：一圈很轻的穹顶暗边
            outline.fill(
                RadialGradient(
                    colors: [.clear, .clear, Color.black.opacity(0.16)],
                    center: .center,
                    startRadius: size * 0.28,
                    endRadius: size * 0.56
                )
            )
        }
    }
}

/// 氧化铝缎面细颗粒：固定种子的白噪声平铺小图（明粒白 / 暗粒黑，alpha 很淡），整枚币罩一层微纹理
enum MetalGrain {
    static let tile: Image = {
        let dim = 64
        var pixels = [UInt8](repeating: 0, count: dim * dim * 4)
        var state: UInt64 = 0x9E3779B97F4A7C15
        func next() -> Float {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return Float(state >> 40) / Float(1 << 24)
        }
        for i in 0..<(dim * dim) {
            let delta = next() * 2 - 1
            let alpha = UInt8(abs(delta) * 0.12 * 255)
            let tone: UInt8 = delta >= 0 ? alpha : 0
            pixels[i * 4] = tone
            pixels[i * 4 + 1] = tone
            pixels[i * 4 + 2] = tone
            pixels[i * 4 + 3] = alpha
        }
        let provider = CGDataProvider(data: Data(pixels) as CFData)!
        let cg = CGImage(
            width: dim,
            height: dim,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: dim * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: provider,
            decode: nil,
            shouldInterpolate: false,
            intent: .defaultIntent
        )!
        // 3 倍图比例：1 像素 = 1 设备像素，铺在徽章上是细砂粒
        return Image(decorative: cg, scale: 3).resizable(resizingMode: .tile)
    }()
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
        case .octagon:
            // 内缩比圆多让一点：方角缩到 0.90 后仍贴得住八条边
            FormMetrics(innerScale: 0.90, anchor: .center, emblemOffset: .zero, emblemScale: 1, waveBaselines: (0.60, 0.72))
        case .rosette:
            // 花边内缩后瓣谷留出的环宽与圆一致
            FormMetrics(innerScale: 0.90, anchor: .center, emblemOffset: .zero, emblemScale: 1, waveBaselines: (0.60, 0.72))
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
        case .octagon:
            AnyShape(RoundedPolygon(points: Self.octagonPoints, corner: 0.085))
        case .rosette:
            AnyShape(ScallopShape(petals: 12, depth: 0.06))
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

    /// 尖顶房形五边形：屋顶两坡 + 直立两侧 + 平底，底宽给「FREE / STYLE」字标留位
    fileprivate static let pentagonPoints: [CGPoint] = [
        CGPoint(x: 0.50, y: 0.050),
        CGPoint(x: 0.94, y: 0.360),
        CGPoint(x: 0.94, y: 0.930),
        CGPoint(x: 0.06, y: 0.930),
        CGPoint(x: 0.06, y: 0.360)
    ]

    fileprivate static let pentagonCorner: CGFloat = 0.095

    /// 正八边形：外接圆半径 0.47，四个正方向各一条平边（22.5° + 45°·k 取点）
    private static let octagonPoints: [CGPoint] = [
        CGPoint(x: 0.934, y: 0.680),
        CGPoint(x: 0.680, y: 0.934),
        CGPoint(x: 0.320, y: 0.934),
        CGPoint(x: 0.066, y: 0.680),
        CGPoint(x: 0.066, y: 0.320),
        CGPoint(x: 0.320, y: 0.066),
        CGPoint(x: 0.680, y: 0.066),
        CGPoint(x: 0.934, y: 0.320)
    ]
}

/// 花边圆：半径随角度余弦起伏的 12 瓣齿缘（全周光滑、无拐角），瓣顶朝正上方
private struct ScallopShape: Shape {
    var petals = 12
    /// 瓣谷相对瓣顶的半径落差（占外接半径）
    var depth: CGFloat = 0.06

    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) / 2
        let samples = petals * 12
        var path = Path()
        for i in 0..<samples {
            let angle = 2 * .pi * CGFloat(i) / CGFloat(samples) - .pi / 2
            let r = radius * (1 - depth + depth * cos(CGFloat(petals) * (angle + .pi / 2)))
            let point = CGPoint(x: center.x + r * cos(angle), y: center.y + r * sin(angle))
            if i == 0 {
                path.move(to: point)
            } else {
                path.addLine(to: point)
            }
        }
        path.closeSubpath()
        return path
    }
}

/// 内芯点缀：同心双圆环刻纹 / 底部燕尾飘带横幅；填色走前景样式，与徽标共用金属渐变
private struct BadgeAccentView: View {
    let accent: BadgeAccent
    let size: CGFloat

    var body: some View {
        switch accent {
        case .rings:
            ZStack {
                Circle()
                    .stroke(.foreground, lineWidth: size * 0.013)
                    .frame(width: size * 0.80, height: size * 0.80)
                Circle()
                    .stroke(.foreground, lineWidth: size * 0.013)
                    .frame(width: size * 0.64, height: size * 0.64)
            }
        case .ribbon:
            RibbonBannerShape()
                .fill()
                .frame(width: size * 0.54, height: size * 0.15)
                .offset(y: size * 0.17)
        }
    }
}

/// 飘带横幅：横带两端各剪一个燕尾缺口
private struct RibbonBannerShape: Shape {
    func path(in rect: CGRect) -> Path {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * rect.width, y: rect.minY + y * rect.height)
        }
        var path = Path()
        path.move(to: p(0, 0))
        path.addLine(to: p(1, 0))
        path.addLine(to: p(0.82, 0.5))
        path.addLine(to: p(1, 1))
        path.addLine(to: p(0, 1))
        path.addLine(to: p(0.18, 0.5))
        path.closeSubpath()
        return path
    }
}

/// 圆形盾：上半圆 + 两侧弧边收到底部尖角（仰泳徽章轮廓）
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
