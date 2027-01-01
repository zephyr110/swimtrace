import SwiftUI
import MapKit
import UIKit

// MARK: - 渲染器

/// 把训练渲染成屏宽长图分享海报：模块与详情页同序（页头 → 指标 → 分段 → 自动组合 → 心率 → 地图 → 备注）同取数
enum SharePosterRenderer {
    @MainActor
    private static var screen: (size: CGSize, scale: CGFloat) {
        if let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first {
            return (scene.screen.bounds.size, scene.screen.scale)
        }
        return (CGSize(width: 393, height: 852), 3)
    }

    /// 地图快照的逻辑尺寸：屏宽减去海报左右 20 外边距与卡片 16 内边距
    private static func mapSize(for screen: CGSize, height: CGFloat) -> CGSize {
        CGSize(width: screen.width - (20 + 16) * 2, height: height)
    }

    @MainActor
    static func render(
        workout: SwimWorkout,
        freshBests: [PersonalBest],
        gapToBest: (distance: Int, gap: Double)? = nil,
        cityName: String? = nil
    ) async -> UIImage? {
        let (size, scale) = screen
        // ImageRenderer 离屏画不了 MKMapView，地图先用 MKMapSnapshotter 出静态底图再叠层
        var routeMap: PosterRouteMap?
        if workout.isOpenWater, !workout.route.isEmpty {
            routeMap = await PosterMapSnapshot.route(workout.route, size: mapSize(for: size, height: 240))
        }
        var venueMap: PosterVenueMap?
        if !workout.isOpenWater, let venue = workout.poolVenue {
            venueMap = await PosterMapSnapshot.venue(venue, size: mapSize(for: size, height: 150))
        }
        let poster = WorkoutSharePoster(
            workout: workout,
            freshBests: freshBests,
            gapToBest: gapToBest,
            cityName: cityName,
            routeMap: routeMap,
            venueMap: venueMap
        )
        return LongImageRenderer.render(poster, width: size.width, scale: scale, background: PosterPalette.background)
    }
}

// MARK: - 静态地图快照

/// 公开水域地图快照：深色底图 + 轨迹点的投影坐标
struct PosterRouteMap {
    let image: UIImage
    let size: CGSize
    let points: [CGPoint]
}

/// 泳池场馆地图快照：深色底图 + 定位标的落点
struct PosterVenueMap {
    let image: UIImage
    let size: CGSize
    let pinPoint: CGPoint
}

/// 离屏海报用不了 MKMapView，按与页面相同的取景出深色静态底图（取自 route / venue）
@MainActor
private enum PosterMapSnapshot {
    private static func options(region: MKCoordinateRegion, size: CGSize) -> MKMapSnapshotter.Options {
        let options = MKMapSnapshotter.Options()
        options.region = region
        options.size = size
        options.scale = 3
        options.traitCollection = UITraitCollection(userInterfaceStyle: .dark)
        return options
    }

    static func route(_ route: [SwimRoutePoint], size: CGSize) async -> PosterRouteMap? {
        let region = MapProjection.region(around: route, multiplier: 1.6, minimumSpan: 0.0015)
        guard let snapshot = try? await MKMapSnapshotter(options: options(region: region, size: size)).start() else {
            return nil
        }
        return PosterRouteMap(image: snapshot.image, size: size, points: route.map { snapshot.point(for: $0.coordinate) })
    }

    static func venue(_ venue: PoolVenue, size: CGSize) async -> PosterVenueMap? {
        let region = MKCoordinateRegion(center: venue.coordinate, latitudinalMeters: 700, longitudinalMeters: 700)
        guard let snapshot = try? await MKMapSnapshotter(options: options(region: region, size: size)).start() else {
            return nil
        }
        return PosterVenueMap(image: snapshot.image, size: size, pinPoint: snapshot.point(for: venue.coordinate))
    }
}

// MARK: - 海报

/// 海报固定深色，不随系统动态色解析（ImageRenderer 离屏渲染更稳定）
private enum PosterPalette {
    static let background = Color.black
    static let card = Color(red: 28 / 255, green: 28 / 255, blue: 30 / 255)
}

/// 训练分享海报：屏宽长图，模块与详情页同序同取数；深色固定，离屏可渲染
struct WorkoutSharePoster: View {
    let workout: SwimWorkout
    let freshBests: [PersonalBest]
    /// 本距离落后个人最速多少（详情页头 gap pill 同款）；刷新最速时不显示
    var gapToBest: (distance: Int, gap: Double)? = nil
    /// 头部城市名（详情页头 location 行同款）
    var cityName: String? = nil
    /// 公开水域静态底图；nil 时退回只画轨迹形状的 Canvas
    var routeMap: PosterRouteMap? = nil
    /// 泳池场馆静态底图；nil 时退回深色底 + 居中定位标
    var venueMap: PosterVenueMap? = nil

