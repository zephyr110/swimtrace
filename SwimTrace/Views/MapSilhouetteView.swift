import SwiftUI

/// 地图剪影徽标（海峡 / 横渡五大洋）：陆地剪影 + 横渡线 + 两端圆点；填色走前景样式（金属渐变 / 未解锁的平涂灰）
struct MapSilhouetteView: View {
    let silhouetteID: String
    /// 徽章边长：剪影方框按它等比缩放
    let size: CGFloat

    var body: some View {
        if let silhouette = MapSilhouettes.silhouette(for: silhouetteID) {
            // 盾形下半部收窄，方框略小于边宽并上移，四角不压到盾边
            let side = size * 0.54
            ZStack {
                ForEach(silhouette.land.indices, id: \.self) { index in
                    NormalizedShape(points: silhouette.land[index])
                        .fill()
                }
                NormalizedShape(points: silhouette.route, closed: false)
                    .stroke(.foreground, style: StrokeStyle(lineWidth: size * 0.028, lineCap: .round, lineJoin: .round))
                if let start = silhouette.route.first, let end = silhouette.route.last {
                    endpointDot(at: start, side: side)
                    endpointDot(at: end, side: side)
                }
            }
            .frame(width: side, height: side)
            .offset(y: -size * 0.035)
        }
    }

    private func endpointDot(at point: CGPoint, side: CGFloat) -> some View {
        Circle()
            .fill()
            .frame(width: size * 0.05, height: size * 0.05)
            .offset(x: (point.x - 0.5) * side, y: (point.y - 0.5) * side)
    }
}

/// 0...1 归一化坐标的多边形（或折线），按画框等比映射
private struct NormalizedShape: Shape {
    let points: [CGPoint]
    var closed = true

    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard let first = points.first else { return path }
        path.move(to: CGPoint(x: rect.minX + first.x * rect.width, y: rect.minY + first.y * rect.height))
        for point in points.dropFirst() {
            path.addLine(to: CGPoint(x: rect.minX + point.x * rect.width, y: rect.minY + point.y * rect.height))
        }
        if closed {
            path.closeSubpath()
        }
        return path
    }
}
