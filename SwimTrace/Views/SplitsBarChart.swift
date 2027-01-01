import SwiftUI
import Charts

/// 分段柱状图（按所选粒度）：纵轴倒置（越快越靠上），柱子从最慢边界往上长，最快一段高亮。
/// 每段是独立的一次计时，用柱状而不是连线，免得平滑曲线在段与段之间凭空补出数据。
struct SplitsBarChart: View {
    let splits: [SwimSplit]
    /// 由调用方按展示粒度传入，不给默认值免得和新粒度脱节
    let granularity: Int
    var accent: Color = Theme.accent

    private struct Bar: Identifiable {
        var index: Int
        var seconds: Double
        var id: Int { index }
    }

    private var bars: [Bar] {
        splits.enumerated().map { Bar(index: $0.offset + 1, seconds: $0.element.normalizedSeconds(per: granularity)) }
    }

    private var fastestIndex: Int? {
        SplitGranularity.fastestIndex(splits, per: granularity)
    }

    var body: some View {
        let values = bars.map(\.seconds)
        let lo = values.min() ?? 0
        let hi = values.max() ?? 0
        let span = hi - lo
        let pad = span > 0 ? max(0.3, span * 0.15) : 1
        // 倒置 domain：[最慢边界, 最快边界] 让快的在上；柱子自最慢边界（图表底边）向上生长
        let baseline = hi + pad
        let top = max(0, lo - pad)
        let step = max(1, Int((Double(bars.count) / 4).rounded(.up)))
        let xValues = bars.count >= 2 ? Array(stride(from: 1, through: bars.count, by: step)) : []
        // 各段用时常常只差零点几秒，整秒刻度会四舍五入出重复标签
        let tenths = span < 4

        Chart {
            ForEach(bars) { bar in
                BarMark(
                    x: .value("分段", bar.index),
                    yStart: .value("底", baseline),
                    yEnd: .value("用时", bar.seconds)
                )
                .foregroundStyle(bar.index - 1 == fastestIndex ? accent : accent.opacity(0.42))
                .cornerRadius(2)
            }
        }
        .chartYScale(domain: [baseline, top])
        .chartXScale(domain: 0.4...Double(max(1, bars.count)) + 0.6)
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { value in
                AxisGridLine().foregroundStyle(Color.primary.opacity(0.06))
                AxisValueLabel {
                    if let v = value.as(Double.self) {
                        Text(Self.axisLabel(v, tenths: tenths))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                }
            }
        }
        .chartXAxis {
            AxisMarks(values: xValues) { value in
                AxisValueLabel {
                    if let i = value.as(Int.self) {
                        Text("#\(i)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    /// 常规刻度 "0:52"；跨度很小时带十分之一秒 "0:52.4"
    private static func axisLabel(_ seconds: Double, tenths: Bool) -> String {
        guard tenths else { return SwimFormat.pace(seconds) }
        let totalTenths = Int((seconds * 10).rounded())
        let minutes = totalTenths / 600
        let rest = Double(totalTenths % 600) / 10
        return String(format: "%d:%04.1f", minutes, rest)
    }

    private var accessibilityText: String {
        guard let fastestIndex else { return "每 \(granularity) 米分段柱状图" }
        let pace = splits[fastestIndex].normalizedSeconds(per: granularity)
        return "每 \(granularity) 米分段柱状图，共 \(splits.count) 段，最快第 \(fastestIndex + 1) 段 \(SwimFormat.pace(pace))"
    }
}
