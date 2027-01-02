import SwiftUI

/// 手绘线条徽标：用 Shape 描出，跟随 foregroundStyle 吃金属渐变 / 未解锁灰
struct BadgeMarkView: View {
    let mark: BadgeMark
    /// 徽章边长：线条按它等比缩放
    let size: CGFloat

    var body: some View {
        switch mark {
        case .oneStrokeStar:
            OneStrokeStarShape()
                .frame(width: size, height: size)
        }
    }
}

/// 一笔画五芒星：隔点连线首尾闭合，角用二次曲线抹圆，再描成等宽圆头线
struct OneStrokeStarShape: Shape {
    func path(in rect: CGRect) -> Path {
        let side = min(rect.width, rect.height)
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = side * 0.26
        // 五角星顶点自正上方起顺时针；按 0→2→4→1→3 跳点连线才是五芒星
        let vertices = (0..<5).map { i -> CGPoint in
            let angle = Double(-90 + (i * 2 % 5) * 72) * .pi / 180
            return CGPoint(x: center.x + radius * CGFloat(cos(angle)), y: center.y + radius * CGFloat(sin(angle)))
        }
        let cut = side * 0.075
        var line = Path()
        for i in 0..<5 {
            let vertex = vertices[i]
            let enter = vertex.toward(vertices[(i + 4) % 5], distance: cut)
            let exit = vertex.toward(vertices[(i + 1) % 5], distance: cut)
            if i == 0 { line.move(to: enter) } else { line.addLine(to: enter) }
            line.addQuadCurve(to: exit, control: vertex)
        }
        line.closeSubpath()
        return line.strokedPath(StrokeStyle(lineWidth: side * 0.046, lineCap: .round, lineJoin: .round))
    }
}

private extension CGPoint {
    /// 朝 other 方向走 distance 的点
    func toward(_ other: CGPoint, distance: CGFloat) -> CGPoint {
        let dx = other.x - x
        let dy = other.y - y
        let length = hypot(dx, dy)
        return CGPoint(x: x + dx / length * distance, y: y + dy / length * distance)
    }
}
