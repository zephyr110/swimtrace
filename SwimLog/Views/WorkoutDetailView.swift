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

    /// 本距离落后个人最速多少秒；这次就是最速、或该距离无最速时为 nil
    private var gapToBest: (distance: Int, gap: Double)? {
        let distance = workout.distanceMeters
        guard PersonalBestCalculator.distances.contains(distance),
              let best = PersonalBestCalculator.personalBests(from: workouts.map(\.snapshot))
                  .first(where: { $0.distanceMeters == distance }),
              best.workoutID != workout.id,
              let own = PersonalBestCalculator.bestEffort(for: distance, in: snapshot)
        else { return nil }
        let gap = own - best.timeSeconds
        return gap > 0.005 ? (distance, gap) : nil
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                header
                StatGrid(columns: 2, metrics: detailMetrics, flat: true)
                if workout.isOpenWater, !workout.route.isEmpty {
                    RouteMapView(workout: workout)
                        .cardStyle()
                        .padding(.horizontal, 16)
                }
                if !workout.splits.isEmpty {
                    splitsSection
                        .padding(.horizontal, 16)
                }
                if !workout.notes.isEmpty {
                    notesCard
                        .padding(.horizontal, 16)
                }
            }
            .padding(.top, 6)
            .padding(.bottom, 24)
        }
        .background(Theme.background)
        .navigationTitle("\(SwimFormat.monthDay(workout.date)) \(SwimFormat.weekday(workout.date))")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        openSharePreview()
                    } label: {
                        Label("分享海报", systemImage: "square.and.arrow.up")
                    }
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
                .accessibilityLabel("更多操作")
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

    /// 头部：右对齐的「类型 · 泳姿」+ 起止时刻（对齐健身 App 训练详情），刷新纪录时补一行奖杯
    private var header: some View {
        let end = workout.date.addingTimeInterval(workout.durationSeconds)
        return VStack(alignment: .trailing, spacing: 2) {
            Text(kindTitle)
                .font(.headline)
            Text("\(SwimFormat.timeOfDay(workout.date))–\(SwimFormat.timeOfDay(end))")
                .font(.body)
                .foregroundStyle(.secondary)
                .monospacedDigit()
            if !freshBests.isEmpty {
                // 拼成一个 Text 才会多行右对齐；分开的 HStack 换行后会撑满整行
                (Text(Image(systemName: "trophy.fill"))
                    + Text(" 刷新个人最速：\(freshBests.map { "\($0.distanceMeters) 米" }.joined(separator: " · "))"))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.accent)
                    .multilineTextAlignment(.trailing)
                    .padding(.top, 4)
            } else if let gap = gapToBest {
                Text("距 \(gap.distance) 米个人最速 +\(String(format: "%.2f", gap.gap)) 秒")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                    .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
        .padding(.horizontal, 20)
        .padding(.top, 4)
    }

    /// "泳池游泳 · 自由泳" / "公开水域 · 蛙泳"
    private var kindTitle: String {
        let kind = workout.isOpenWater ? "公开水域" : "泳池游泳"
        let stroke = workout.stroke
        return stroke == .unknown ? kind : "\(kind) · \(stroke.displayName)"
    }

    /// 训练详情指标表（对齐健身 App 的彩色大数值网格）：用时黄 / 距离蓝 / 配速青 / 心率橙红 / 千卡粉 / 泳池紫 / 划水绿
    private var detailMetrics: [StatMetric] {
        var items: [StatMetric] = []
        items.append(StatMetric(
            title: "用时",
            value: SwimFormat.durationLong(workout.durationSeconds),
            color: Theme.metricTime
        ))
        items.append(StatMetric(
            title: "距离",
            value: SwimFormat.meters(workout.distanceMeters),
            unit: "米",
            color: Theme.metricDistance
        ))
        let pace = PaceCalculator.avgPacePer100(snapshot)
        items.append(StatMetric(
            title: "平均配速",
            value: pace.map { SwimFormat.pace($0) } ?? "—",
            unit: pace == nil ? nil : "/100米",
            color: Theme.metricPace
        ))
        if let heartRate = workout.averageHeartRate {
            items.append(StatMetric(
                title: "平均心率",
                value: "\(heartRate)",
                unit: "次/分",
                color: Theme.metricHeartRate
            ))
        }
        if let kcal = workout.activeEnergyKcal {
            items.append(StatMetric(title: "动态千卡", value: "\(kcal)", unit: "千卡", color: Theme.movePink))
        }
        // 圈数 / 泳池长度只有泳池训练才有（公开水域的 poolLengthMeters 存 0）
        if !workout.isOpenWater, workout.poolLengthMeters > 0 {
            let laps = Int((Double(workout.distanceMeters) / Double(workout.poolLengthMeters)).rounded())
            items.append(StatMetric(title: "圈数", value: "\(laps)", color: Theme.metricPool))
            items.append(StatMetric(
                title: "泳池长度",
                value: "\(workout.poolLengthMeters)",
                unit: "米",
                color: Theme.metricPool
            ))
        }
        if let strokes = workout.strokeCount {
            items.append(StatMetric(
                title: "划水次数",
                value: SwimFormat.meters(strokes),
                unit: "次",
                color: Theme.exerciseGreen
            ))
        }
        if let rate = SwimMetrics.strokeRate(strokes: workout.strokeCount, durationSeconds: workout.durationSeconds) {
            items.append(StatMetric(title: "划水频率", value: "\(rate)", unit: "次/分", color: Theme.exerciseGreen))
        }
        if let swolf = SwimMetrics.swolf(
            strokes: workout.strokeCount,
            durationSeconds: workout.durationSeconds,
            distanceMeters: workout.distanceMeters,
            poolLengthMeters: workout.poolLengthMeters
        ) {
            items.append(StatMetric(title: "SWOLF", value: "\(swolf)", color: Theme.exerciseGreen))
        }
        // 温度不拆单位：°C 跟数字连写，拆开会隔出间隙
        if let water = workout.waterTemperatureCelsius {
            items.append(StatMetric(title: "水温", value: SwimFormat.temperature(water), color: Theme.metricDistance))
        }
        if let air = workout.airTemperatureCelsius {
            items.append(StatMetric(title: "气温", value: SwimFormat.temperature(air), color: Theme.metricTime))
        }
        return items
    }

    /// 分段标题行在卡外（对齐健身 App 的 Splits 标题），卡内只剩列表
    private var splitsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("每 50 米分段")
                    .font(.title3.weight(.bold))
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
            .padding(.horizontal, 4)
            splitsCard
        }
    }

    /// 分段表：图在上、表在下；列头小灰字，索引灰、累计距离蓝、配速青，行间细线内缩 16
    private var splitsCard: some View {
        let splits = workout.splits
        let showDelta = splits.count > 1
        return VStack(spacing: 0) {
            if showDelta {
                SplitsBarChart(splits: splits)
                    .frame(height: 150)
                    .padding(.horizontal, 12)
                    .padding(.top, 14)
                    .padding(.bottom, 8)
                Rectangle()
                    .fill(Theme.hairline)
                    .frame(height: 0.5)
                    .padding(.horizontal, 16)
            }
            HStack(spacing: 0) {
                Color.clear.frame(width: 30, height: 1)
                Text("距离").frame(width: 104, alignment: .leading)
                Text("配速").frame(width: 104, alignment: .leading)
                Spacer(minLength: 0)
                if showDelta { Text("对比平均") }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 2)

            ForEach(Array(splitRows.enumerated()), id: \.offset) { index, row in
                if index > 0 {
                    Rectangle()
                        .fill(Theme.hairline)
                        .frame(height: 0.5)
                        .padding(.horizontal, 16)
                }
                let isFastest = index == fastestIndex
                let delta = averageSplitSeconds.map { row.split.seconds - $0 }
                HStack(spacing: 0) {
                    Text("\(index + 1)")
                        .foregroundStyle(.secondary)
                        .frame(width: 30, alignment: .leading)
                    Text("\(SwimFormat.meters(row.distance)) 米")
                        .foregroundStyle(Theme.metricDistance)
                        .frame(width: 104, alignment: .leading)
                    Text(SwimFormat.pace(row.split.seconds))
                        .fontWeight(isFastest ? .semibold : .regular)
                        .foregroundStyle(Theme.metricPace)
                        .frame(width: 104, alignment: .leading)
                    Spacer(minLength: 0)
                    if showDelta, let delta {
                        Text(Self.deltaText(delta))
                            .font(.footnote)
                            .foregroundStyle(delta < -0.05 ? Theme.exerciseGreen : .secondary)
                    }
                }
                .font(.subheadline)
                .monospacedDigit()
                .padding(.horizontal, 16)
                .padding(.vertical, 5)
            }
        }
        .padding(.bottom, 4)
        .cardSurface()
    }

    /// 每段的累计距离（健身 App 的 Distance 列显示累计值：50 米、100 米…）
    private var splitRows: [(distance: Int, split: SwimSplit)] {
        var total = 0
        return workout.splits.map { split in
            total += split.distanceMeters
            return (total, split)
        }
    }

    /// 与平均每段的差值："-1.2" / "+0.8" / "±0.0"，单位秒
    private static func deltaText(_ delta: Double) -> String {
        if abs(delta) < 0.05 { return "±0.0" }
        return String(format: "%+.1f", delta)
    }

    private var notesCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("备注")
                .font(.title3.weight(.bold))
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
