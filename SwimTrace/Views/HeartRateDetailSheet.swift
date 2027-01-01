import SwiftUI
import Charts

/// 心率详情大窗：平均心率大数字 + 按区间着色的柱状图 + 区间 1–5 时长列表
struct HeartRateDetailSheet: View {
    let workout: SwimWorkout

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// 入场：柱状图与区间色条从零长到目标长度
    @State private var revealed = false

    /// 心率点与时间轴同训练详情卡、分享海报共用一份取数
    private var data: HeartRateChartData {
        HeartRateChartData(workout: workout)
    }

    var body: some View {
        // 取数与分区一次算好，别在图表与标题里重复构造
        let data = self.data
        let stats = HeartRateZoneStats(samples: workout.heartRateSamples, durationSeconds: workout.durationSeconds)
        // 与训练详情卡同一口径：优先记录的均值，没有就取样本均值
        let averageHeartRate = Int(data.average.rounded())
        return ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("平均心率")
                        .font(.subheadline)
                    MetricValue(
                        value: "\(averageHeartRate)",
                        unit: "次/分",
                        font: .system(size: 34, weight: .regular),
                        unitFont: .system(size: 20, weight: .regular),
                        unitColor: Theme.metricHeartRate
                    )
                    .foregroundStyle(Theme.metricHeartRate)
                }
                Hairline()
                    .padding(.top, 18)
                chartBlock(data: data, stats: stats, averageHeartRate: averageHeartRate)
                    .padding(.top, 18)
                if let stats {
                    zoneList(stats)
                        .padding(.top, 10)
                }
                Text("区间按本次训练观测心率范围（最低至最高）的 60 / 70 / 80 / 90% 分位划分，显示每个心率区间的估计时间。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.top, 12)
            }
            .padding(.horizontal, 20)
            .padding(.top, 64)
            .padding(.bottom, 32)
        }
        .onAppear { revealed = true }
        .overlay(alignment: .top) {
            ZStack {
                Text("心率")
                    .font(.headline)
                HStack {
                    Spacer()
                    SheetGlassButton(label: "关闭") { dismiss() } content: {
                        Image(systemName: "xmark")
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 20)  // 让开 sheet 顶部的拖拽指示条
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private func chartBlock(data: HeartRateChartData, stats: HeartRateZoneStats?, averageHeartRate: Int) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("心率")
                .font(.title3.weight(.bold))
            zoneChart(data: data, stats: stats, averageHeartRate: averageHeartRate)
                .frame(height: 180)
            Text("平均 \(averageHeartRate) 次/分")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.metricHeartRate)
                .monospacedDigit()
        }
    }

    /// 每段心率一根细柱，按所属区间着色；右侧只标观测到的最低 / 最高心率
    private func zoneChart(data: HeartRateChartData, stats: HeartRateZoneStats?, averageHeartRate: Int) -> some View {
        let points = data.points
        let values = points.map { Double($0.bpm) }
        let lo = values.min() ?? 0
        let hi = values.max() ?? 0
        let span = hi - lo
        let pad = span > 0 ? max(2, span * 0.12) : 4
        let domainLow = max(0, lo - pad)
        let domainHigh = hi + pad
        let average = Double(averageHeartRate)
        // 样本心率全相同时 lo == hi，只标一个刻度免得同一标签画两遍
        let ticks = lo < hi ? [lo, hi] : [lo]

        return Chart {
            ForEach(points) { point in
                BarMark(
                    x: .value("时间", point.date),
                    yStart: .value("最低", domainLow),
                    yEnd: .value("心率", revealed ? Double(point.bpm) : domainLow)
                )
                .foregroundStyle(stats?.zone(for: point.bpm).color ?? Theme.metricHeartRate)
                .cornerRadius(1.5)
            }
            if values.count > 1 {
                RuleMark(y: .value("平均", average))
                    .foregroundStyle(Color.primary.opacity(0.28))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
            }
        }
        .chartYScale(domain: domainLow...domainHigh)
        .chartXScale(domain: data.start...data.end)
        .chartYAxis {
            AxisMarks(position: .trailing, values: ticks) { value in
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
        .animation(reduceMotion ? nil : .easeOut(duration: 0.55), value: revealed)
    }

    private func zoneList(_ stats: HeartRateZoneStats) -> some View {
        VStack(spacing: 0) {
            ForEach(HeartRateZone.allCases) { zone in
                if zone != .zone1 {
                    Hairline()
                }
                zoneRow(zone, stats: stats)
            }
        }
    }

    /// 一行：区间名 + 按最长区间归一的小色条 + 时长 + 右对齐的阈值范围
    private func zoneRow(_ zone: HeartRateZone, stats: HeartRateZoneStats) -> some View {
        let duration = stats.duration(for: zone)
        let ratio = stats.maxDuration > 0 ? duration / stats.maxDuration : 0
        return HStack(spacing: 8) {
            Text(zone.title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(zone.color)
                .frame(width: 54, alignment: .leading)
            // 有时间的画色条（短的至少留一个圆点），没有就不画
            Capsule()
                .fill(zone.color)
                .frame(width: revealed && duration > 0 ? max(6, 56 * ratio) : 0, height: 7)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.55), value: revealed)
            Text(SwimFormat.durationLong(duration))
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
            Spacer(minLength: 8)
            Text(stats.rangeText(for: zone))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .monospacedDigit()
        }
        .padding(.vertical, 12)
        .accessibilityElement(children: .combine)
    }
}
