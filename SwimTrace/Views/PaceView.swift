import SwiftUI
import SwiftData
import Charts

struct PaceView: View {
    enum PaceMode: String, CaseIterable, Identifiable {
        case per50 = "50 米"
        case per100 = "100 米"

        var id: String { rawValue }

        /// 拼在配速数字后的单位，如 "1:44/100米"
        var unitSuffix: String {
            switch self {
            case .per50: "/50米"
            case .per100: "/100米"
            }
        }
    }

    enum RangeOption: String, CaseIterable, Identifiable {
        case last30 = "近 30 天"
        case last90 = "近 90 天"
        case lastYear = "近一年"
        case all = "全部"

        var id: String { rawValue }

        var days: Int? {
            switch self {
            case .last30: 30
            case .last90: 90
            case .lastYear: 365
            case .all: nil
            }
        }
    }

    struct PacePoint: Identifiable {
        var id: UUID
        var date: Date
        var seconds: Double
    }

    struct WeekPoint: Identifiable {
        var start: Date
        var meters: Int

        var id: Date { start }
    }

    struct HeartRatePoint: Identifiable {
        var id: UUID
        var date: Date
        var bpm: Int
    }

    private struct CumulativePoint: Identifiable {
        var date: Date
        var meters: Int

        var id: Date { date }
    }

    private struct StrokeShare: Identifiable {
        var stroke: SwimStroke
        var meters: Int
        var count: Int

        var id: String { stroke.rawValue }
    }

    private struct WeekdayPoint: Identifiable {
        var index: Int
        var label: String
        var count: Int
        var meters: Int

        var id: Int { index }
    }

    private static let weekdayLabels = ["周一", "周二", "周三", "周四", "周五", "周六", "周日"]

    var onAddWorkout: () -> Void

    @Query(sort: \SwimWorkout.date, order: .forward) private var workouts: [SwimWorkout]
    @Query private var goalsList: [SwimGoals]

    @State private var mode: PaceMode = .per100
    @State private var range: RangeOption = .last90
    @State private var selectedDate: Date?
    @State private var heartRateRange: RangeOption = .last90
    @State private var selectedHeartRateDate: Date?
    @State private var sharePayload: SharePosterPayload?

    private var snapshots: [WorkoutSnapshot] { workouts.map(\.snapshot) }

    private var totalStats: WorkoutStats.Summary {
        WorkoutStats.totals(of: snapshots)
    }

    private var strokeShares: [StrokeShare] {
        var meters: [SwimStroke: Int] = [:]
        var counts: [SwimStroke: Int] = [:]
        for workout in workouts {
            meters[workout.stroke, default: 0] += workout.distanceMeters
            counts[workout.stroke, default: 0] += 1
        }
        return meters.keys
            .map { StrokeShare(stroke: $0, meters: meters[$0] ?? 0, count: counts[$0] ?? 0) }
            .sorted { lhs, rhs in
                lhs.meters != rhs.meters ? lhs.meters > rhs.meters : lhs.stroke.rawValue < rhs.stroke.rawValue
            }
    }

    private var pacePoints: [PacePoint] {
        let cutoff: Date? = range.days.map { Date().addingTimeInterval(-Double($0) * 86400) }
        return snapshots.compactMap { workout in
            if let cutoff, workout.date < cutoff { return nil }
            let seconds: Double?
            switch mode {
            case .per50: seconds = PaceCalculator.avgPacePer50(workout)
            case .per100: seconds = PaceCalculator.avgPacePer100(workout)
            }
            guard let seconds else { return nil }
            return PacePoint(id: workout.id, date: workout.date, seconds: seconds)
        }
        .sorted { $0.date < $1.date }
    }

    private var weekPoints: [WeekPoint] {
        let calendar = GoalCalculator.makeCalendar()
        guard let currentWeekStart = calendar.dateInterval(of: .weekOfYear, for: Date())?.start else { return [] }
        return (0..<8).reversed().map { offset in
            let start = calendar.date(byAdding: .weekOfYear, value: -offset, to: currentWeekStart) ?? currentWeekStart
            let end = calendar.date(byAdding: .weekOfYear, value: 1, to: start) ?? start
            let meters = snapshots.reduce(0) { sum, w in
                sum + (w.date >= start && w.date < end ? w.distanceMeters : 0)
            }
            return WeekPoint(start: start, meters: meters)
        }
    }

