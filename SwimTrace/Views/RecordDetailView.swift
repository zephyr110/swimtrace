import SwiftUI
import SwiftData
import Charts

struct RecordDetailView: View {
    let distance: Int

    @Query(sort: \SwimWorkout.date, order: .reverse) private var workouts: [SwimWorkout]

    private var snapshots: [WorkoutSnapshot] { workouts.map(\.snapshot) }

    private var best: PersonalBest? {
        PersonalBestCalculator.personalBests(from: snapshots).first { $0.distanceMeters == distance }
    }

    private var progression: [PBImprovement] {
        PersonalBestCalculator.progression(for: distance, in: snapshots)
    }

    /// 该距离的全部有效成绩（含未刷新纪录的尝试），散点图用
    private var attempts: [PBAttempt] {
        PersonalBestCalculator.attempts(for: distance, in: snapshots)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                if let best {
                    heroCard(best)
                    if attempts.count > 1 {
                        progressionCard
                    }
                    timelineCard
                } else {
                    ContentUnavailableView(
                        "还没有 \(distance) 米成绩",
                        systemImage: "trophy"
                    )
                    .padding(.top, 60)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .background(Theme.background)
        .navigationTitle("\(distance) 米")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func heroCard(_ best: PersonalBest) -> some View {
        VStack(spacing: 6) {
            Text("个人最速")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.accent)
            Text(SwimFormat.raceTime(best.timeSeconds))
                .font(.metric(46))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text("\(SwimFormat.fullDate(best.date)) · 平均配速 \(SwimFormat.pace(best.pacePer100))/100米")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .monospacedDigit()
            if let worldRecord = WorldRecords.menLongCourseFreestyle[distance], best.timeSeconds > worldRecord {
                Text("距世界纪录 \(SwimFormat.raceTime(best.timeSeconds - worldRecord))")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.accent)
                    .monospacedDigit()
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Theme.accent.opacity(0.14), in: Capsule())
                    .padding(.top, 6)
            }
        }
        .frame(maxWidth: .infinity)
        .cardStyle()
    }

    /// 个人最速阶梯线的点：每次刷新一个台阶，最后一段延续到最后一次尝试
    private struct StepPoint: Identifiable {
        var date: Date
        var timeSeconds: Double
        var id: String
    }

    private func stepPoints(progression: [PBImprovement], attempts: [PBAttempt]) -> [StepPoint] {
        var points = progression.map {
            StepPoint(date: $0.date, timeSeconds: $0.timeSeconds, id: "pb-\($0.workoutID.uuidString)")
        }
        if let last = points.last, let lastAttempt = attempts.last, lastAttempt.date > last.date {
            points.append(StepPoint(date: lastAttempt.date, timeSeconds: last.timeSeconds, id: "hold"))
        }
        return points
    }

    private var progressionCard: some View {
        let attempts = attempts
        let steps = stepPoints(progression: progression, attempts: attempts)
        let values = attempts.map(\.timeSeconds)
        let lo = values.min() ?? 0
        let hi = values.max() ?? 0
        let span = hi - lo
        let pad = span > 0 ? span * 0.15 : 1
        let worldRecord = WorldRecords.menLongCourseFreestyle[distance]
        let top = hi + pad
        // 有世界纪录时纵轴下沿伸到纪录线以下，给标注留出空间
        let bottom = worldRecord.map { max(0, min(lo - pad, $0 - (top - $0) * 0.1)) } ?? max(0, lo - pad)
        let domain: [Double] = [top, bottom]

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("纪录走势")
                    .font(.title3.weight(.bold))
                Spacer(minLength: 4)
                HStack(spacing: 4) {
                    Circle()
                        .fill(Theme.accent.opacity(0.45))
                        .frame(width: 7, height: 7)
                    Text("每次成绩")
                }
                HStack(spacing: 4) {
                    Capsule()
                        .fill(Theme.accent)
                        .frame(width: 12, height: 2.5)
                    Text("个人最速")
                }
                .padding(.leading, 6)
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
            .accessibilityHidden(true)
            ChartReveal {
                Chart {
                    // 散点 = 每次成绩（没刷新纪录的也在），阶梯线 = 历史最好水平
                    ForEach(attempts) { attempt in
                        PointMark(
                            x: .value("日期", attempt.date),
                            y: .value("成绩", attempt.timeSeconds)
                        )
                        .foregroundStyle(Theme.accent.opacity(0.45))
                        .symbolSize(22)
                    }
                    ForEach(steps) { point in
                        LineMark(
                            x: .value("日期", point.date),
                            y: .value("个人最速", point.timeSeconds)
                        )
                        .interpolationMethod(.stepEnd)
                        .foregroundStyle(Theme.accent)
                        .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                    }
                    ForEach(progression) { point in
                        PointMark(
                            x: .value("日期", point.date),
                            y: .value("成绩", point.timeSeconds)
                        )
                        .foregroundStyle(Theme.accent)
                        .symbolSize(40)
                    }
                    if let worldRecord {
                        RuleMark(y: .value("世界纪录", worldRecord))
                            .foregroundStyle(Color.primary.opacity(0.35))
                            .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [6, 4]))
                            .annotation(position: .top, alignment: .trailing, spacing: 4) {
                                Text("世界纪录 \(SwimFormat.raceTime(worldRecord))")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                    }
                }
                .chartYScale(domain: domain)
                .frame(height: 200)
                .chartYAxis {
                    AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { value in
                        AxisGridLine().foregroundStyle(Color.primary.opacity(0.06))
                        AxisValueLabel {
                            if let v = value.as(Double.self) {
                                // 短距离成绩不足 1 分钟，整秒刻度会读成 "0:20" 丢掉百分秒
                                Text(distance <= 100 ? SwimFormat.raceTime(v) : SwimFormat.pace(v))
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
            if worldRecord != nil {
                Text("参考：男子长池自由泳世界纪录")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .cardStyle()
    }

    private var timelineCard: some View {
        let items = Array(progression.enumerated().reversed())
        return VStack(alignment: .leading, spacing: 10) {
            Text("刷新时间线")
                .font(.title3.weight(.bold))
            ForEach(items, id: \.element.id) { index, item in
                if index < items.count - 1 { Divider() }
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(SwimFormat.fullDate(item.date))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        if index > 0 {
                            let delta = item.timeSeconds - progression[index - 1].timeSeconds
                            Text(String(format: "%.2f 秒", delta))
                                .font(.caption.weight(.semibold))
                                .monospacedDigit()
                                .foregroundStyle(Theme.exerciseGreen)
                        } else {
                            Text("首次")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    Text(SwimFormat.raceTime(item.timeSeconds))
                        .font(.headline.weight(.bold))
                        .monospacedDigit()
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }
}
