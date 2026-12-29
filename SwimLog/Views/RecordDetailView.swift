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

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                if let best {
                    heroCard(best)
                    if progression.count > 1 {
                        progressionCard
                    }
                    timelineCard
                } else {
                    ContentUnavailableView(
                        "还没有 \(distance) 米成绩",
                        systemImage: "trophy",
                        description: Text("添加训练后，个人最速会自动计算。")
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
        }
        .frame(maxWidth: .infinity)
        .cardStyle()
    }

    private var progressionCard: some View {
        let values = progression.map(\.timeSeconds)
        let lo = values.min() ?? 0
        let hi = values.max() ?? 0
        let span = hi - lo
        let pad = span > 0 ? span * 0.15 : 1
        let domain: [Double] = [hi + pad, max(0, lo - pad)]

        return VStack(alignment: .leading, spacing: 12) {
            Text("纪录走势")
                .font(.system(size: 20, weight: .bold))
            Chart {
                ForEach(progression) { point in
                    LineMark(
                        x: .value("日期", point.date),
                        y: .value("成绩", point.timeSeconds)
                    )
                    .interpolationMethod(.stepEnd)
                    .foregroundStyle(Theme.accent)
                    .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    PointMark(
                        x: .value("日期", point.date),
                        y: .value("成绩", point.timeSeconds)
                    )
                    .foregroundStyle(Theme.accent)
                    .symbolSize(24)
                }
            }
            .chartYScale(domain: domain)
            .frame(height: 200)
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
        .cardStyle()
    }

    private var timelineCard: some View {
        let items = Array(progression.enumerated().reversed())
        return VStack(alignment: .leading, spacing: 10) {
            Text("刷新时间线")
                .font(.system(size: 20, weight: .bold))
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
