import SwiftUI

/// 自绘泳姿徽标：SF Symbols 没有分泳姿的符号，按它的实心人物语汇（圆头 + 粗圆头线条 + 实线水波与点线）画四个泳者
struct StrokeGlyphView: View {
    let glyph: BadgeGlyph

    var body: some View {
        StrokeFigureShape(glyph: glyph).fill(.foreground)
    }
}

/// 全部形状按 100×100 设计坐标绘制，线宽随画框边长缩放，经 pt / dr 映射进画框
private struct StrokeFigureShape: Shape {
    let glyph: BadgeGlyph

    /// 人物线宽（占画框边长）
    private static let limbWidth: CGFloat = 0.105
    /// 水波线宽（占画框边长）
    private static let waveWidth: CGFloat = 0.065
    /// 点线半径（设计坐标）
    private static let dotRadius: CGFloat = 3.4

    func path(in rect: CGRect) -> Path {
        var path = Path()
        addWater(&path, rect)
        switch glyph {
        case .freestyle:
            // 侧视朝右：高肘移臂 + 楔形躯干
            addHead(&path, rect, 67, 36)
            addPolygon(&path, rect, [(53, 48), (64, 55), (43, 62), (23, 55)])
            addStroke(&path, rect, Self.limbWidth) { line in
                line.move(to: pt(9, 42, rect))
                line.addLine(to: pt(28, 24, rect))
                line.addLine(to: pt(54, 50, rect))
            }
        case .breaststroke:
            // 正面：双臂外划下压 + 躯干
            addHead(&path, rect, 50, 26)
            addPolygon(&path, rect, [(40, 40), (60, 40), (54, 60), (46, 60)])
            addStroke(&path, rect, Self.limbWidth) { line in
                line.move(to: pt(42, 43, rect))
                line.addCurve(to: pt(10, 62, rect), control1: pt(26, 41, rect), control2: pt(10, 48, rect))
                line.move(to: pt(58, 43, rect))
                line.addCurve(to: pt(90, 62, rect), control1: pt(74, 41, rect), control2: pt(90, 48, rect))
            }
        case .backstroke:
            // 侧视仰卧：横杆躯干 + 一臂后摆
            addHead(&path, rect, 69, 44)
            addStroke(&path, rect, Self.limbWidth) { line in
                line.move(to: pt(12, 59, rect))
                line.addLine(to: pt(51, 51, rect))
                line.move(to: pt(47, 50, rect))
                line.addLine(to: pt(29, 12, rect))
            }
        case .butterfly:
            // 正面：双翼外展 + 躯干
            addHead(&path, rect, 50, 26)
            addPolygon(&path, rect, [(40, 40), (60, 40), (54, 60), (46, 60)])
            addStroke(&path, rect, Self.limbWidth) { line in
                line.move(to: pt(42, 44, rect))
                line.addCurve(to: pt(6, 38, rect), control1: pt(30, 34, rect), control2: pt(16, 32, rect))
                line.move(to: pt(58, 44, rect))
                line.addCurve(to: pt(94, 38, rect), control1: pt(70, 34, rect), control2: pt(84, 32, rect))
            }
        }
        return path
    }

    private func pt(_ x: CGFloat, _ y: CGFloat, _ r: CGRect) -> CGPoint {
        CGPoint(x: r.minX + x / 100 * r.width, y: r.minY + y / 100 * r.height)
    }

    private func dr(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGRect) -> CGRect {
        CGRect(x: r.minX + x / 100 * r.width,
               y: r.minY + y / 100 * r.height,
               width: w / 100 * r.width,
               height: h / 100 * r.height)
    }

    private func addHead(_ path: inout Path, _ rect: CGRect, _ cx: CGFloat, _ cy: CGFloat) {
        path.addEllipse(in: dr(cx - 10.5, cy - 10.5, 21, 21, rect))
    }

    private func addPolygon(_ path: inout Path, _ rect: CGRect, _ points: [(CGFloat, CGFloat)]) {
        guard let first = points.first else { return }
        path.move(to: pt(first.0, first.1, rect))
        for (x, y) in points.dropFirst() {
            path.addLine(to: pt(x, y, rect))
        }
        path.closeSubpath()
    }

    private func addStroke(_ path: inout Path, _ rect: CGRect, _ width: CGFloat, _ build: (inout Path) -> Void) {
        var line = Path()
        build(&line)
        path.addPath(line.strokedPath(StrokeStyle(lineWidth: rect.width * width, lineCap: .round, lineJoin: .round)))
    }

    private func addWater(_ path: inout Path, _ rect: CGRect) {
        addStroke(&path, rect, Self.waveWidth) { line in
            line.move(to: pt(5, 76, rect))
            line.addCurve(to: pt(29, 76, rect), control1: pt(13, 70, rect), control2: pt(21, 70, rect))
            line.addCurve(to: pt(53, 76, rect), control1: pt(37, 82, rect), control2: pt(45, 82, rect))
            line.addCurve(to: pt(77, 76, rect), control1: pt(61, 70, rect), control2: pt(69, 70, rect))
            line.addCurve(to: pt(94, 76, rect), control1: pt(83, 80, rect), control2: pt(89, 80, rect))
        }
        // 点线跟着水波起伏（相位错开半个波）
        for step in 0..<8 {
            let x = 11 + CGFloat(step) * 11
            let y = 89 + 3.2 * cos(2 * .pi * (x - 18) / 44)
            path.addEllipse(in: dr(x - Self.dotRadius, y - Self.dotRadius, Self.dotRadius * 2, Self.dotRadius * 2, rect))
        }
    }
}