    private var hasVolume: Bool { weekPoints.contains { $0.meters > 0 } }

    var body: some View {
        NavigationStack {
            ScrollView {
                pageContent()
            }
            .background(Theme.background)
            .navigationTitle("数据")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        prepareShare()
                    } label: {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .accessibilityLabel("分享数据")
                }
            }
            .sheet(item: $sharePayload) { payload in
                SharePreviewSheet(image: payload.image, accessibilityLabel: "数据分享预览", isLongImage: true)
            }
        }
    }

    /// 整页内容：屏幕滚动区与分享长图共用；分享时趋势卡的时间范围下拉换成静态标签
    private func pageContent(forShare: Bool = false) -> some View {
        VStack(spacing: 16) {
            overviewSection
            cumulativeCard
            volumeCard
            habitCard
            paceCard(forShare: forShare)
            heartRateCard(forShare: forShare)
            strokeCard
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 24)
    }

    /// 整页长图离屏渲染，成功后弹预览
    private func prepareShare() {
        guard let image = PageShareRenderer.render(pageContent(forShare: true)) else { return }
        sharePayload = SharePosterPayload(image: image)
    }

    // MARK: - 累计概览

    private var overviewSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("累计")
                .font(.title3.weight(.bold))
                .padding(.horizontal, 4)
            StatGrid(metrics: [
                StatMetric(
                    title: "总里程",
                    value: SwimFormat.meters(totalStats.distanceMeters),
                    unit: "米",
                    color: Theme.metricDistance
                ),
                StatMetric(
                    title: "总时长",
                    value: totalStats.durationSeconds > 0 ? SwimFormat.durationLong(totalStats.durationSeconds) : "—",
                    color: Theme.metricTime
                ),
                StatMetric(title: "训练次数", value: "\(totalStats.count)", unit: "次"),
                StatMetric(
                    title: "平均配速",
                    value: totalStats.avgPacePer100.map { SwimFormat.pace($0) } ?? "—",
                    unit: totalStats.avgPacePer100 == nil ? nil : "/100米",
                    color: Theme.metricPace
                )
            ])
            if totalStats.distanceMeters > 0 {
                milestoneCard
            }
        }
    }

    /// 下一个万米里程碑的进度：从上一个整万米走到下一个
    private var milestoneCard: some View {
        let total = totalStats.distanceMeters
        let step = 10_000
        let next = (total / step + 1) * step
        let remaining = next - total
        let fraction = Double(total % step) / Double(step)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("下一里程碑 \(SwimFormat.meters(next)) 米")
                    .font(.subheadline.weight(.semibold))
                Spacer(minLength: 8)
                Text("还差 \(SwimFormat.meters(remaining)) 米")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Theme.tertiaryFill)
                    Capsule()
                        .fill(Theme.accent)
                        .frame(width: max(6, proxy.size.width * fraction))
                }
            }
            .frame(height: 5)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .cardSurface()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("下一里程碑 \(SwimFormat.meters(next)) 米，还差 \(SwimFormat.meters(remaining)) 米")
    }

    // MARK: - 配速曲线

    private func paceCard(forShare: Bool) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("平均配速")
                    .font(.title3.weight(.bold))
                Spacer()
                rangeMenu($range, isStatic: forShare)
            }
            PillSwitch(options: PaceMode.allCases, label: \.rawValue, selection: $mode)

            if pacePoints.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "chart.xyaxis.line")
                        .font(.system(size: 30))
                        .foregroundStyle(.secondary)
                    Text(workouts.isEmpty ? "暂无配速数据" : "所选时间范围内暂无训练")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    if workouts.isEmpty {
                        Button {
                            onAddWorkout()
                        } label: {
                            Text("添加训练")
                                .font(.subheadline.weight(.semibold))
                                .padding(.horizontal, 22)
                                .padding(.vertical, 12)
                                .background(Theme.accent.opacity(0.16), in: Capsule())
                                .foregroundStyle(Theme.accent)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: 200)
            } else {
                paceChart
                    .frame(height: 230)
                HStack(spacing: 6) {
                    Text("\(range.rawValue) · \(pacePoints.count) 次训练")
                    Spacer(minLength: 8)
                    if pacePoints.count > 1 {
                        HStack(spacing: 5) {
                            DashedSwatch()
                            Text("平均 \(SwimFormat.pace(averagePaceValue))")
                                .monospacedDigit()
                        }
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
        .cardStyle()
    }

    private var averagePaceValue: Double {
        let values = pacePoints.map(\.seconds)
        return values.reduce(0, +) / Double(max(1, values.count))
    }

    /// 图表按三环语义着色：配速属强度指标用锻炼绿，周里程用周环粉
    private var paceChart: some View {
        let values = pacePoints.map(\.seconds)
        let lo = values.min() ?? 0
        let hi = values.max() ?? 0
        let span = hi - lo
        let pad = span > 0 ? max(0.5, span * 0.15) : 2
        let domain: [Double] = [hi + pad, max(0, lo - pad)]
        let average = averagePaceValue

        return Chart {
            ForEach(pacePoints) { point in
                LineMark(
                    x: .value("日期", point.date),
                    y: .value("配速", point.seconds)
                )
                .interpolationMethod(.catmullRom)
                .foregroundStyle(Theme.exerciseGreen)
                .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                if pacePoints.count <= 70 {
                    PointMark(
                        x: .value("日期", point.date),
                        y: .value("配速", point.seconds)
                    )
                    .foregroundStyle(Theme.exerciseGreen)
                    .symbolSize(16)
                }
            }
            if values.count > 1 {
                // 标注放在卡底图例行（图内会被折线压住）
                RuleMark(y: .value("平均", average))
                    .foregroundStyle(Color.primary.opacity(0.28))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
            }
            if let sel = selectedDate, let nearest = nearestPoint(to: sel) {
                RuleMark(x: .value("日期", nearest.date))
                    .foregroundStyle(Color.primary.opacity(0.20))
                    .annotation(position: .top, spacing: 4) {
                        VStack(spacing: 2) {
                            Text(SwimFormat.monthDay(nearest.date))
                                .font(.caption2)
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                            Text("\(SwimFormat.pace(nearest.seconds))\(mode.unitSuffix)")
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
        .chartXSelection(value: $selectedDate)
        .sensoryFeedback(.selection, trigger: selectedPointID) { _, newValue in newValue != nil }
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { value in
                AxisGridLine().foregroundStyle(Color.primary.opacity(0.06))
                AxisValueLabel {
                    if let v = value.as(Double.self) {
                        Text(SwimFormat.pace(v))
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
                        Text(SwimFormat.shortMonthDay(date))
                            .font(.caption2)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private func nearestPoint(to date: Date) -> PacePoint? {
        pacePoints.min { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) }
    }

    /// 当前吸附到的配速点，切换时触发触感反馈
    private var selectedPointID: UUID? {
        guard let selectedDate else { return nil }
        return nearestPoint(to: selectedDate)?.id
    }

    /// 趋势卡右上角的时间范围菜单；分享长图里 Menu 画不出来，isStatic 只画同款标签
    @ViewBuilder
    private func rangeMenu(_ selection: Binding<RangeOption>, isStatic: Bool = false) -> some View {
        if isStatic {
            rangeLabel(selection.wrappedValue)
                .accessibilityHidden(true)
        } else {
            Menu {
                Picker("时间范围", selection: selection) {
                    ForEach(RangeOption.allCases) { option in
                        Text(option.rawValue).tag(option)
                    }
                }
            } label: {
                rangeLabel(selection.wrappedValue)
            }
        }
    }

    private func rangeLabel(_ option: RangeOption) -> some View {
        HStack(spacing: 4) {
            Text(option.rawValue)
                .font(.footnote.weight(.semibold))
            Image(systemName: "chevron.up.chevron.down")
                .font(.caption2)
        }
        .foregroundStyle(Theme.accent)
        .padding(.vertical, 10)
        .padding(.leading, 12)
        .contentShape(Rectangle())
    }

    // MARK: - 心率趋势

    private var heartRatePoints: [HeartRatePoint] {
        let cutoff: Date? = heartRateRange.days.map { Date().addingTimeInterval(-Double($0) * 86400) }
        return workouts.compactMap { workout in
            guard let bpm = workout.averageHeartRate else { return nil }
            if let cutoff, workout.date < cutoff { return nil }
            return HeartRatePoint(id: workout.id, date: workout.date, bpm: bpm)
        }
        .sorted { $0.date < $1.date }
    }

    private var hasAnyHeartRate: Bool {
        workouts.contains { $0.averageHeartRate != nil }
    }

    private var heartRateEmptyText: String {
        if workouts.isEmpty { return "暂无心率数据" }
        return hasAnyHeartRate ? "所选时间范围内暂无训练" : "训练未记录心率"
    }

    private func heartRateCard(forShare: Bool) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("平均心率")
                    .font(.title3.weight(.bold))
                Spacer()
                rangeMenu($heartRateRange, isStatic: forShare)
            }
            if heartRatePoints.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "heart")
                        .font(.system(size: 30))
                        .foregroundStyle(.secondary)
                    Text(heartRateEmptyText)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    if !workouts.isEmpty && !hasAnyHeartRate {
                        Text("编辑训练或在添加时填写平均心率")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: 160)
            } else {
                heartRateChart
                    .frame(height: 200)
                HStack(spacing: 6) {
                    Text("\(heartRateRange.rawValue) · \(heartRatePoints.count) 次训练")
                    Spacer(minLength: 8)
                    if heartRatePoints.count > 1 {
                        HStack(spacing: 5) {
                            DashedSwatch()
                            Text("平均 \(Int(averageHeartRateValue.rounded())) 次/分")
                                .monospacedDigit()
                        }
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
        .cardStyle()
    }

    private var averageHeartRateValue: Double {
        let values = heartRatePoints.map { Double($0.bpm) }
        return values.reduce(0, +) / Double(max(1, values.count))
    }

    /// 心率沿用健身 App 的心形红
    private var heartRateChart: some View {
        let values = heartRatePoints.map { Double($0.bpm) }
        let lo = values.min() ?? 0
        let hi = values.max() ?? 0
        let span = hi - lo
        let pad = span > 0 ? max(2, span * 0.15) : 5
        let domain: [Double] = [max(0, lo - pad), hi + pad]
        let average = averageHeartRateValue

        return Chart {
            ForEach(heartRatePoints) { point in
                LineMark(
                    x: .value("日期", point.date),
                    y: .value("心率", Double(point.bpm))
                )
                .interpolationMethod(.catmullRom)
                .foregroundStyle(Theme.movePink)
                .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                if heartRatePoints.count <= 70 {
                    PointMark(
                        x: .value("日期", point.date),
                        y: .value("心率", Double(point.bpm))
                    )
                    .foregroundStyle(Theme.movePink)
                    .symbolSize(16)
                }
            }
            if values.count > 1 {
                // 标注放在卡底图例行（图内会被折线压住）
                RuleMark(y: .value("平均", average))
                    .foregroundStyle(Color.primary.opacity(0.28))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
            }
            if let sel = selectedHeartRateDate, let nearest = nearestHeartRatePoint(to: sel) {
                RuleMark(x: .value("日期", nearest.date))
                    .foregroundStyle(Color.primary.opacity(0.20))
                    .annotation(position: .top, spacing: 4) {
                        VStack(spacing: 2) {
                            Text(SwimFormat.monthDay(nearest.date))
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
        .chartXSelection(value: $selectedHeartRateDate)
        .sensoryFeedback(.selection, trigger: selectedHeartRatePointID) { _, newValue in newValue != nil }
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
                        Text(SwimFormat.shortMonthDay(date))
                            .font(.caption2)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private func nearestHeartRatePoint(to date: Date) -> HeartRatePoint? {
        heartRatePoints.min { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) }
    }

    private var selectedHeartRatePointID: UUID? {
        guard let selectedHeartRateDate else { return nil }
        return nearestHeartRatePoint(to: selectedHeartRateDate)?.id
    }

    // MARK: - 每周里程

    private var volumeCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("每周里程")
                .font(.title3.weight(.bold))
            if hasVolume {
                Chart(weekPoints) { point in
                    BarMark(
                        x: .value("周", point.start),
                        y: .value("米", point.meters)
                    )
                    .foregroundStyle(Theme.weekColor.gradient)
                    .cornerRadius(4)
                }
                .frame(height: 170)
                .chartYAxis {
                    AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { value in
                        AxisGridLine().foregroundStyle(Color.primary.opacity(0.06))
                        AxisValueLabel {
                            if let v = value.as(Int.self) {
                                Text(SwimFormat.meters(v))
                                    .font(.caption2)
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                .chartXAxis {
                    AxisMarks(values: .stride(by: .weekOfYear, count: 2)) { value in
                        AxisValueLabel {
                            if let date = value.as(Date.self) {
                                Text(SwimFormat.shortMonthDay(date))
                                    .font(.caption2)
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "chart.bar.fill")
                        .font(.system(size: 30))
                        .foregroundStyle(.secondary)
                    Text("最近 8 周暂无训练")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 140)
            }
        }
        .cardStyle()
    }

    // MARK: - 训练习惯

    private var weekdayPoints: [WeekdayPoint] {
        let totals = WorkoutStats.weekdayTotals(of: snapshots)
        return totals.enumerated().map { index, total in
            WeekdayPoint(index: index, label: Self.weekdayLabels[index], count: total.count, meters: total.distanceMeters)
        }
    }

    /// "最常在周六 · 8 次"；没有任何训练返回 nil
    private var weekdayInsight: String? {
        guard let top = weekdayPoints.max(by: { $0.count < $1.count }), top.count > 0 else { return nil }
        return "最常在\(top.label) · \(top.count) 次"
    }

    private var habitCard: some View {
        let points = weekdayPoints
        let maxCount = points.map(\.count).max() ?? 0
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("训练习惯")
                    .font(.title3.weight(.bold))
                Spacer()
                if let insight = weekdayInsight {
                    Text(insight)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }
            if maxCount == 0 {
                VStack(spacing: 10) {
                    Image(systemName: "calendar")
                        .font(.system(size: 30))
                        .foregroundStyle(.secondary)
                    Text("暂无训练数据")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 120)
            } else {
                Chart(points) { point in
                    BarMark(
                        x: .value("星期", point.label),
                        y: .value("次数", point.count)
                    )
                    .foregroundStyle(point.count == maxCount ? Theme.metricPool : Theme.metricPool.opacity(0.4))
                    .cornerRadius(4)
                }
                .chartXScale(domain: Self.weekdayLabels)
                .frame(height: 150)
                .chartYAxis {
                    AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { value in
                        AxisGridLine().foregroundStyle(Color.primary.opacity(0.06))
                        AxisValueLabel {
                            if let v = value.as(Int.self) {
                                Text("\(v)")
                                    .font(.caption2)
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                .chartXAxis {
                    AxisMarks(values: Self.weekdayLabels) { value in
                        AxisValueLabel {
                            if let label = value.as(String.self) {
                                Text(label)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(habitAccessibilityText)
            }
        }
        .cardStyle()
    }

    private var habitAccessibilityText: String {
        let parts = weekdayPoints.filter { $0.count > 0 }.map { "\($0.label) \($0.count) 次" }
        return parts.isEmpty ? "训练习惯，暂无数据" : "训练习惯，" + parts.joined(separator: "，")
    }

    // MARK: - 今年累计

    private var yearGoalMeters: Int { goalsList.first?.yearlyMeters ?? 0 }

    private var yearSnapshots: [WorkoutSnapshot] {
        let calendar = GoalCalculator.makeCalendar()
        let year = calendar.component(.year, from: Date())
        return snapshots.filter { calendar.component(.year, from: $0.date) == year }
    }

    /// 今年累计里程阶梯点（同一天合并，起点锚在元旦）
    private var yearCumulativePoints: [CumulativePoint] {
        let calendar = GoalCalculator.makeCalendar()
        let year = calendar.component(.year, from: Date())
        guard let yearStart = calendar.date(from: DateComponents(year: year, month: 1, day: 1)) else { return [] }
        let thisYear = yearSnapshots.sorted { $0.date < $1.date }
        guard !thisYear.isEmpty else { return [] }

        var points: [CumulativePoint] = []
        var running = 0
        for workout in thisYear {
            running += workout.distanceMeters
            let day = calendar.startOfDay(for: workout.date)
            if let last = points.last, calendar.isDate(last.date, inSameDayAs: day) {
                points[points.count - 1] = CumulativePoint(date: day, meters: running)
            } else {
                points.append(CumulativePoint(date: day, meters: running))
            }
        }
        if let first = points.first, first.date > yearStart {
            points.insert(CumulativePoint(date: yearStart, meters: 0), at: 0)
        }
        return points
    }

    private var cumulativeCard: some View {
        let points = yearCumulativePoints
        let total = points.last?.meters ?? 0
        let goal = yearGoalMeters
        let top = Int(Double(max(total, goal)) * 1.12)

        return VStack(alignment: .leading, spacing: 12) {
            Text("今年累计")
                .font(.title3.weight(.bold))
            if points.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "chart.line.uptrend.xyaxis")
                        .font(.system(size: 30))
                        .foregroundStyle(.secondary)
                    Text("今年暂无训练")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 140)
            } else {
                Chart {
                    ForEach(points) { point in
                        AreaMark(
                            x: .value("日期", point.date),
                            y: .value("米", Double(point.meters))
                        )
                        .interpolationMethod(.stepEnd)
                        .foregroundStyle(
                            LinearGradient(
                                colors: [Theme.yearColor.opacity(0.28), Theme.yearColor.opacity(0.02)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        LineMark(
                            x: .value("日期", point.date),
                            y: .value("米", Double(point.meters))
                        )
                        .interpolationMethod(.stepEnd)
                        .foregroundStyle(Theme.yearColor)
                        .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                    }
                    if goal > 0 {
                        RuleMark(y: .value("年度目标", Double(goal)))
                            .foregroundStyle(Color.primary.opacity(0.35))
                            .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [6, 4]))
                            .annotation(position: .top, alignment: .trailing, spacing: 4) {
                                Text("目标 \(SwimFormat.meters(goal)) 米")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                    }
                }
                .chartYScale(domain: 0...Double(top))
                .frame(height: 180)
                .chartYAxis {
                    AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { value in
                        AxisGridLine().foregroundStyle(Color.primary.opacity(0.06))
                        AxisValueLabel {
                            if let v = value.as(Double.self) {
                                Text(SwimFormat.meters(Int(v)))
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
                                Text(SwimFormat.shortMonthDay(date))
                                    .font(.caption2)
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                Text("今年 · \(yearSnapshots.count) 次训练 · \(SwimFormat.meters(total)) 米")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .cardStyle()
    }

    // MARK: - 泳姿分布

    private var strokeCard: some View {
        let shares = strokeShares
        let total = shares.reduce(0) { $0 + $1.meters }
        return VStack(alignment: .leading, spacing: 12) {
            Text("泳姿分布")
                .font(.title3.weight(.bold))
            if shares.isEmpty {
                Text("暂无训练数据")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 60)
            } else {
                HStack(alignment: .center, spacing: 16) {
                    strokeDonut(shares: shares, total: total)
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(shares) { share in
                            strokeLegendRow(share, total: total)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    /// 构成占比用环形图：总里程放环心，各泳姿在图例里给出次数、米数与百分比
    private func strokeDonut(shares: [StrokeShare], total: Int) -> some View {
        Chart(shares) { share in
            SectorMark(
                angle: .value("里程", share.meters),
                innerRadius: .ratio(0.64),
                angularInset: shares.count > 1 ? 1.5 : 0
            )
            .cornerRadius(shares.count > 1 ? 3 : 0)
            .foregroundStyle(Theme.strokeColor(share.stroke))
        }
        .frame(width: 132, height: 132)
        .overlay {
            VStack(spacing: 0) {
                Text("总里程")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Text(SwimFormat.meters(total))
                    .font(.metric(19))
                Text("米")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityHidden(true)
    }

    private func strokeLegendRow(_ share: StrokeShare, total: Int) -> some View {
        let color = Theme.strokeColor(share.stroke)
        let percent = Int((Double(share.meters) / Double(max(1, total)) * 100).rounded())
        return HStack(alignment: .top, spacing: 7) {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)
                .padding(.top, 5)
            VStack(alignment: .leading, spacing: 1) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(share.stroke.displayName)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Text("\(percent)%")
                        .font(.subheadline.weight(.semibold))
                        .monospacedDigit()
                }
                Text("\(share.count) 次 · \(SwimFormat.meters(share.meters)) 米")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(share.stroke.displayName)，\(share.count) 次，\(SwimFormat.meters(share.meters)) 米，占 \(percent)%")
    }
}

/// 图例用的短虚线，线型和图里的平均虚线一致
private struct DashedSwatch: View {
    var body: some View {
        Path { path in
            path.move(to: CGPoint(x: 0, y: 0.5))
            path.addLine(to: CGPoint(x: 14, y: 0.5))
        }
        .stroke(Color.secondary, style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
        .frame(width: 14, height: 1)
    }
}
