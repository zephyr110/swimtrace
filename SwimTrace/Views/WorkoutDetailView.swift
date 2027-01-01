import SwiftUI
import SwiftData
import Charts
import UIKit
import CoreLocation

struct WorkoutDetailView: View {
    let workout: SwimWorkout

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \SwimWorkout.date, order: .reverse) private var workouts: [SwimWorkout]
    @State private var showEdit = false
    @State private var showDeleteDialog = false
    @State private var sharePayload: SharePosterPayload?
    @State private var didAutoShare = false
    @State private var selectedHeartRateDate: Date?
    @State private var showHeartRateSheet = false
    @State private var cityName: String?
    /// 分段卡 / 自动组合卡各自选中的粒度，nil 表示跟随记录时的粒度
    @State private var splitUnit: Int?
    @State private var setUnit: Int?

    private var snapshot: WorkoutSnapshot { workout.snapshot }

    /// 图表用的心率点：训练开始时刻 + 相对秒数换算出真实时刻
    private struct HeartRateChartPoint: Identifiable {
        let id: Int
        let date: Date
        let bpm: Int
    }

    /// 删除菜单项的红色垃圾桶图标，与 destructive 文字同色
    private static let deleteIcon: UIImage = UIImage(systemName: "trash")!
        .withTintColor(.systemRed, renderingMode: .alwaysOriginal)

    /// 展示粒度：选过且可用就用，否则沿用记录时的粒度（无分段时 50）
    private var splitsGranularity: Int {
        if let splitUnit, SplitGranularity.isAvailable(workout.splits, for: splitUnit) { return splitUnit }
        return SplitGranularity.defaultGranularity(for: workout.splits)
    }

    private var setsGranularity: Int {
        if let setUnit, SplitGranularity.isAvailable(workout.splits, for: setUnit) { return setUnit }
        return SplitGranularity.defaultGranularity(for: workout.splits)
    }

    /// 按展示粒度合并后的分段（休息处不跨段合并）
    private var displayedSplits: [SwimSplit] {
        SplitGranularity.aggregated(workout.splits, to: splitsGranularity) ?? workout.splits
    }

    private var sets: [SwimSet] {
        SwimSetCalculator.sets(from: workout.splits, durationSeconds: workout.durationSeconds)
    }

    private var fastestIndex: Int? {
        SplitGranularity.fastestIndex(displayedSplits, per: splitsGranularity)
    }

    private var averageSplitSeconds: Double? {
        SplitGranularity.averageSeconds(workout.splits, per: splitsGranularity)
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
                if !workout.splits.isEmpty {
                    splitsSection
                        .padding(.horizontal, 16)
                }
                if sets.count >= 2 {
                    setsSection
                        .padding(.horizontal, 16)
                }
                if !workout.heartRateSamples.isEmpty {
                    heartRateSection
                        .padding(.horizontal, 16)
                }
                if workout.isOpenWater, !workout.route.isEmpty {
                    mapSection("地图") {
                        RouteMapView(workout: workout)
                            .cardStyle()
                    }
                }
                if !workout.isOpenWater, let venue = workout.poolVenue {
                    mapSection("地图") {
                        PoolVenueCard(venue: venue, weather: WorkoutWeather(workout: workout))
                    }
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
        .sheet(isPresented: $showHeartRateSheet) {
            HeartRateDetailSheet(workout: workout)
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
        .task(id: workout.id) {
            cityName = await resolveCityName()
        }
        .task(id: workout.id) {
            await backfillWeather()
        }
    }

    /// 天气缺项（泳池训练、旧数据）按位置与训练中点时刻补拉一次，写回后下次直接读
    private func backfillWeather() async {
        guard workout.airTemperatureCelsius == nil || workout.humidityPercent == nil || workout.airQualityIndex == nil else { return }
        let spot: WeatherClient.Spot?
        if workout.isOpenWater, !workout.route.isEmpty {
            spot = WeatherClient.spot(route: workout.route, startedAt: workout.date, durationSeconds: workout.durationSeconds)
        } else if !workout.isOpenWater, let venue = workout.poolVenue {
            spot = WeatherClient.spot(venue: venue, startedAt: workout.date, durationSeconds: workout.durationSeconds)
        } else {
            spot = nil
        }
        guard let spot else { return }
        let snapshot = await WeatherClient.fetch(spot)
        guard WeatherClient.apply(snapshot, to: workout) else { return }
        try? context.save()
    }

    /// 头部城市名：泳池训练先看游泳馆地址，公开水域或地址里没有城市时按坐标反查（轨迹取中点）
    private func resolveCityName() async -> String? {
        if !workout.isOpenWater, let venue = workout.poolVenue {
            if let city = CityResolver.city(fromAddress: venue.address) { return city }
            return await CityResolver.city(at: venue.coordinate)
        }
        if workout.isOpenWater, !workout.route.isEmpty {
            let mid = workout.route[workout.route.count / 2]
            return await CityResolver.city(at: CLLocationCoordinate2D(latitude: mid.latitude, longitude: mid.longitude))
        }
        return nil
    }

    /// 地图小节：卡外标题 + 地图卡（标题样式同分段 / 心率 / 备注）
    private func mapSection<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.title3.weight(.bold))
                .padding(.horizontal, 4)
            content()
        }
        .padding(.horizontal, 16)
    }

    /// 渲染全屏海报并弹出预览
    private func openSharePreview() {
        guard let image = SharePosterRenderer.render(workout: workout, freshBests: freshBests) else { return }
        sharePayload = SharePosterPayload(image: image)
    }

    /// 头部：泳姿徽标 + “类型 · 泳姿”标题与时段；多泳姿时泳姿另起一行胶囊；刷新个人最速时展示距离胶囊横幅
    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 12) {
                    kindMedallion
                    VStack(alignment: .leading, spacing: 2) {
                        Text(kindTitle)
                            .font(.title2.weight(.bold))
                        Text(headerSubtitle)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                        if let cityName {
                            HStack(spacing: 3) {
                                Image(systemName: "location.fill")
                                    .font(.caption2.weight(.semibold))
                                Text(cityName)
                                    .font(.subheadline)
                            }
                            .foregroundStyle(.secondary)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 4)
                if workout.strokes.count > 1 {
                    strokeTagRow
                }
            }
            if !freshBests.isEmpty {
                pbBanner
            } else if let gap = gapToBest {
                gapPill(gap)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 4)
    }

    /// 多泳姿：每个泳姿一枚按泳姿着色的胶囊（带该泳姿米数），放不下自动换行
    private var strokeTagRow: some View {
        let meters = workout.strokeMeters
        return FlowLayout(spacing: 6, lineSpacing: 6) {
            ForEach(workout.strokes) { stroke in
                let color = Theme.strokeColor(stroke)
                HStack(spacing: 4) {
                    Text(stroke.displayName)
                    if let value = meters[stroke] {
                        Text("\(SwimFormat.meters(value)) 米")
                            .fontWeight(.medium)
                            .monospacedDigit()
                            .opacity(0.75)
                    }
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(color)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(color.opacity(0.14), in: Capsule())
                .overlay(Capsule().strokeBorder(color.opacity(0.22), lineWidth: 0.5))
            }
        }
        .padding(.horizontal, 4)
    }

    /// 头部左侧泳姿徽标：深色圆底 + 泳姿色图标（同分享海报页头徽标）
    private var kindMedallion: some View {
        let color = Theme.strokeColor(workout.stroke)
        return ZStack {
            Circle()
                .fill(color.opacity(0.22))
            Image(systemName: workout.isOpenWater ? "figure.open.water.swim" : "figure.pool.swim")
                .font(.system(size: 21, weight: .semibold))
                .foregroundStyle(color)
        }
        .frame(width: 46, height: 46)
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

    /// 单泳姿 "泳池游泳 · 自由泳"；多泳姿只留类别，泳姿由下方胶囊行逐个列出
    private var kindTitle: String {
        let kind = workout.isOpenWater ? "公开水域" : "泳池游泳"
        let strokes = workout.strokes
        guard strokes.count == 1 else { return kind }
        return "\(kind) · \(strokes[0].displayName)"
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
                Text("每 \(splitsGranularity) 米分段")
                    .font(.title3.weight(.bold))
                Spacer()
                if let average = averageSplitSeconds, displayedSplits.count > 1 {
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
        let splits = displayedSplits
        let showDelta = splits.count > 1
        return VStack(spacing: 0) {
            GranularitySegmentedPicker(
                selection: Binding(get: { splitsGranularity }, set: { splitUnit = $0 }),
                isAvailable: { SplitGranularity.isAvailable(workout.splits, for: $0) }
            )
            .padding(.horizontal, 12)
            .padding(.top, 12)
            .padding(.bottom, 10)
            Hairline(inset: 16)
            if showDelta {
                SplitsBarChart(splits: splits, granularity: splitsGranularity)
                    .frame(height: 150)
                    .padding(.horizontal, 12)
                    .padding(.top, 14)
                    .padding(.bottom, 8)
                Hairline(inset: 16)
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
                    Hairline(inset: 16)
                }
                let isFastest = index == fastestIndex
                let pace = row.split.normalizedSeconds(per: splitsGranularity)
                let delta = averageSplitSeconds.map { pace - $0 }
                HStack(spacing: 0) {
                    Text("\(index + 1)")
                        .foregroundStyle(.secondary)
                        .frame(width: 30, alignment: .leading)
                    Text("\(SwimFormat.meters(row.distance)) 米")
                        .foregroundStyle(Theme.metricDistance)
                        .frame(width: 104, alignment: .leading)
                    Text(SwimFormat.pace(pace))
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
        return displayedSplits.map { split in
            total += split.distanceMeters
            return (total, split)
        }
    }

    /// 与平均每段的差值："-1.2" / "+0.8" / "±0.0"，单位秒
    private static func deltaText(_ delta: Double) -> String {
        if abs(delta) < 0.05 { return "±0.0" }
        return String(format: "%+.1f", delta)
    }

    /// 自动组合：按长休息切出的组，每组带分段 chips，可切换 100 / 50 / 25 米
    private var setsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("自动组合")
                    .font(.title3.weight(.bold))
                Spacer()
                Text("共 \(sets.count) 组")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            .padding(.horizontal, 4)
            setsCard
        }
    }

    private var setsCard: some View {
        VStack(spacing: 0) {
            GranularitySegmentedPicker(
                selection: Binding(get: { setsGranularity }, set: { setUnit = $0 }),
                isAvailable: { SplitGranularity.isAvailable(workout.splits, for: $0) }
            )
            .padding(.horizontal, 12)
            .padding(.top, 12)
            .padding(.bottom, 10)
            Hairline(inset: 16)
            HStack(spacing: 0) {
                Color.clear.frame(width: 30, height: 1)
                Text("距离").frame(width: 84, alignment: .leading)
                Text("用时").frame(width: 70, alignment: .leading)
                Text("配速/\(setsGranularity)米").frame(width: 84, alignment: .leading)
                Spacer(minLength: 0)
                Text("休息")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 2)

            ForEach(Array(sets.enumerated()), id: \.element.id) { index, set in
                if index > 0 {
                    Hairline(inset: 16)
                }
                setRow(set)
            }
        }
        .padding(.bottom, 6)
        .cardSurface()
    }

    private func setRow(_ set: SwimSet) -> some View {
        let pace = set.seconds * Double(setsGranularity) / Double(max(1, set.distanceMeters))
        let blocks = SplitGranularity.aggregated(set.splits, to: setsGranularity) ?? set.splits
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 0) {
                Text("\(set.index)")
                    .foregroundStyle(.secondary)
                    .frame(width: 30, alignment: .leading)
                Text("\(SwimFormat.meters(set.distanceMeters)) 米")
                    .foregroundStyle(Theme.metricDistance)
                    .frame(width: 84, alignment: .leading)
                Text(SwimFormat.pace(set.seconds))
                    .foregroundStyle(Theme.metricTime)
                    .frame(width: 70, alignment: .leading)
                Text(SwimFormat.pace(pace))
                    .foregroundStyle(Theme.metricPace)
                    .frame(width: 84, alignment: .leading)
                Spacer(minLength: 0)
                if let rest = set.restAfterSeconds {
                    Text("休息 \(SwimFormat.pace(rest))")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .font(.subheadline)
            .monospacedDigit()
            if blocks.count > 1 {
                FlowLayout(spacing: 5, lineSpacing: 5) {
                    ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                        Text(SwimFormat.pace(block.normalizedSeconds(per: setsGranularity)))
                            .font(.caption)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Theme.tertiaryFill, in: Capsule())
                    }
                }
                .padding(.leading, 30)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
    }

    /// 心率曲线：标题在卡外，对齐分段标题；最高心率标在图内峰值点上方
    private var heartRateSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("心率")
                .font(.title3.weight(.bold))
                .padding(.horizontal, 4)
            heartRateCard
        }
    }

    private var heartRatePoints: [HeartRateChartPoint] {
        workout.heartRateSamples.enumerated().map { index, sample in
            HeartRateChartPoint(
                id: index,
                date: workout.date.addingTimeInterval(sample.elapsedSeconds),
                bpm: sample.bpm
            )
        }
    }

    private var peakHeartRatePoint: HeartRateChartPoint? {
        heartRatePoints.max { $0.bpm < $1.bpm }
    }

    /// 虚线用记录的均值（与指标网格的数字一致），没有时退回样本均值
    private var chartAverageHeartRate: Double {
        if let average = workout.averageHeartRate { return Double(average) }
        let samples = workout.heartRateSamples
        return Double(samples.reduce(0) { $0 + $1.bpm }) / Double(max(1, samples.count))
    }

    private func nearestHeartRatePoint(to date: Date) -> HeartRateChartPoint? {
        heartRatePoints.min { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) }
    }

    private var selectedHeartRatePointID: Int? {
        guard let selectedHeartRateDate else { return nil }
        return nearestHeartRatePoint(to: selectedHeartRateDate)?.id
    }

    /// 沿用数据页心率图的样式：心形红折线、均值虚线、点选竖线与读数气泡
    private var heartRateCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            heartRateChart
                .frame(height: 190)
            HStack(spacing: 5) {
                DashedSwatch()
                Text("平均 \(Int(chartAverageHeartRate.rounded())) 次/分")
                    .monospacedDigit()
                Spacer(minLength: 0)
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .cardStyle()
        .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        // chartXSelection 的拖动识别器会吃掉轻触，用 simultaneousGesture 才抢得到
        .simultaneousGesture(TapGesture().onEnded {
            selectedHeartRateDate = nil
            showHeartRateSheet = true
        })
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("展开心率详情")
    }

    private var heartRateChart: some View {
        let points = heartRatePoints
        let values = points.map { Double($0.bpm) }
        let lo = values.min() ?? 0
        let hi = values.max() ?? 0
        let span = hi - lo
        let pad = span > 0 ? max(2, span * 0.15) : 5
        // 顶部多留些空给峰值点上的数字标注
        let domain: [Double] = [max(0, lo - pad), hi + pad * 1.5]
        let average = chartAverageHeartRate
        let lastElapsed = workout.heartRateSamples.last?.elapsedSeconds ?? 0
        let end = workout.date.addingTimeInterval(max(workout.durationSeconds, lastElapsed, 1))

        return Chart {
            ForEach(points) { point in
                LineMark(
                    x: .value("时间", point.date),
                    y: .value("心率", Double(point.bpm))
                )
                .interpolationMethod(.catmullRom)
                .foregroundStyle(Theme.metricHeartRate)
                .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                if points.count <= 70 {
                    PointMark(
                        x: .value("时间", point.date),
                        y: .value("心率", Double(point.bpm))
                    )
                    .foregroundStyle(Theme.metricHeartRate)
                    .symbolSize(16)
                }
            }
            if let peak = peakHeartRatePoint {
                PointMark(
                    x: .value("时间", peak.date),
                    y: .value("心率", Double(peak.bpm))
                )
                .foregroundStyle(Theme.metricHeartRate)
                .symbolSize(40)
                .annotation(position: .top, spacing: 1) {
                    Text("\(peak.bpm)")
                        .font(.caption2.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(Theme.metricHeartRate)
                }
            }
            if values.count > 1 {
                RuleMark(y: .value("平均", average))
                    .foregroundStyle(Color.primary.opacity(0.28))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
            }
            if let sel = selectedHeartRateDate, let nearest = nearestHeartRatePoint(to: sel) {
                RuleMark(x: .value("时间", nearest.date))
                    .foregroundStyle(Color.primary.opacity(0.20))
                    .annotation(position: .top, spacing: 4) {
                        VStack(spacing: 2) {
                            Text(SwimFormat.timeOfDay(nearest.date))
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
        .chartXScale(domain: workout.date...end)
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
                        Text(SwimFormat.timeOfDay(date))
                            .font(.caption2)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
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
