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
                VStack(alignment: .leading, spacing: 12) {
                    Text("从训练分段中自动滚动计算，覆盖常见泳池与公开水域里程。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 4)
                    VStack(spacing: 8) {
                        ForEach(PersonalBestCalculator.distances, id: \.self) { distance in
                            NavigationLink(value: distance) {
                                PBRow(distance: distance, best: bests[distance])
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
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
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text("\(distance)")
                    .font(.system(size: 22, weight: .heavy))
                    .monospacedDigit()
                Text("米")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(width: 84, alignment: .leading)
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                if let best {
                    Text(SwimFormat.raceTime(best.timeSeconds))
                        .font(.system(size: 20, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(Theme.accent)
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
        .padding(14)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}