    private var strokeColor: Color { Theme.strokeColor(workout.stroke) }

    /// 海报固定按记录时的分段粒度展示，不能切换
    private var splitGranularity: Int { SplitGranularity.defaultGranularity(for: workout.splits) }

    private var splitBlocks: [SwimSplit] {
        SplitGranularity.aggregated(workout.splits, to: splitGranularity) ?? workout.splits
    }

    private var averageSplitSeconds: Double? {
        SplitGranularity.averageSeconds(workout.splits, per: splitGranularity)
    }

    private var fastestIndex: Int? {
        SplitGranularity.fastestIndex(splitBlocks, per: splitGranularity)
    }

    private var sets: [SwimSet] {
        SwimSetCalculator.sets(from: workout.splits, durationSeconds: workout.durationSeconds)
    }

    var body: some View {
        VStack(spacing: 14) {
            headerCard
            statsGrid
            if !workout.splits.isEmpty {
                splitsCard
            }
            if sets.count >= 2 {
                setsCard
            }
            if !workout.heartRateSamples.isEmpty {
                heartRateCard
            }
            mapCard
            if !workout.notes.isEmpty {
                notesCard
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 28)
        .padding(.bottom, 24)
        .frame(maxWidth: .infinity)
    }

    // MARK: 页头

    private var headerCard: some View {
        VStack(spacing: 8) {
            ZStack {
                Circle()
                    .fill(strokeColor.opacity(0.22))
                    .frame(width: 60, height: 60)
                Image(systemName: workout.isOpenWater ? "figure.open.water.swim" : "figure.pool.swim")
                    .font(.system(size: 25, weight: .semibold))
                    .foregroundStyle(strokeColor)
            }
            .padding(.bottom, 2)
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(SwimFormat.meters(workout.distanceMeters))
                    .font(.metric(44))
                Text("米")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(.secondary)
            }
            Text(workout.kindTitle)
                .font(.subheadline.weight(.semibold))
            Text("\(SwimFormat.fullDate(workout.date)) \(SwimFormat.weekday(workout.date))")
                .font(.subheadline)
                .foregroundStyle(.secondary)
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
            if workout.strokes.count > 1 {
                StrokeTagRow(strokes: workout.strokes, meters: workout.strokeMeters)
                    .padding(.top, 2)
            }
            if !freshBests.isEmpty {
                PersonalBestBanner(bests: freshBests)
                    .padding(.top, 4)
            } else if let gap = gapToBest {
                GapToBestPill(distance: gap.distance, gap: gap.gap)
                    .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity)
        .posterCard()
    }

    // MARK: 指标网格

    /// 指标与详情页同一份取数（页头已有大号距离，网格省掉距离），再补上 泳姿 / 类型 两项
    private var posterMetrics: [StatMetric] {
        var items = WorkoutMetrics.detail(for: workout, includesDistance: false)
        items.insert(StatMetric(title: "泳姿", value: workout.strokeSummary), at: min(2, items.count))
        items.insert(
            StatMetric(title: "类型", value: workout.isOpenWater ? "公开水域" : "泳池游泳"),
            at: min(3, items.count)
        )
        return items
    }

    /// 两列卡片网格：不用 LazyVGrid，离屏长图按行直接排，高度可确定
    private var statsGrid: some View {
        let rows = stride(from: 0, to: posterMetrics.count, by: 2).map { start in
            Array(posterMetrics[start..<min(start + 2, posterMetrics.count)])
        }
        return VStack(spacing: 12) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(alignment: .top, spacing: 12) {
                    ForEach(row) { metric in
                        posterStat(metric)
                    }
                    if row.count < 2 {
                        Color.clear.frame(maxWidth: .infinity)
                    }
                }
            }
        }
    }

    private func posterStat(_ metric: StatMetric) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(metric.title)
                .font(.caption)
                .foregroundStyle(.secondary)
            MetricValue(
                value: metric.value,
                unit: metric.unit,
                font: .title3.weight(.bold),
                unitFont: .subheadline.weight(.semibold),
                unitColor: metric.color
            )
            .foregroundStyle(metric.color ?? Color.primary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(PosterPalette.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    // MARK: 分段

    /// 分段卡：标题行 + 柱状图 + 明细表（列宽同详情页：序号 30 / 累计距离 104 / 配速 104 / 对比平均）
    private var splitsCard: some View {
        let splits = splitBlocks
        let showDelta = splits.count > 1
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text("每 \(splitGranularity) 米分段")
                    .font(.title3.weight(.bold))
                Spacer()
                if let average = averageSplitSeconds, showDelta {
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
            .padding(.bottom, 12)
            if showDelta {
                SplitsBarChart(splits: splits, granularity: splitGranularity, animated: false)
                    .frame(height: 180)
                    .padding(.bottom, 8)
                Hairline()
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
            .padding(.top, 10)
            .padding(.bottom, 2)
            ForEach(Array(splits.cumulativeDistanceRows.enumerated()), id: \.offset) { index, row in
                if index > 0 {
                    Hairline()
                }
                SplitTableRow(
                    index: index,
                    distance: row.distance,
                    split: row.split,
                    granularity: splitGranularity,
                    averageSeconds: showDelta ? averageSplitSeconds : nil,
                    isFastest: index == fastestIndex
                )
                .padding(.vertical, 5)
            }
        }
        .posterCard()
    }

    // MARK: 自动组合

    /// 自动组合卡：按长休息切出的组，粒度同记录时的分段粒度（海报不可切换）
    private var setsCard: some View {
        let sets = self.sets
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text("自动组合")
                    .font(.title3.weight(.bold))
                Spacer()
                Text("共 \(sets.count) 组")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            .padding(.bottom, 12)
            Hairline()
            HStack(spacing: 0) {
                Color.clear.frame(width: 30, height: 1)
                Text("距离").frame(width: 84, alignment: .leading)
                Text("用时").frame(width: 70, alignment: .leading)
                Text("配速/\(splitGranularity)米").frame(width: 84, alignment: .leading)
                Spacer(minLength: 0)
                Text("休息")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .padding(.top, 10)
            .padding(.bottom, 2)
            ForEach(Array(sets.enumerated()), id: \.element.id) { index, set in
                if index > 0 {
                    Hairline()
                }
                SwimSetRow(set: set, granularity: splitGranularity)
                    .padding(.vertical, 8)
            }
        }
        .posterCard()
    }

    // MARK: 心率

    /// 心率卡：折线图 + 平均虚线图例（同详情心率卡，静态不可点选）
    private var heartRateCard: some View {
        let data = HeartRateChartData(workout: workout)
        return VStack(alignment: .leading, spacing: 12) {
            Text("心率")
                .font(.title3.weight(.bold))
            HeartRateChartView(data: data, animated: false)
                .frame(height: 190)
            HStack(spacing: 5) {
                DashedSwatch()
                Text("平均 \(Int(data.average.rounded())) 次/分")
                    .monospacedDigit()
                Spacer(minLength: 0)
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .posterCard()
    }

    // MARK: 地图

    @ViewBuilder
    private var mapCard: some View {
        if workout.isOpenWater, !workout.route.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text("地图")
                    .font(.title3.weight(.bold))
                routeMapView
                WeatherStrip(weather: WorkoutWeather(workout: workout))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .posterCard()
        } else if !workout.isOpenWater, let venue = workout.poolVenue {
            VStack(alignment: .leading, spacing: 12) {
                Text("地图")
                    .font(.title3.weight(.bold))
                venueMapView(venue)
                VStack(alignment: .leading, spacing: 2) {
                    Text(venue.name)
                        .font(.headline)
                    if !venue.address.isEmpty {
                        Text(venue.address)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                WeatherStrip(weather: WorkoutWeather(workout: workout))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .posterCard()
        }
    }

    /// 公开水域：静态底图 + 发光轨迹（起 / 终字牌同详情地图）；快照失败时只画轨迹形状兜底
    @ViewBuilder
    private var routeMapView: some View {
        if let routeMap {
            ZStack {
                Image(uiImage: routeMap.image)
                    .resizable()
                    .scaledToFill()
                RouteGlow(points: routeMap.points, endpoint: .pins)
            }
            .frame(width: routeMap.size.width, height: routeMap.size.height)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        } else {
            PosterRouteTrace(route: workout.route)
                .frame(height: 240)
                .background(Color.white.opacity(0.03), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
    }

    /// 泳池场馆：静态底图 + 蓝紫渐变定位标（同泳馆卡注解）；快照失败时深色底 + 居中定位标
    private func venueMapView(_ venue: PoolVenue) -> some View {
        ZStack {
            if let venueMap {
                Image(uiImage: venueMap.image)
                    .resizable()
                    .scaledToFill()
                venuePin
                    .position(venueMap.pinPoint)
            } else {
                PosterPalette.background
                venuePin
            }
        }
        .frame(width: venueMap?.size.width, height: 150)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    /// 场馆定位标：蓝紫渐变圆徽 + 白描边（同 PoolVenueCard 的注解样式）
    private var venuePin: some View {
        ZStack {
            Circle()
                .fill(
                    LinearGradient(
                        colors: [Theme.metricDistance, Theme.metricPool],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            Image(systemName: "figure.pool.swim")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(.white)
        }
        .frame(width: 34, height: 34)
        .overlay(Circle().strokeBorder(.white.opacity(0.9), lineWidth: 2))
        .shadow(color: .black.opacity(0.45), radius: 5, y: 2)
    }

    // MARK: 备注

    private var notesCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("备注")
                .font(.title3.weight(.bold))
            Text(workout.notes)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .posterCard()
    }
}

/// 公开水域轨迹兜底：快照不可用（离线等）时按等距投影把轨迹归一化进画布（北朝上、保持长宽比）
private struct PosterRouteTrace: View {
    let route: [SwimRoutePoint]

    var body: some View {
        Canvas { context, size in
            let points = Self.normalizedTrace(route, in: size)
            guard let first = points.first, let last = points.last else { return }
            var line = Path()
            line.move(to: first)
            for point in points.dropFirst() { line.addLine(to: point) }
            context.stroke(
                line,
                with: .color(Theme.accent),
                style: StrokeStyle(lineWidth: 3.5, lineCap: .round, lineJoin: .round)
            )
            context.fill(Path(ellipseIn: CGRect(x: first.x - 5, y: first.y - 5, width: 10, height: 10)), with: .color(Theme.accent))
            context.fill(Path(ellipseIn: CGRect(x: last.x - 5, y: last.y - 5, width: 10, height: 10)), with: .color(Theme.exerciseGreen))
        }
    }

    private static func normalizedTrace(_ route: [SwimRoutePoint], in size: CGSize) -> [CGPoint] {
        guard !route.isEmpty, size.width > 0, size.height > 0 else { return [] }
        let cosLat = cos(route[0].latitude * .pi / 180)
        let projected = route.map { (x: $0.longitude * cosLat * 111_320, y: -$0.latitude * 111_320) }
        let minX = projected.map(\.x).min() ?? 0
        let maxX = projected.map(\.x).max() ?? 0
        let minY = projected.map(\.y).min() ?? 0
        let maxY = projected.map(\.y).max() ?? 0
        let spanX = max(maxX - minX, 1)
        let spanY = max(maxY - minY, 1)
        let inset: Double = 16
        let scale = min((size.width - inset * 2) / spanX, (size.height - inset * 2) / spanY)
        let offsetX = (size.width - spanX * scale) / 2
        let offsetY = (size.height - spanY * scale) / 2
        return projected.map {
            CGPoint(x: offsetX + ($0.x - minX) * scale, y: offsetY + ($0.y - minY) * scale)
        }
    }
}

private extension View {
    func posterCard() -> some View {
        self
            .padding(16)
            .background(PosterPalette.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

// MARK: - 分享预览与系统分享面板

/// 待分享的海报（sheet(item:) 的载荷，避免闭包读到陈旧的 State）
struct SharePosterPayload: Identifiable {
    let id = UUID()
    let image: UIImage
}

/// 分享前先展示海报原图，确认后进系统分享面板
struct SharePreviewSheet: View {
    let image: UIImage
    /// 读屏文案：海报是训练分享图、地图分享图还是整页长图
    var accessibilityLabel: String = "训练分享海报预览"
    /// 整页长图：预览放进滚动视图，按屏宽铺满上下滚动看全
    var isLongImage: Bool = false

    @Environment(\.dismiss) private var dismiss
    @State private var showActivity = false

    private var poster: some View {
        Image(uiImage: image)
            .resizable()
            .scaledToFit()
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
            }
            .shadow(color: .black.opacity(0.5), radius: 20, y: 10)
            .padding(.horizontal, 32)
            .accessibilityLabel(accessibilityLabel)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 18) {
                if isLongImage {
                    ScrollView {
                        poster
                            .padding(.vertical, 8)
                    }
                } else {
                    poster
                }
                Button {
                    showActivity = true
                } label: {
                    Label("分享…", systemImage: "square.and.arrow.up")
                        .font(.headline)
                        .foregroundStyle(Theme.onAccent)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .padding(.horizontal, 24)
            }
            .padding(.top, 8)
            .padding(.bottom, 16)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.background)
            .navigationTitle("分享预览")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                    }
                    .accessibilityLabel("关闭")
                }
            }
        }
        .sheet(isPresented: $showActivity) {
            ActivityView(activityItems: [image])
                .presentationDetents([.medium, .large])
        }
    }
}

struct ActivityView: UIViewControllerRepresentable {
    let activityItems: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: activityItems, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
