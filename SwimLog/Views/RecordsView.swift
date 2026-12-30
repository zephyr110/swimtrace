import SwiftUI
import SwiftData

struct RecordsView: View {
    @Query(sort: \SwimWorkout.date, order: .reverse) private var workouts: [SwimWorkout]
    @State private var path: [Int] = DebugLaunch.recordDetailDistance.map { [$0] } ?? []

    private var bests: [Int: PersonalBest] {
        let list = PersonalBestCalculator.personalBests(from: workouts.map(\.snapshot))
        return Dictionary(uniqueKeysWithValues: list.map { ($0.distanceMeters, $0) })
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(Array(PersonalBestCalculator.distances.enumerated()), id: \.element) { index, distance in
                        if index > 0 {
                            Rectangle()
                                .fill(Theme.hairline)
                                .frame(height: 0.5)
                                .padding(.horizontal, 16)
                        }
                        NavigationLink(value: distance) {
                            PBRow(distance: distance, best: bests[distance])
                        }
                        .buttonStyle(.plain)
                    }
                }
                .cardSurface()
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .background(Theme.background)
            .navigationTitle("纪录")
            .navigationDestination(for: Int.self) { distance in
                RecordDetailView(distance: distance)
            }
        }
    }
}

private struct PBRow: View {
    let distance: Int
    let best: PersonalBest?

    var body: some View {
        HStack(spacing: 12) {
            MetricValue(
                value: "\(distance)",
                unit: "米",
                font: .system(size: 20, weight: .heavy),
                unitFont: .caption.weight(.semibold)
            )
            .frame(width: 84, alignment: .leading)
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                if let best {
                    Text(SwimFormat.raceTime(best.timeSeconds))
                        .font(.system(size: 20, weight: .heavy))
                        .monospacedDigit()
                    Text("\(SwimFormat.monthDay(best.date)) · \(SwimFormat.pace(best.pacePer100))/100米")
                        .font(.caption2)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                } else {
                    Text("暂无成绩")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .contentShape(Rectangle())
    }
}
