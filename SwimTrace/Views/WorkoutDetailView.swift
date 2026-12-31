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

    /// 删除菜单项的红色垃圾桶图标，与 destructive 文字同色
    private static let deleteIcon: UIImage = UIImage(systemName: "trash")!
        .withTintColor(.systemRed, renderingMode: .alwaysOriginal)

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
                    notesSection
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
                        // 菜单里的图标统一按强调色模板染，destructive 只管文字；要红色图标得给预染的非模板图
                        Label {
                            Text("删除训练")
                        } icon: {
                            Image(uiImage: Self.deleteIcon)
                        }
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

    /// 头部：泳姿徽标 + “类型 · 泳姿”标题与时段；刷新个人最速时展示距离胶囊横幅
    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                kindMedallion
                VStack(alignment: .leading, spacing: 2) {
                    Text(kindTitle)
                        .font(.title2.weight(.bold))
                    Text(headerSubtitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 4)
            if !freshBests.isEmpty {
                pbBanner
            } else if let gap = gapToBest {
                gapPill(gap)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 4)
    }

    /// 头部左侧泳姿徽标：泳池蓝紫渐变 / 公开水域青蓝渐变
    private var kindMedallion: some View {
        let colors = workout.isOpenWater
            ? [Theme.standCyan, Theme.metricDistance]
            : [Theme.metricDistance, Theme.metricPool]
        return ZStack {
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
            Image(systemName: workout.isOpenWater ? "figure.open.water.swim" : "figure.pool.swim")
                .font(.system(size: 21, weight: .bold))
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.25), radius: 1, y: 1)
        }
        .frame(width: 46, height: 46)
        .shadow(color: colors[0].opacity(0.35), radius: 8, y: 3)
        .accessibilityHidden(true)
    }

    /// "14:00–14:33 · 50 米泳池"（公开水域只有时段）
    private var headerSubtitle: String {
        let end = workout.date.addingTimeInterval(workout.durationSeconds)
        let range = "\(SwimFormat.timeOfDay(workout.date))–\(SwimFormat.timeOfDay(end))"
        if !workout.isOpenWater, workout.poolLengthMeters > 0 {
            return "\(range) · \(workout.poolLengthMeters) 米泳池"
        }
        return range
    }

    /// 刷新个人最速：奖杯标题 + 距离胶囊（放不下自动换行）
    private var pbBanner: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "trophy.fill")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Theme.accent)
                Text("刷新个人最速")
                    .font(.subheadline.weight(.semibold))
                Spacer(minLength: 0)
                Text("\(freshBests.count) 项")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            FlowLayout(spacing: 6, lineSpacing: 6) {
                ForEach(freshBests) { best in
                    Text("\(SwimFormat.meters(best.distanceMeters)) 米")
                        .font(.caption.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(Theme.accent)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Theme.accent.opacity(0.14), in: Capsule())
                        .overlay(Capsule().strokeBorder(Theme.accent.opacity(0.22), lineWidth: 0.5))
                }
            }
        }
        .padding(14)
        .background {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Theme.accent.opacity(0.16), Theme.accent.opacity(0.04)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(Theme.accent.opacity(0.22), lineWidth: 0.5)
                )
        }
    }

    /// 未刷新但本距离有个人最速：差了多少
    private func gapPill(_ gap: (distance: Int, gap: Double)) -> some View {
        HStack(spacing: 5) {
            Image(systemName: "stopwatch")
                .font(.caption2.weight(.semibold))
            Text("距 \(gap.distance) 米个人最速 +\(SwimFormat.raceTime(gap.gap))")
                .font(.caption.weight(.semibold))
                .monospacedDigit()
        }
        .foregroundStyle(.secondary)
        .padding(.horizontal, 11)
        .padding(.vertical, 6)
        .background(Color.white.opacity(0.06), in: Capsule())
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
        // °C 作为单位排小号字，与“次/分”等指标一致
        if let water = workout.waterTemperatureCelsius {
            items.append(StatMetric(
                title: "水温",
                value: SwimFormat.temperatureValue(water),
                unit: "°C",
                color: Theme.metricDistance
            ))
        }
        if let air = workout.airTemperatureCelsius {
            items.append(StatMetric(
                title: "气温",
                value: SwimFormat.temperatureValue(air),
                unit: "°C",
                color: Theme.metricTime
            ))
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

    /// 备注：标题在卡外，对齐分段标题的样式
    private var notesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("备注")
                .font(.title3.weight(.bold))
                .padding(.horizontal, 4)
            Text(workout.notes)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .cardStyle()
        }
        .padding(.horizontal, 16)
    }

    private func deleteWorkout() {
        context.delete(workout)
        try? context.save()
        dismiss()
    }
}
