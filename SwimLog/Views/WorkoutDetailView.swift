import SwiftUI
import SwiftData

struct WorkoutDetailView: View {
    let workout: SwimWorkout

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var showEdit = false
    @State private var showDeleteDialog = false

    private var snapshot: WorkoutSnapshot { workout.snapshot }

    private var fastestIndex: Int? {
        let splits = workout.splits
        guard !splits.isEmpty else { return nil }
        return splits.indices.min(by: { splits[$0].seconds < splits[$1].seconds })
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                headerCard
                statsGrid
                if !workout.splits.isEmpty {
                    splitsCard
                }
                if !workout.notes.isEmpty {
                    notesCard
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .background(Theme.background)
        .navigationTitle("训练详情")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        showEdit = true
                    } label: {
                        Label("编辑", systemImage: "pencil")
                    }
                    Button(role: .destructive) {
                        showDeleteDialog = true
                    } label: {
                        Label("删除训练", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .sheet(isPresented: $showEdit) {
            WorkoutFormView(workout: workout)
        }
        .confirmationDialog("删除这次训练？", isPresented: $showDeleteDialog, titleVisibility: .visible) {
            Button("删除训练", role: .destructive) {
                deleteWorkout()
            }
            Button("取消", role: .cancel) {}
        }
    }

    private var headerCard: some View {
        VStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(Theme.strokeColor(workout.stroke).opacity(0.22))
                    .frame(width: 58, height: 58)
                Image(systemName: "figure.pool.swim")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(Theme.strokeColor(workout.stroke))
            }
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(SwimFormat.meters(workout.distanceMeters))
                    .font(.metric(34))
                Text("米")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            Text("\(SwimFormat.fullDate(workout.date)) \(SwimFormat.weekday(workout.date))")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .cardStyle()
    }

    private var statsGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            statCard(title: "用时", value: SwimFormat.duration(workout.durationSeconds))
            statCard(
                title: "平均配速",
                value: PaceCalculator.avgPacePer100(snapshot).map { "\(SwimFormat.pace($0))/100米" } ?? "—"
            )
            statCard(title: "泳姿", value: workout.stroke.displayName)
            statCard(title: "泳池长度", value: "\(workout.poolLengthMeters) 米")
        }
    }

    private func statCard(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title3.weight(.bold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle(cornerRadius: 18)
    }

    private var splitsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("每 50 米分段")
                    .font(.headline.weight(.bold))
                Spacer()
                if let fastest = fastestIndex {
                    Text("最快 #\(fastest + 1)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.accent)
                        .monospacedDigit()
                }
            }
            ForEach(Array(workout.splits.enumerated()), id: \.offset) { index, split in
                if index > 0 { Divider() }
                HStack {
                    Text("#\(index + 1)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                        .frame(width: 34, alignment: .leading)
                    Text("\(split.distanceMeters) 米")
                        .font(.subheadline)
                    if index == fastestIndex {
                        Text("最快")
                            .font(.caption2.weight(.bold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Theme.accent.opacity(0.20), in: Capsule())
                            .foregroundStyle(Theme.accent)
                    }
                    Spacer()
                    Text(SwimFormat.pace(split.seconds))
                        .font(.subheadline.weight(index == fastestIndex ? .bold : .regular))
                        .monospacedDigit()
                        .foregroundStyle(index == fastestIndex ? Theme.accent : .primary)
                }
            }
        }
        .cardStyle()
    }

    private var notesCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("备注")
                .font(.headline.weight(.bold))
            Text(workout.notes)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    private func deleteWorkout() {
        context.delete(workout)
        try? context.save()
        dismiss()
    }
}
