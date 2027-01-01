import SwiftUI
import Charts

/// 心率详情大窗：平均心率大数字 + 按区间着色的柱状图 + 区间 1–5 时长列表 + 体能训练后心率回落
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
        let postWorkout = PostWorkoutHeartRate(workout: workout)
        // 与训练详情卡同一口径：优先记录的均值，没有就取样本均值
        let averageHeartRate = Int(data.average.rounded())
        return ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("平均心率")
                        .font(.body)
                    MetricValue(
                        value: "\(averageHeartRate)",
                        unit: "次/分",
                        font: .system(size: 36, weight: .regular),
                        unitFont: .system(size: 22, weight: .regular),
                        unitColor: Theme.metricHeartRate
                    )
                    .foregroundStyle(Theme.metricHeartRate)
                }
                Hairline()
                    .padding(.top, 18)
                heartRateBlock(data: data, stats: stats, averageHeartRate: averageHeartRate)
                    .padding(.top, 14)
                if let stats {
                    zoneList(stats)
                        .padding(.top, 10)
                }
                Text("区间按本次训练观测心率范围（最低至最高）的 60 / 70 / 80 / 90% 分位划分，显示每个心率区间的估计时间。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.top, 8)
                if let postWorkout {
                    postWorkoutBlock(postWorkout)
                        .padding(.top, 22)
                }
            }
            .padding(.horizontal, 16)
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

    private func heartRateBlock(data: HeartRateChartData, stats: HeartRateZoneStats?, averageHeartRate: Int) -> some View {
        // X 轴只标起点、1/3、2/3 三处时刻，与健身 App 的心率图一致
        let span = data.end.timeIntervalSince(data.start)
        let ticks = [data.start, data.start + span / 3, data.start + span * 2 / 3].map {
            HeartRateBarChart.Tick(value: $0, label: SwimFormat.timeOfDay($0))
        }
        return VStack(alignment: .leading, spacing: 6) {
            Text("心率")
                .font(.headline.weight(.bold))
            HeartRateBarChart(
                bars: data.points.map { .init(id: $0.id, date: $0.date, bpm: $0.bpm) },
                xDomain: data.start...data.end,
                ticks: ticks,
                revealed: revealed,
                barWidth: HeartRateBarChart.denseBarWidth(count: data.points.count),
                color: { stats?.zone(for: $0).color ?? Theme.metricHeartRate }
            )
            Text("平均 \(averageHeartRate) 次/分")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.metricHeartRate)
                .monospacedDigit()
        }
    }

    /// 体能训练后心率：训练结束起 3 分钟的回落柱图 + 结束 / 1 分钟 / 2 分钟三档读数
    private func postWorkoutBlock(_ post: PostWorkoutHeartRate) -> some View {
        let ticks = PostWorkoutHeartRate.readingOffsets.map { offset -> HeartRateBarChart.Tick in
            let date = post.start.addingTimeInterval(offset)
            return HeartRateBarChart.Tick(
                value: date,
                label: offset == 0 ? SwimFormat.timeOfDay(date) : "\(Int(offset / 60)) 分钟"
            )
        }
        return VStack(alignment: .leading, spacing: 6) {
            Text("体能训练后心率")
                .font(.headline.weight(.bold))
            HeartRateBarChart(
                bars: post.points.map { .init(id: $0.id, date: $0.date, bpm: $0.bpm) },
                xDomain: post.start...post.end,
                ticks: ticks,
                revealed: revealed,
                barWidth: HeartRateBarChart.denseBarWidth(count: post.points.count),
                color: { _ in Theme.metricHeartRate }
            )
            readingsRow(post)
        }
    }

    /// 三档读数各自左对齐，正好落在 X 轴同名刻度的竖线下方
    private func readingsRow(_ post: PostWorkoutHeartRate) -> some View {
        HStack(spacing: 0) {
            ForEach(PostWorkoutHeartRate.readingOffsets, id: \.self) { offset in
                Text(post.recovery(at: offset).map { "\($0) 次/分" } ?? "—")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.metricHeartRate)
                    .monospacedDigit()
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func zoneList(_ stats: HeartRateZoneStats) -> some View {
        VStack(spacing: 0) {
            ForEach(HeartRateZone.allCases) { zone in
                Hairline()
                zoneRow(zone, stats: stats)
            }
            Hairline()
        }
    }

    /// 一行：区间名 + 按最长区间归一的小色条 + 时长 + 右对齐的阈值范围
    private func zoneRow(_ zone: HeartRateZone, stats: HeartRateZoneStats) -> some View {
        let duration = stats.duration(for: zone)
        let ratio = stats.maxDuration > 0 ? duration / stats.maxDuration : 0
        return HStack(spacing: 8) {
            Text(zone.title)
                .font(.headline.weight(.semibold))
                .foregroundStyle(zone.color)
                .frame(width: 54, alignment: .leading)
            // 有时间的画色条（短的至少留一个圆点），没有就不画
            Capsule()
                .fill(zone.color)
                .frame(width: revealed && duration > 0 ? max(10, 90 * ratio) : 0, height: 8)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.55), value: revealed)
            Text(SwimFormat.durationLong(duration))
                .font(.title3.weight(.semibold))
                .monospacedDigit()
            Spacer(minLength: 8)
            Text(stats.rangeText(for: zone))
                .font(.callout)
                .foregroundStyle(.secondary)
                .monospacedDigit()
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
    }
}

