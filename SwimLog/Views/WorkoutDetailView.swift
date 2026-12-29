import SwiftUI
import SwiftData
import UIKit

struct WorkoutDetailView: View {
    let workout: SwimWorkout

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \SwimWorkout.date, order: .reverse) private var workouts: [SwimWorkout]
    @State private var showEdit = false
    @State private var showDeleteDialog = false
    @State private var sharePayload: SharePosterPayload?
    @State private var didAutoShare = false

    private var snapshot: WorkoutSnapshot { workout.snapshot }

    private var fastestIndex: Int? {
        let splits = workout.splits
        guard !splits.isEmpty else { return nil }
        return splits.indices.min(by: { splits[$0].seconds < splits[$1].seconds })
    }

    private var averageSplitSeconds: Double? {
        let splits = workout.splits
        guard !splits.isEmpty else { return nil }
        return splits.reduce(0) { $0 + $1.seconds } / Double(splits.count)
    }

    /// 这次训练刷新了哪些距离的个人最速
    private var freshBests: [PersonalBest] {
        PersonalBestCalculator.personalBests(from: workouts.map(\.snapshot))
            .filter { $0.workoutID == workout.id }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                headerCard
                statsGrid
                advancedCard
                if workout.isOpenWater, !workout.route.isEmpty {
                    routeCard
                }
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
                Button {
                    openSharePreview()
                } label: {
                    Image(systemName: "square.and.arrow.up")
                }
                .accessibilityLabel("分享训练")
            }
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
        .sheet(item: $sharePayload) { payload in
            SharePreviewSheet(image: payload.image)
        }
        .confirmationDialog("删除这次训练？", isPresented: $showDeleteDialog, titleVisibility: .visible) {
            Button("删除训练", role: .destructive) {
                deleteWorkout()
            }
            Button("取消", role: .cancel) {}
        }
        .onAppear {
            guard DebugLaunch.showsSharePreview, !didAutoShare else { return }
            didAutoShare = true
            // 等导航推入动画结束再弹，否则 sheet 会和转场抢时序渲染成空页
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                openSharePreview()
            }
        }
    }

    /// 渲染全屏海报并弹出预览
    private func openSharePreview() {
        guard let image = SharePosterRenderer.render(workout: workout, freshBests: freshBests) else { return }
        sharePayload = SharePosterPayload(image: image)
    }

    private var headerCard: some View {
        VStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(Theme.strokeColor(workout.stroke).opacity(0.22))
                    .frame(width: 58, height: 58)
                Image(systemName: workout.isOpenWater ? "figure.open.water.swim" : "figure.pool.swim")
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
            if !freshBests.isEmpty {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Image(systemName: "trophy.fill")
                        .font(.caption)
                    Text("刷新个人最速：\(freshBests.map { "\($0.distanceMeters) 米" }.joined(separator: " · "))")
                        .font(.caption.weight(.semibold))
                        .multilineTextAlignment(.leading)
                }
                .foregroundStyle(Theme.accent)
                .padding(.horizontal, 8)
            }
        }
        .frame(maxWidth: .infinity)
        .cardStyle()
    }

    private var statsGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            StatTile(title: "用时", value: SwimFormat.duration(workout.durationSeconds))
            StatTile(
                title: "平均配速",
                value: PaceCalculator.avgPacePer100(snapshot).map { "\(SwimFormat.pace($0))/100米" } ?? "—"
            )
            StatTile(title: "泳姿", value: workout.stroke.displayName)
            if workout.isOpenWater {
                StatTile(title: "类型", value: "公开水域")
            } else {
                StatTile(title: "泳池长度", value: "\(workout.poolLengthMeters) 米")
            }
        }
    }

    /// 进阶指标（有数据的才显示，全都没有则整张卡隐藏）
    private var advancedMetrics: [(title: String, value: String)] {
        var items: [(title: String, value: String)] = []
        if let strokes = workout.strokeCount {
            items.append(("划水次数", "\(SwimFormat.meters(strokes)) 次"))
        }
        if let rate = SwimMetrics.strokeRate(strokes: workout.strokeCount, durationSeconds: workout.durationSeconds) {
            items.append(("划水频率", "\(rate) 次/分"))
        }
        if let swolf = SwimMetrics.swolf(
            strokes: workout.strokeCount,
            durationSeconds: workout.durationSeconds,
            distanceMeters: workout.distanceMeters,
            poolLengthMeters: workout.poolLengthMeters
        ) {
            items.append(("SWOLF", "\(swolf)"))
        }
        if let heartRate = workout.averageHeartRate {
            items.append(("平均心率", "\(heartRate) 次/分"))
        }
        if let kcal = workout.activeEnergyKcal {
            items.append(("动态千卡", "\(kcal) 千卡"))
        }
        return items
    }

    @ViewBuilder
    private var advancedCard: some View {
        let items = advancedMetrics
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text("进阶数据")
                    .font(.headline.weight(.bold))
                LazyVGrid(
                    columns: Array(repeating: GridItem(.flexible(), spacing: 12, alignment: .leading), count: 3),
                    alignment: .leading,
                    spacing: 12
                ) {
                    ForEach(items, id: \.title) { item in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.title)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text(item.value)
                                .font(.title3.weight(.bold))
                                .monospacedDigit()
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardStyle()
        }
    }

    private var routeCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("轨迹")
                    .font(.headline.weight(.bold))
                Spacer()
                Text("\(workout.route.count) 个记录点")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            RouteMapView(route: workout.route)
        }
        .cardStyle()
    }

    private var splitsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("每 50 米分段")
                    .font(.headline.weight(.bold))
                Spacer()
                if let average = averageSplitSeconds, workout.splits.count > 1 {
                    Text("平均 \(SwimFormat.pace(average))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
                if let fastest = fastestIndex {
                    Text("最快 #\(fastest + 1)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.accent)
                        .monospacedDigit()
                        .padding(.leading, 6)
                }
            }
            ForEach(Array(workout.splits.enumerated()), id: \.offset) { index, split in
                if index > 0 { Divider() }
                let delta = averageSplitSeconds.map { split.seconds - $0 }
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
                    if let delta, workout.splits.count > 1 {
                        Text(Self.deltaText(delta))
                            .font(.caption2)
                            .monospacedDigit()
                            .foregroundStyle(delta < -0.05 ? Theme.exerciseGreen : .secondary)
                    }
                    Text(SwimFormat.pace(split.seconds))
                        .font(.subheadline.weight(index == fastestIndex ? .bold : .regular))
                        .monospacedDigit()
                        .foregroundStyle(index == fastestIndex ? Theme.accent : .primary)
                }
            }
        }
        .cardStyle()
    }

    /// 与平均每段的差值："-1.2" / "+0.8" / "±0.0"，单位秒
    private static func deltaText(_ delta: Double) -> String {
        if abs(delta) < 0.05 { return "±0.0" }
        return String(format: "%+.1f", delta)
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
