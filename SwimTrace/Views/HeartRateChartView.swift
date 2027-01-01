import SwiftUI
import Charts

/// 训练心率折线图：心形红折线、均值虚线、峰值点上的数字标注；详情卡传入 selectedDate 启用点选竖线与读数气泡
struct HeartRateChartView: View {
    let data: HeartRateChartData
    /// 点选时刻；分享海报静态渲染传 nil
    var selectedDate: Binding<Date?>? = nil

    var body: some View {
        if let selectedDate {
            chart
                .chartXSelection(value: selectedDate)
        } else {
            chart
        }
    }

    private var chart: some View {
        let points = data.points
        let values = points.map { Double($0.bpm) }
        let lo = values.min() ?? 0
        let hi = values.max() ?? 0
        let span = hi - lo
        let pad = span > 0 ? max(2, span * 0.15) : 5
        // 顶部多留些空给峰值点上的数字标注
        let domain: [Double] = [max(0, lo - pad), hi + pad * 1.5]

        return Chart {
            ForEach(points) { point in
                LineMark(
                    x: .value("时间", point.date),
                    y: .value("心率", Double(point.bpm))
                )
                .interpolationMethod(.catmullRom)
                .foregroundStyle(Theme.metricHeartRate)
                .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                if points.count <= 70 {
                    PointMark(
                        x: .value("时间", point.date),
                        y: .value("心率", Double(point.bpm))
                    )
                    .foregroundStyle(Theme.metricHeartRate)
                    .symbolSize(16)
                }
            }
            if let peak = data.peak {
                PointMark(
                    x: .value("时间", peak.date),
                    y: .value("心率", Double(peak.bpm))
                )
                .foregroundStyle(Theme.metricHeartRate)
                .symbolSize(40)
                // 峰值在首末样本时标注会越出绘图区被裁，让它自动收进图内
                .annotation(position: .top, spacing: 1, overflowResolution: .init(x: .fit(to: .chart), y: .fit(to: .chart))) {
                    Text("\(peak.bpm)")
                        .font(.caption2.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(Theme.metricHeartRate)
                }
            }
            if values.count > 1 {
                RuleMark(y: .value("平均", data.average))
                    .foregroundStyle(Color.primary.opacity(0.28))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
            }
            if let selected = selectedDate?.wrappedValue, let nearest = data.nearestPoint(to: selected) {
                RuleMark(x: .value("时间", nearest.date))
                    .foregroundStyle(Color.primary.opacity(0.20))
                    .annotation(position: .top, spacing: 4) {
                        VStack(spacing: 2) {
                            Text(SwimFormat.timeOfDay(nearest.date))
                                .font(.caption2)
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                            Text("\(nearest.bpm) 次/分")
                                .font(.caption.weight(.bold))
                                .monospacedDigit()
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(
                            Theme.tertiaryCard,
                            in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                        )
                    }
            }
        }
        .chartYScale(domain: domain)
        .chartXScale(domain: data.start...data.end)
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { value in
                AxisGridLine().foregroundStyle(Color.primary.opacity(0.06))
                AxisValueLabel {
                    if let v = value.as(Double.self) {
                        Text("\(Int(v))")
                            .font(.caption2)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .chartXAxis {
            AxisMarks(preset: .aligned, values: .automatic(desiredCount: 4)) { value in
                AxisValueLabel {
                    if let date = value.as(Date.self) {
                        Text(SwimFormat.timeOfDay(date))
                            .font(.caption2)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
}
