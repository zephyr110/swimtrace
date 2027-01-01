import SwiftUI
import MapKit
import UIKit

/// 某一周期的横渡换算（横渡卡的数据单位）
struct PeriodCrossing: Identifiable {
    let period: GoalPeriod
    let meters: Int
    let crossing: StraitCrossing
    /// 该周期的里程目标（0 = 未设目标，卡上不出进度条）
    var goalMeters: Int = 0

    var id: String { period.id }

    /// 对目标的完成比例，超额可大于 1
    var goalRatio: Double {
        goalMeters > 0 ? Double(meters) / Double(goalMeters) : 0
    }
}

/// 摘要页“横渡海峡”卡：暗灰无标注海图打底，高亮大号里程 + “相当于横渡 XX N 次”+ 底部目标进度条
struct StraitCardView: View {
    /// 有横渡换算的周期，按周、月、年排序
    let crossings: [PeriodCrossing]
    @Binding var selection: GoalPeriod
    /// 分享长图用：预渲染的静态底图（ImageRenderer 画不了 MKMapView），nil 用实时地图
    var staticBasemap: UIImage? = nil
    /// 分享长图用：离屏渲染画不了 Menu，周期下拉换成静态标签
    var forShare: Bool = false
    @State private var expanded: PeriodCrossing?
    @State private var didAutoExpand = false

    /// 卡片高度（分享长图合成静态底图时按同尺寸取景）
    static let height: CGFloat = 176

    /// 选中周期已不在 crossings 里（如跨周后周里程归零）时退回最后一个可用周期
    private var item: PeriodCrossing? {
        crossings.first { $0.period == selection } ?? crossings.last
    }

    var body: some View {
        if let item {
            card(item)
                .onChange(of: crossings.map(\.period)) { _, periods in
                    guard !periods.contains(selection) else { return }
                    selection = periods.last ?? selection
                }
                .sheet(item: $expanded) { item in
                    StraitMapSheet(item: item)
                }
                .onAppear {
                    guard DebugLaunch.opensExpandedMap, !didAutoExpand else { return }
                    didAutoExpand = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { expanded = item }
                }
        }
    }

