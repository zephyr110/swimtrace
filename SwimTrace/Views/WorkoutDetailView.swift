import SwiftUI
import SwiftData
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
    /// 长图海报要等地图快照，渲染期间盖个转圈
    @State private var isPreparingShare = false
    @State private var didAutoShare = false
    @State private var selectedHeartRateDate: Date?
    @State private var showHeartRateSheet = false
    @State private var cityName: String?
    /// 分段卡 / 自动组合卡各自选中的粒度，nil 表示跟随记录时的粒度
    @State private var splitUnit: Int?
    @State private var setUnit: Int?

    private var snapshot: WorkoutSnapshot { workout.snapshot }

    /// 删除菜单项的红色垃圾桶图标，与 destructive 文字同色
    private static let deleteIcon: UIImage = UIImage(systemName: "trash")!
        .withTintColor(.systemRed, renderingMode: .alwaysOriginal)

    /// 展示粒度：选过且可用就用，否则沿用记录时的粒度（无分段时 50）
    private func resolvedGranularity(_ selected: Int?) -> Int {
        if let selected, SplitGranularity.isAvailable(workout.splits, for: selected) { return selected }
        return SplitGranularity.defaultGranularity(for: workout.splits)
    }

    private var splitsGranularity: Int { resolvedGranularity(splitUnit) }
    private var setsGranularity: Int { resolvedGranularity(setUnit) }

    /// 按展示粒度合并后的分段（休息处不跨段合并）
    private var displayedSplits: [SwimSplit] {
        SplitGranularity.aggregated(workout.splits, to: splitsGranularity) ?? workout.splits
    }

    private var sets: [SwimSet] {
        SwimSetCalculator.sets(from: workout.splits, durationSeconds: workout.durationSeconds)
    }

    /// 城市与天气补全依赖的位置与时间；训练被编辑（换场馆、改时间等）后任务要重跑
    private struct PlaceKey: Hashable {
        var id: UUID
        var isOpenWater: Bool
        var date: Date
        var durationSeconds: Double
        var venue: PoolVenue?
        var midLatitude: Double?
        var midLongitude: Double?
    }

    private var placeKey: PlaceKey {
        let mid = workout.route.isEmpty ? nil : workout.route[workout.route.count / 2]
        return PlaceKey(
            id: workout.id,
            isOpenWater: workout.isOpenWater,
            date: workout.date,
            durationSeconds: workout.durationSeconds,
            venue: workout.poolVenue,
            midLatitude: mid?.latitude,
            midLongitude: mid?.longitude
        )
    }

    /// 已尝试过天气补全的位置键：预报只覆盖近三个多月，老训练字段永远补不上，同一条不反复请求
    private static var weatherAttempted: Set<PlaceKey> = []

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
        let sets = self.sets
        return ScrollView {
            VStack(spacing: 16) {
                header
                StatGrid(columns: 2, metrics: WorkoutMetrics.detail(for: workout), flat: true)
                if !workout.splits.isEmpty {
                    splitsSection
                        .padding(.horizontal, 16)
                }
                if sets.count >= 2 {
                    setsSection(sets)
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
        .overlay {
            if isPreparingShare {
                ProgressView()
                    .controlSize(.large)
                    .padding(18)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
        }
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
            SharePreviewSheet(image: payload.image, isLongImage: true)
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
        .task(id: placeKey) {
            cityName = await resolveCityName()
        }
        .task(id: placeKey) {
            await backfillWeather()
        }
    }

    /// 天气缺项（泳池训练、旧数据）按位置与训练中点时刻补拉一次，写回后下次直接读
    private func backfillWeather() async {
        let key = placeKey
        guard !Self.weatherAttempted.contains(key) else { return }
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
        let snapshot = await WeatherClient.fetch(spot, includeWaterTemperature: workout.isOpenWater)
        // 断网等瞬时失败拿不到任何值：不记入已尝试，下次进详情页还会再补
        guard snapshot.airTemperatureCelsius != nil || snapshot.waterTemperatureCelsius != nil
                || snapshot.humidityPercent != nil || snapshot.airQualityIndex != nil else { return }
        Self.weatherAttempted.insert(key)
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

    /// 渲染长图海报并弹出预览；地图快照要等网络，异步渲染期间显示转圈
    private func openSharePreview() {
        guard !isPreparingShare else { return }
        isPreparingShare = true
        let workout = workout
        let bests = freshBests
        let gap = gapToBest
        let city = cityName
        Task { @MainActor in
            let image = await SharePosterRenderer.render(
                workout: workout,
                freshBests: bests,
                gapToBest: gap,
                cityName: city
            )
            isPreparingShare = false
            guard let image else { return }
            sharePayload = SharePosterPayload(image: image)
        }
    }

    /// 头部：泳姿徽标 + “类型 · 泳姿”标题与时段；多泳姿时泳姿另起一行胶囊；刷新个人最速时展示距离胶囊横幅
    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 12) {
                    kindMedallion
                    VStack(alignment: .leading, spacing: 2) {
                        Text(workout.kindTitle)
                            .font(.title2.weight(.bold))
                        Text(workout.timeSubtitle)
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
                    StrokeTagRow(strokes: workout.strokes, meters: workout.strokeMeters)
                        .padding(.horizontal, 4)
                }
            }
            if !freshBests.isEmpty {
                PersonalBestBanner(bests: freshBests)
            } else if let gap = gapToBest {
                GapToBestPill(distance: gap.distance, gap: gap.gap)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 4)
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

    /// 分段：标题在卡外（对齐健身 App 的 Splits 标题），卡内是粒度切换、均值/最快摘要、图与表
    private var splitsSection: some View {
        let granularity = splitsGranularity
        let splits = displayedSplits
        let average = SplitGranularity.averageSeconds(workout.splits, per: granularity)
        let fastest = SplitGranularity.fastestIndex(splits, per: granularity)
        return VStack(alignment: .leading, spacing: 10) {
            Text("分段")
                .font(.title3.weight(.bold))
                .padding(.horizontal, 4)
            splitsCard(splits: splits, granularity: granularity, averageSeconds: average, fastestIndex: fastest)
        }
    }

    /// 分段表：粒度切换条下是均值/最快摘要，图在上、表在下；列头小灰字，索引灰、累计距离蓝、配速青，行间细线内缩 16
    private func splitsCard(splits: [SwimSplit], granularity: Int, averageSeconds: Double?, fastestIndex: Int?) -> some View {
        let showDelta = splits.count > 1
        let rows = splits.cumulativeDistanceRows
        let showsSummary = averageSeconds != nil || fastestIndex != nil
        return VStack(spacing: 0) {
            granularityHeader(unit: $splitUnit, resolved: granularity)
            if showsSummary {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Spacer(minLength: 0)
                    if let averageSeconds, showDelta {
                        Text("平均 \(SwimFormat.pace(averageSeconds))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                    if let fastestIndex {
                        Text("最快 #\(fastestIndex + 1)")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.accent)
                            .monospacedDigit()
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
            }
            if showDelta {
                SplitsBarChart(splits: splits, granularity: granularity)
                    .frame(height: 150)
                    .padding(.horizontal, 12)
                    .padding(.top, showsSummary ? 6 : 14)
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

            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                if index > 0 {
                    Hairline(inset: 16)
                }
                SplitTableRow(
                    index: index,
                    distance: row.distance,
                    split: row.split,
                    granularity: granularity,
                    averageSeconds: showDelta ? averageSeconds : nil,
                    isFastest: index == fastestIndex
                )
                .padding(.horizontal, 16)
                .padding(.vertical, 5)
            }
        }
        .padding(.bottom, 4)
        .cardSurface()
    }

    /// 自动组合：按长休息切出的组，每组带分段 chips，可切换 100 / 50 / 25 米
    private func setsSection(_ sets: [SwimSet]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("自动组合")
                .font(.title3.weight(.bold))
                .padding(.horizontal, 4)
            setsCard(sets)
        }
    }

    /// 粒度切换条 + 分隔线（分段卡与自动组合卡共用，各自记住所选粒度）
    private func granularityHeader(unit: Binding<Int?>, resolved: Int) -> some View {
        VStack(spacing: 0) {
            GranularitySegmentedPicker(
                selection: Binding(get: { resolved }, set: { unit.wrappedValue = $0 }),
                isAvailable: { SplitGranularity.isAvailable(workout.splits, for: $0) }
            )
            .padding(.horizontal, 12)
            .padding(.top, 12)
            .padding(.bottom, 10)
            Hairline(inset: 16)
        }
    }

    private func setsCard(_ sets: [SwimSet]) -> some View {
        VStack(spacing: 0) {
            granularityHeader(unit: $setUnit, resolved: setsGranularity)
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
                SwimSetRow(set: set, granularity: setsGranularity)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .accessibilityElement(children: .combine)
            }
        }
        .padding(.bottom, 6)
        .cardSurface()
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

    /// 心率曲线取数：与心率详情大窗、分享海报共用
    private var heartRateData: HeartRateChartData {
        HeartRateChartData(workout: workout)
    }

    private var selectedHeartRatePointID: Int? {
        guard let selectedHeartRateDate else { return nil }
        return heartRateData.nearestPoint(to: selectedHeartRateDate)?.id
    }

    /// 沿用数据页心率图的样式：心形红折线、均值虚线、点选竖线与读数气泡
    private var heartRateCard: some View {
        let data = heartRateData
        return VStack(alignment: .leading, spacing: 12) {
            HeartRateChartView(data: data, selectedDate: $selectedHeartRateDate)
                .frame(height: 190)
                .sensoryFeedback(.selection, trigger: selectedHeartRatePointID) { _, newValue in newValue != nil }
            HStack(spacing: 5) {
                DashedSwatch()
                Text("平均 \(Int(data.average.rounded())) 次/分")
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
