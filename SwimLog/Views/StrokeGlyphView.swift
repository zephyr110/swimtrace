import SwiftUI

/// 自绘泳姿动物剪影：SF Symbols 没有海豚 / 蝴蝶 / 青蛙 / 海獭，按 SF Symbols 实心剪影风格（粗轮廓 + 负形眼洞）用 Path 画
struct StrokeGlyphView: View {
    let glyph: BadgeGlyph

    var body: some View {
        switch glyph {
        case .dolphin: DolphinGlyph()
        case .butterfly: ButterflyGlyph()
        case .frog: FrogGlyph()
        case .otter: OtterGlyph()
        }
    }
}

// 形状按 100×100 设计坐标绘制，经 dp / dr 映射进画框
private func dp(_ x: CGFloat, _ y: CGFloat, _ r: CGRect) -> CGPoint {
    CGPoint(x: r.minX + x / 100 * r.width, y: r.minY + y / 100 * r.height)
}

private func dr(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGRect) -> CGRect {
    CGRect(x: r.minX + x / 100 * r.width,
           y: r.minY + y / 100 * r.height,
           width: w / 100 * r.width,
           height: h / 100 * r.height)
}

// MARK: - 海豚（跃起弧带，头朝右）

private struct DolphinGlyph: View {
    var body: some View {
        ZStack {
            DolphinBodyShape().fill(.foreground, style: FillStyle(eoFill: true))
            DolphinFinsShape().fill(.foreground)
        }
    }
}

private struct DolphinBodyShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        // 外沿：尾 → 背 → 额 → 吻尖
        path.move(to: dp(10, 76, rect))
        path.addCurve(to: dp(52, 14, rect), control1: dp(12, 48, rect), control2: dp(26, 20, rect))
        path.addCurve(to: dp(96, 42, rect), control1: dp(70, 8, rect), control2: dp(88, 24, rect))
        // 吻尖 → 下颌
        path.addCurve(to: dp(86, 48, rect), control1: dp(99, 48, rect), control2: dp(92, 50, rect))
        // 腹侧返回尾部
        path.addCurve(to: dp(54, 40, rect), control1: dp(78, 46, rect), control2: dp(66, 42, rect))
        path.addCurve(to: dp(14, 78, rect), control1: dp(34, 42, rect), control2: dp(20, 58, rect))
        path.closeSubpath()
        path.addEllipse(in: dr(74.2, 30.2, 5.6, 5.6, rect))  // 眼洞
        return path
    }
}

private struct DolphinFinsShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        // 背鳍
        path.move(to: dp(46, 15, rect))
        path.addQuadCurve(to: dp(38, 0, rect), control: dp(38, 6, rect))
        path.addQuadCurve(to: dp(64, 16, rect), control: dp(52, 6, rect))
        path.closeSubpath()
        // 尾鳍上叶
        path.move(to: dp(12, 72, rect))
        path.addQuadCurve(to: dp(0, 56, rect), control: dp(0, 66, rect))
        path.addQuadCurve(to: dp(12, 66, rect), control: dp(4, 62, rect))
        path.closeSubpath()
        // 尾鳍下叶
        path.move(to: dp(14, 76, rect))
        path.addQuadCurve(to: dp(4, 92, rect), control: dp(2, 80, rect))
        path.addQuadCurve(to: dp(16, 74, rect), control: dp(8, 84, rect))
        path.closeSubpath()
        // 胸鳍
        path.move(to: dp(58, 41, rect))
        path.addQuadCurve(to: dp(46, 62, rect), control: dp(48, 48, rect))
        path.addQuadCurve(to: dp(68, 44, rect), control: dp(56, 58, rect))
        path.closeSubpath()
        return path
    }
}

// MARK: - 蝴蝶（四瓣圆翼）

private struct ButterflyGlyph: View {
    var body: some View {
        ZStack {
            ButterflyWingsShape().fill(.foreground)
            ButterflyBodyShape().fill(.foreground)
            ButterflyAntennaeShape().fill(.foreground)
        }
    }
}

private struct ButterflyWingsShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        // 上翅大、下翅小，下翅略贴身体
        path.addEllipse(in: dr(3, 2, 44, 46, rect))
        path.addEllipse(in: dr(53, 2, 44, 46, rect))
        path.addEllipse(in: dr(19, 52, 30, 34, rect))
        path.addEllipse(in: dr(51, 52, 30, 34, rect))
        return path
    }
}

private struct ButterflyBodyShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.addEllipse(in: dr(46, 24, 8, 52, rect))
        path.addEllipse(in: dr(43.5, 14, 13, 13, rect))
        return path
    }
}

