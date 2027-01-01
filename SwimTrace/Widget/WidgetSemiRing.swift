import SwiftUI

/// 小组件半环的公用几何：上半圆（trim 0.5 → 1）与三段弧的 trim 区间
enum WidgetSemiRing {
    /// 三段弧的 trim 区间：段间留视觉缝 gap，lineWidth 为描边宽，midDiameter 为描边中线直径
    static func segments(midDiameter: CGFloat, lineWidth: CGFloat, gap: CGFloat) -> [ClosedRange<CGFloat>] {
        let gapFraction = Double((gap + lineWidth) / (.pi * midDiameter))
        let segment = max(0, (0.5 - 2 * gapFraction) / 3)
        return (0..<3).map { i in
            let from = 0.5 + Double(i) * (segment + gapFraction)
            return CGFloat(from)...CGFloat(from + segment)
        }
    }
}

/// 上半圆环：底轨 + 进度弧；width 是环的外径
struct WidgetSemiRingProgress: View {
    var fraction: Double
    var color: Color
    var width: CGFloat
    var lineWidth: CGFloat

    var body: some View {
        let clamped = min(max(fraction, 0), 1)
        ZStack {
            Circle()
                .trim(from: 0.5, to: 1)
                .stroke(color.opacity(0.18), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
            if clamped > 0 {
                Circle()
                    .trim(from: 0.5, to: 0.5 + 0.5 * clamped)
                    .stroke(
                        AngularGradient(colors: [color.opacity(0.72), color], center: .center),
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                    )
                    .shadow(color: clamped >= 1 ? color.opacity(0.55) : .clear, radius: 5)
            }
        }
        .padding(lineWidth / 2)
        .frame(width: width, height: width)
        // 只露出上半圆所在的高度；不裁剪，满环的光晕不会被切掉
        .frame(height: width / 2, alignment: .top)
    }
}

/// 没有快照时的兜底：提示打开 App 同步
struct WidgetEmptyStateContent: View {
    let title: String

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "figure.pool.swim")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(Theme.accent)
            Text(title)
                .font(.system(size: 13, weight: .semibold))
            Text("打开泳迹同步数据")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