    private func card(_ item: PeriodCrossing) -> some View {
        ZStack {
            map(for: item.crossing.strait)
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .center, spacing: 8) {
                    PeriodMenu(selection: $selection, available: Set(crossings.map(\.period)), isStatic: forShare)
                    Spacer(minLength: 4)
                    BasemapCredit()
                }
                hero(item)
                Spacer(minLength: 6)
                if item.goalMeters > 0 {
                    goalBar(item)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(height: Self.height)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay {
            // 上亮下暗的描边，给卡片一圈玻璃切面感
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [.white.opacity(0.18), .white.opacity(0.04)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 0.5
                )
        }
        .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .onTapGesture { expanded = item }
    }

    /// 大号高亮里程打头，其下一句“相当于横渡 XX 次”
    private func hero(_ item: PeriodCrossing) -> some View {
        let strait = item.crossing.strait
        return VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(SwimFormat.meters(item.meters))
                    .font(.metric(36))
                    .foregroundStyle(Theme.accent)
                    .contentTransition(.numericText())
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Text("米")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(Theme.accent)
            }
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text("相当于横渡 ")
                    .foregroundStyle(.white.opacity(0.6))
                Text(strait.name)
                    .foregroundStyle(.white)
                    .fontWeight(.semibold)
                Text(" \(item.crossing.countText) 次")
                    .monospacedDigit()
                    .foregroundStyle(.white.opacity(0.6))
            }
            .font(.subheadline)
        }
        .animation(.snappy, value: item.id)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(item.period.title) \(SwimFormat.meters(item.meters)) 米，相当于横渡\(strait.name) \(item.crossing.countText) 次")
    }

    /// 底部全宽胶囊进度条：按目标完成比例填充（超额封顶），中央“当前/目标 (百分比)”白字粗体
    private func goalBar(_ item: PeriodCrossing) -> some View {
        let fraction = min(max(item.goalRatio, 0), 1)
        let percent = String(format: "%.1f", item.goalRatio * 100)
        return GeometryReader { geo in
            ZStack {
                Capsule(style: .continuous)
                    .fill(.white.opacity(0.14))
                // 填充画矩形再整体裁成胶囊：小比例时填充贴着底轨左端圆角走，不会缩成一根独立竖胶囊
                Rectangle()
                    .fill(Theme.accent)
                    .frame(width: geo.size.width * fraction)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text("\(SwimFormat.meters(item.meters))/\(SwimFormat.meters(item.goalMeters)) (\(percent)%)")
                    .font(.system(size: 17, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                    // 白字压亮色填充段时靠一点暗影收边（参考图同样白字压亮黄）
                    .shadow(color: .black.opacity(0.35), radius: 1.5, y: 0.5)
                    .contentTransition(.numericText())
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .padding(.horizontal, 10)
            }
            .clipShape(Capsule(style: .continuous))
        }
        .frame(height: 32)
        .animation(.snappy, value: item.id)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("目标 \(SwimFormat.meters(item.goalMeters)) 米，已完成 \(percent)%")
    }

    private func map(for strait: Strait) -> some View {
        GeometryReader { geo in
            let region = Self.region(for: strait, size: geo.size)
            let points = strait.route.map { MapProjection.project($0.coordinate, in: region, size: geo.size) }
            ZStack {
                if let staticBasemap {
                    Image(uiImage: staticBasemap)
                        .resizable()
                        .frame(width: geo.size.width, height: geo.size.height)
                } else {
                    StraitBasemap(region: region)
                        // 换海峡要重建地图（region 只在首次布局时生效）
                        .id(strait.id)
                }
                RouteGlow(points: points, endpoint: .dots, lineWidth: 2)
            }
            // 地图比卡片放大一圈：MKMapView 的“法律信息”角标随放大溢出裁剪区
            .scaleEffect(Self.overscale)
            .compositingGroup()
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// 地图比卡片放大一圈，让 MapKit 四角的“法律信息”角标被裁剪掉
    static let overscale: CGFloat = 1.4

    /// 取景：横渡线包围盒中心落在卡片宽 78% 处（右侧空区中心）、高度居中
    static func region(for strait: Strait, size: CGSize) -> MKCoordinateRegion {
        guard let box = RouteCalculator.boundingBox(of: strait.route), size.width > 0, size.height > 0 else {
            return MKCoordinateRegion(
                center: CLLocationCoordinate2D(latitude: 0, longitude: 0),
                span: MKCoordinateSpan(latitudeDelta: 0.02, longitudeDelta: 0.02)
            )
        }
        let latDelta = max(box.latDelta * 4.0, 0.002)
        let lonDelta = max(box.lonDelta * 4.0, 0.002)
        let ySpan = MapProjection.mercatorY(box.centerLat + latDelta / 2) - MapProjection.mercatorY(box.centerLat - latDelta / 2)
        let scale = min(size.width / lonDelta, size.height / ySpan)
        // 乘上 overscale 让放大后的可见取景与放大前一致
        return MKCoordinateRegion(
            center: CLLocationCoordinate2D(
                latitude: box.centerLat,
                longitude: box.centerLon - (size.width * 0.78 - size.width / 2) / scale
            ),
            span: MKCoordinateSpan(latitudeDelta: latDelta * Self.overscale, longitudeDelta: lonDelta * Self.overscale)
        )
    }
}

/// 底图来源署名（Esri Dark Gray Canvas 的署名要求，贴右上角收成小字）
private struct BasemapCredit: View {
    var body: some View {
        Text("© Esri · © OpenStreetMap")
            .font(.system(size: 8, weight: .medium))
            .foregroundStyle(.white.opacity(0.4))
            .accessibilityHidden(true)
    }
}

/// 卡片底图：Esri Dark Gray Canvas 无标注深色瓦片。SwiftUI 的 Map 藏不掉地名标签，改用 MKMapView 换底图
private struct StraitBasemap: UIViewRepresentable {
    let region: MKCoordinateRegion

    func makeUIView(context: Context) -> RegionLockedMapView {
        let map = RegionLockedMapView()
        map.isScrollEnabled = false
        map.isZoomEnabled = false
        map.isRotateEnabled = false
        map.isPitchEnabled = false
        // 瓦片加载前先铺一层水色，避免闪出地图默认底色
        map.backgroundColor = UIColor(red: 35 / 255, green: 34 / 255, blue: 39 / 255, alpha: 1)
        // 底图自带的地名在瓦片滤镜里擦掉（LabelFreeTileOverlay）；tileSize 别改小，按 64pt 渲染会拼出网格缺块
        let tiles = LabelFreeTileOverlay(
            urlTemplate: "https://server.arcgisonline.com/ArcGIS/rest/services/Canvas/World_Dark_Gray_Base/MapServer/tile/{z}/{y}/{x}"
        )
        tiles.canReplaceMapContent = true
        tiles.maximumZ = 16
        map.addOverlay(tiles, level: .aboveLabels)
        map.delegate = context.coordinator
        map.desiredRegion = region
        return map
    }

    func updateUIView(_ map: RegionLockedMapView, context: Context) {
        map.desiredRegion = region
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator: NSObject, MKMapViewDelegate {
        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            if let tiles = overlay as? MKTileOverlay {
                return MKTileOverlayRenderer(tileOverlay: tiles)
            }
            return MKOverlayRenderer(overlay: overlay)
        }
    }
}

/// MKMapView 创建时 bounds 还是零，等布局拿到尺寸再 setRegion；尺寸变了按同一 region 重新取景
private final class RegionLockedMapView: MKMapView {
    var desiredRegion: MKCoordinateRegion?
    private var appliedSize: CGSize = .zero

    override func layoutSubviews() {
        super.layoutSubviews()
        guard let desiredRegion, bounds.width > 0, bounds.height > 0, bounds.size != appliedSize else { return }
        appliedSize = bounds.size
        setRegion(desiredRegion, animated: false)
    }
}