private struct ButterflyAntennaeShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        for mirror in [false, true] {
            func x(_ v: CGFloat) -> CGFloat { mirror ? 100 - v : v }
            var stroke = Path()
            stroke.move(to: dp(x(48), 18, rect))
            stroke.addQuadCurve(to: dp(x(38), 5, rect), control: dp(x(41), 11, rect))
            path.addPath(stroke.strokedPath(StrokeStyle(lineWidth: rect.width * 0.035, lineCap: .round)))
        }
        return path
    }
}

// MARK: - 青蛙（正面脸）

private struct FrogGlyph: View {
    var body: some View {
        FrogShape().fill(.foreground, style: FillStyle(eoFill: true))
    }
}

private struct FrogShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: dp(50, 96, rect))
        path.addCurve(to: dp(8, 72, rect), control1: dp(24, 96, rect), control2: dp(8, 86, rect))
        path.addCurve(to: dp(12, 26, rect), control1: dp(8, 60, rect), control2: dp(8, 40, rect))
        // 左眼包骑在头顶
        path.addQuadCurve(to: dp(27, 10, rect), control: dp(12, 11, rect))
        path.addQuadCurve(to: dp(42, 26, rect), control: dp(42, 11, rect))
        // 两眼间凹谷
        path.addQuadCurve(to: dp(58, 26, rect), control: dp(50, 40, rect))
        // 右眼包
        path.addQuadCurve(to: dp(73, 10, rect), control: dp(58, 11, rect))
        path.addQuadCurve(to: dp(88, 26, rect), control: dp(88, 11, rect))
        path.addCurve(to: dp(92, 72, rect), control1: dp(92, 40, rect), control2: dp(92, 60, rect))
        path.addCurve(to: dp(50, 96, rect), control1: dp(92, 86, rect), control2: dp(76, 96, rect))
        path.closeSubpath()
        path.addEllipse(in: dr(21.5, 18.5, 11, 11, rect))  // 眼洞
        path.addEllipse(in: dr(67.5, 18.5, 11, 11, rect))
        // 嘴线
        var mouth = Path()
        mouth.move(to: dp(32, 62, rect))
        mouth.addQuadCurve(to: dp(68, 62, rect), control: dp(50, 76, rect))
        path.addPath(mouth.strokedPath(StrokeStyle(lineWidth: rect.width * 0.05, lineCap: .round)))
        return path
    }
}

// MARK: - 海獭（正面脸：小耳 + 大鼻 + 胡须）

private struct OtterGlyph: View {
    var body: some View {
        ZStack {
            OtterEarsShape().fill(.foreground)
            OtterHeadShape().fill(.foreground, style: FillStyle(eoFill: true))
            OtterWhiskersShape().fill(.foreground)
        }
    }
}

private struct OtterEarsShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        // 小耳压低头两侧，别像仓鼠那样长在头顶正中
        path.addEllipse(in: dr(18.5, 28.6, 14, 14, rect))
        path.addEllipse(in: dr(67.5, 28.6, 14, 14, rect))
        return path
    }
}

private struct OtterHeadShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.addEllipse(in: dr(18, 26, 64, 54, rect))  // 宽扁头
        path.addEllipse(in: dr(33, 43, 8, 8, rect))    // 眼洞
        path.addEllipse(in: dr(59, 43, 8, 8, rect))
        path.addEllipse(in: dr(44.5, 53.5, 11, 7, rect))  // 鼻洞
        // 鼻下两小弧成 w 嘴
        for mirror in [false, true] {
            func x(_ v: CGFloat) -> CGFloat { mirror ? 100 - v : v }
            var mouth = Path()
            mouth.move(to: dp(x(50), 63, rect))
            mouth.addQuadCurve(to: dp(x(41), 64, rect), control: dp(x(45), 68, rect))
            path.addPath(mouth.strokedPath(StrokeStyle(lineWidth: rect.width * 0.032, lineCap: .round)))
        }
        return path
    }
}

private struct OtterWhiskersShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let pairs: [(CGPoint, CGPoint)] = [
            (CGPoint(x: 35, y: 61), CGPoint(x: 7, y: 55)),
            (CGPoint(x: 34, y: 66), CGPoint(x: 4, y: 65)),
            (CGPoint(x: 35, y: 71), CGPoint(x: 8, y: 77))
        ]
        for (start, end) in pairs {
            for mirror in [false, true] {
                func x(_ v: CGFloat) -> CGFloat { mirror ? 100 - v : v }
                var stroke = Path()
                stroke.move(to: dp(x(start.x), start.y, rect))
                stroke.addLine(to: dp(x(end.x), end.y, rect))
                path.addPath(stroke.strokedPath(StrokeStyle(lineWidth: rect.width * 0.035, lineCap: .round)))
            }
        }
        return path
    }
}
