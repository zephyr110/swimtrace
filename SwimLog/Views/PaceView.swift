import SwiftUI
import SwiftData
import Charts

struct PaceView: View {
    enum PaceMode: String, CaseIterable, Identifiable {
        case per50 = "50 米"
        case per100 = "100 米"

        var id: String { rawValue }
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

    @Query(sort: \SwimWorkout.date, order: .forward) private var workouts: [SwimWorkout]

    @State private var mode: PaceMode = .per100
    @State private var range: RangeOption = .last90
    @State private var selectedDate: Date?

    private var snapshots: [WorkoutSnapshot] { workouts.map(\.snapshot) }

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
                VStack(spacing: 16) {
                    paceCard
                    volumeCard
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .background(Theme.background)
            .navigationTitle("数据")
        }
    }

    // MARK: - 配速曲线

    private var paceCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("平均配速")
                    .font(.system(size: 20, weight: .bold))
                Spacer()
                Menu {
                    Picker("时间范围", selection: $range) {
                        ForEach(RangeOption.allCases) { option in
                            Text(option.rawValue).tag(option)
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(range.rawValue)
                            .font(.footnote.weight(.semibold))
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.caption2)
                    }
                    .foregroundStyle(Theme.accent)
                }
            }
            Picker("配速口径", selection: $mode) {
                ForEach(PaceMode.allCases) { m in
                    Text(m.rawValue).tag(m)
                }
            }
            .pickerStyle(.segmented)

            if pacePoints.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "chart.xyaxis.line")
                        .font(.system(size: 30))
                        .foregroundStyle(.secondary)
                    Text("暂无配速数据")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 200)
            } else {
                paceChart
                    .frame(height: 230)
                Text("共 \(pacePoints.count) 次训练 · 越快越靠上")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .cardStyle()
    }

    private var paceChart: some View {
        let values = pacePoints.map(\.seconds)
        let lo = values.min() ?? 0
        let hi = values.max() ?? 0
        let span = hi - lo
        let pad = span > 0 ? max(0.5, span * 0.15) : 2
        let domain: [Double] = [hi + pad, max(0, lo - pad)]

        return Chart {
            ForEach(pacePoints) { point in
                LineMark(
                    x: .value("日期", point.date),
                    y: .value("配速", point.seconds)
                )
                .interpolationMethod(.catmullRom)
                .foregroundStyle(Theme.accent)
                .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                if pacePoints.count <= 70 {
                    PointMark(
                        x: .value("日期", point.date),
                        y: .value("配速", point.seconds)
                    )
                    .foregroundStyle(Theme.accent)
                    .symbolSize(16)
                }
            }
            if let sel = selectedDate, let nearest = nearestPoint(to: sel) {
                RuleMark(x: .value("日期", nearest.date))
                    .foregroundStyle(.white.opacity(0.20))
                    .annotation(position: .top, spacing: 4) {
                        VStack(spacing: 2) {
                            Text(SwimFormat.monthDay(nearest.date))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            Text("\(SwimFormat.pace(nearest.seconds))/\(mode.rawValue)")
                                .font(.caption.weight(.bold))
                                .monospacedDigit()
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(
                            Color(uiColor: .tertiarySystemBackground),
                            in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                        )
                    }
            }
        }
        .chartYScale(domain: domain)
        .chartXSelection(value: $selectedDate)
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { value in
                AxisGridLine().foregroundStyle(Color.white.opacity(0.06))
                AxisValueLabel {
                    if let v = value.as(Double.self) {
                        Text(SwimFormat.pace(v))
                            .font(.caption2)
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
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private func nearestPoint(to date: Date) -> PacePoint? {
        pacePoints.min { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) }
    }

    // MARK: - 每周里程

    private var volumeCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("每周里程")
                .font(.system(size: 20, weight: .bold))
            if hasVolume {
                Chart(weekPoints) { point in
                    BarMark(
                        x: .value("周", point.start),
                        y: .value("米", point.meters)
                    )
                    .foregroundStyle(Theme.accent.gradient)
                    .cornerRadius(4)
                }
                .frame(height: 170)
                .chartYAxis {
                    AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { value in
                        AxisGridLine().foregroundStyle(Color.white.opacity(0.06))
                        AxisValueLabel {
                            if let v = value.as(Int.self) {
                                Text(SwimFormat.meters(v))
                                    .font(.caption2)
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
}
