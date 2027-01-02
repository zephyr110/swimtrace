import SwiftUI

/// 小组件圆弧的角度语言：今日总结的三段弧与目标卡的开口环共用
enum WidgetArcGeometry {
    /// 三段弧的中心方向（自 12 点顺时针，度）：上、右、左
    static let triCenters: [Double] = [0, 90, 270]
    /// 亮弧与弧尾暗轨的跨度（度）
    static let triBrightSpan: Double = 64
    static let triTailSpan: Double = 12
    /// 开口进度环：自左下 240° 顺时针扫 240°，底部留口放文字
    static let openStart: Double = 240
    static let openSweep: Double = 240

    /// 第 i 段亮弧的起点（自 12 点顺时针，度）
    static func triBrightStart(_ index: Int) -> Double {
        triCenters[index] - triBrightSpan / 2
    }

    /// 第 i 段尾轨的起点：紧接亮弧的顺时针端
    static func triTailStart(_ index: Int) -> Double {
        triCenters[index] + triBrightSpan / 2
    }
}

/// 三段粗弧环（上 / 右 / 左，底部留空）：圆头亮弧，顺时针端接一小截暗轨
struct WidgetTriArcRing: View {
    /// 上、右、左三段的颜色
    let colors: [Color]
    var width: CGFloat
    var lineWidth: CGFloat
    /// 无数据时整圈压暗
    var dimmed: Bool = false

    var body: some View {
        ZStack {
            ForEach(Array(colors.enumerated()), id: \.offset) { index, color in
                arc(
                    color.opacity(dimmed ? 0.1 : 0.18),
                    start: WidgetArcGeometry.triTailStart(index),
                    span: WidgetArcGeometry.triTailSpan
                )
                arc(
                    dimmed ? color.opacity(0.2) : color,
                    start: WidgetArcGeometry.triBrightStart(index),
                    span: WidgetArcGeometry.triBrightSpan
                )
            }
        }
        .padding(lineWidth / 2)
        .frame(width: width, height: width)
    }

    private func arc(_ color: Color, start: Double, span: Double) -> some View {
        // trim 0 在 3 点钟（自 12 点顺时针 90° 处），转一下让 start 落到起点
        Circle()
            .trim(from: 0, to: CGFloat(span / 360))
            .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
            .rotationEffect(.degrees(start - 90))
    }
}

/// 开口进度环（底部留口）：底轨 + 渐变进度弧，满环带光晕
struct WidgetOpenArcRing: View {
    var fraction: Double
    var color: Color
    /// 外径
    var width: CGFloat
    var lineWidth: CGFloat

    var body: some View {
        let clamped = min(max(fraction, 0), 1)
        let sweep = WidgetArcGeometry.openSweep
        let rotation = WidgetArcGeometry.openStart - 90
        ZStack {
            Circle()
                .trim(from: 0, to: CGFloat(sweep / 360))
                .stroke(color.opacity(0.18), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(rotation))
            if clamped > 0 {
                Circle()
                    .trim(from: 0, to: CGFloat(sweep / 360 * clamped))
                    .stroke(
                        AngularGradient(
                            colors: [color.opacity(0.72), color],
                            center: .center,
                            startAngle: .degrees(0),
                            endAngle: .degrees(sweep)
                        ),
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                    )
                    .rotationEffect(.degrees(rotation))
                    .shadow(color: clamped >= 1 ? color.opacity(0.55) : .clear, radius: 5)
            }
        }
        .padding(lineWidth / 2)
        .frame(width: width, height: width)
    }
}