/// 极细圆角柱从基线起画的心率柱图：右缘上下只标观测最高 / 最低值，X 轴只标给定刻度并画细竖线
private struct HeartRateBarChart: View {
    struct Bar: Identifiable {
        let id: Int
        let date: Date
        let bpm: Int
    }

    /// 刻度：横轴位置 + 标签
    struct Tick: Identifiable {
        let value: Date
        let label: String
        var id: Date { value }
    }

    let bars: [Bar]
    let xDomain: ClosedRange<Date>
    let ticks: [Tick]
    let revealed: Bool
    let barWidth: MarkDimension
    /// 柱色，入参为心率
    let color: (Int) -> Color

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// 细柱宽：按点数在 2.5pt 内收窄，免得心率点密时相邻柱挤成一片
    static func denseBarWidth(count: Int) -> MarkDimension {
        .fixed(min(2.5, 0.6 * 360 / CGFloat(max(1, count))))
    }

    private let line = Color.white.opacity(0.16)

    var body: some View {
        let values = bars.map(\.bpm)
        let lo = values.min() ?? 0
        let hi = values.max() ?? 0
        // 极值贴到图顶 / 图底才与右缘的两个标值对齐；全相同时上下各撑 1，免得 Y 轴塌成一条线
        let domainLow = lo < hi ? Double(lo) : Double(lo) - 1
        let domainHigh = lo < hi ? Double(hi) : Double(hi) + 1
        return VStack(alignment: .trailing, spacing: 4) {
            Text("\(hi)")
                .font(.subheadline)
                .monospacedDigit()
                .foregroundStyle(.secondary)
            Chart {
                ForEach(bars) { bar in
                    BarMark(
                        x: .value("时间", bar.date),
                        yStart: .value("基线", domainLow),
                        yEnd: .value("心率", revealed ? Double(bar.bpm) : domainLow),
                        width: barWidth
                    )
                    .foregroundStyle(color(bar.bpm))
                    .cornerRadius(1.5)
                }
                // 坐标网只有基线与刻度竖线，没有横向网格
                RuleMark(y: .value("基线", domainLow))
                    .foregroundStyle(line)
                    .lineStyle(StrokeStyle(lineWidth: 0.8))
                ForEach(ticks) { tick in
                    RuleMark(x: .value("刻度", tick.value))
                        .foregroundStyle(line)
                        .lineStyle(StrokeStyle(lineWidth: 0.8))
                }
            }
            .chartYScale(domain: domainLow...domainHigh)
            .chartXScale(domain: xDomain)
            .chartYAxis(.hidden)
            .chartXAxis {
                AxisMarks(values: ticks.map(\.value)) { value in
                    AxisValueLabel(anchor: .topLeading) {
                        if let date = value.as(Date.self), let tick = ticks.first(where: { $0.value == date }) {
                            Text(tick.label)
                                .font(.footnote)
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                                // AxisValueLabel 自带约 5pt 内边距，抵掉才像参考图那样贴着刻度线
                                .offset(x: -5)
                        }
                    }
                }
            }
            .frame(height: 80)
            .overlay(alignment: .bottomTrailing) {
                if lo < hi {
                    Text("\(lo)")
                        .font(.footnote)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.55), value: revealed)
        }
    }
}
