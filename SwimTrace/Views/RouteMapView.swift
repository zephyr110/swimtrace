import SwiftUI
import MapKit

/// 训练详情里的公开水域轨迹地图：发光轨迹可双指缩放，轻触卡片弹出可拖动的大图
struct RouteMapView: View {
    let workout: SwimWorkout
    @State private var showExpanded = false
    @State private var didAutoExpand = false

    private var region: MKCoordinateRegion {
        MapProjection.region(around: workout.route, multiplier: 1.6, minimumSpan: 0.0015)
    }

    var body: some View {
        VStack(spacing: 12) {
            InteractiveRouteMap(route: workout.route, region: region, endpoint: .pins, interactionModes: [.zoom], onTap: { showExpanded = true })
                .frame(height: 240)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            WeatherStrip(weather: WorkoutWeather(workout: workout))
        }
        .sheet(isPresented: $showExpanded) {
            WorkoutRouteMapSheet(workout: workout)
        }
        .onAppear {
            guard DebugLaunch.opensExpandedMap, !didAutoExpand else { return }
            didAutoExpand = true
            // 等导航推入动画结束再弹，否则 sheet 会和转场抢时序
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { showExpanded = true }
        }
    }
}

/// 可拖动 / 缩放的轨迹地图：发光轨迹覆盖层按可见地图矩形的变化同步投影
struct InteractiveRouteMap: View {
    let route: [SwimRoutePoint]
    let region: MKCoordinateRegion
    var endpoint: RouteEndpointStyle = .pins
    /// 卡片里只开双指缩放（单指留给页面滚动与轻触展开），大窗里拖动 + 缩放都开
    var interactionModes: MapInteractionModes = [.pan, .zoom]
    /// 相机变化时回报当前可见区域（分享时按当前取景渲染）
    var onRegionChange: ((MKCoordinateRegion) -> Void)? = nil
    /// 轻触地图的回调（挂在包装外的 SwiftUI tap 会被 MKMapView 吞掉，得走 UIKit 手势）
    var onTap: (() -> Void)? = nil

    @State private var visibleRect: MKMapRect?

    init(
        route: [SwimRoutePoint],
        region: MKCoordinateRegion,
        endpoint: RouteEndpointStyle = .pins,
        interactionModes: MapInteractionModes = [.pan, .zoom],
        onRegionChange: ((MKCoordinateRegion) -> Void)? = nil,
        onTap: (() -> Void)? = nil
    ) {
        self.route = route
        self.region = region
        self.endpoint = endpoint
        self.interactionModes = interactionModes
        self.onRegionChange = onRegionChange
        self.onTap = onTap
    }

    var body: some View {
        GeometryReader { geo in
            RouteMapCanvas(
                region: region,
                allowsPan: interactionModes.contains(.pan),
                allowsZoom: interactionModes.contains(.zoom),
                onTap: onTap
            ) { rect, visibleRegion in
                visibleRect = rect
                onRegionChange?(visibleRegion)
            }
            .overlay {
                let points = projectedPoints(in: geo.size)
                RouteGlow(points: points, endpoint: endpoint)
                    .allowsHitTesting(false)
            }
        }
    }

    /// 首帧还没收到相机回调时按初始 region 投影兜底
    private func projectedPoints(in size: CGSize) -> [CGPoint] {
        if let rect = visibleRect {
            return route.map { MapProjection.viewPoint(for: $0.coordinate, in: rect, size: size) }
        }
        return route.map { MapProjection.project($0.coordinate, in: region, size: size) }
    }
}

/// UIKit 的 MKMapView：SwiftUI 的 Map 不开 pan 时仍把单指拖动吞掉，页面滚不动；
/// MKMapView 关掉 isScrollEnabled 后单指拖动漏给外层 ScrollView，双指缩放照常
private struct RouteMapCanvas: UIViewRepresentable {
    let region: MKCoordinateRegion
    let allowsPan: Bool
    let allowsZoom: Bool
    let onTap: (() -> Void)?
    let onCameraChange: (MKMapRect, MKCoordinateRegion) -> Void

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView(frame: .zero)
        map.delegate = context.coordinator
        map.isRotateEnabled = false
        map.isPitchEnabled = false
        map.isZoomEnabled = allowsZoom
        map.isScrollEnabled = allowsPan
        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTap))
        tap.cancelsTouchesInView = false
        map.addGestureRecognizer(tap)
        return map
    }

    func updateUIView(_ map: MKMapView, context: Context) {
        context.coordinator.onCameraChange = onCameraChange
        context.coordinator.onTap = onTap
        map.isZoomEnabled = allowsZoom
        map.isScrollEnabled = allowsPan
        // 拿到非零尺寸后只设一次初始取景，之后不再重置，免得吞掉用户的缩放
        if !context.coordinator.didApplyInitialRegion, map.bounds.width > 0, map.bounds.height > 0 {
            context.coordinator.didApplyInitialRegion = true
            map.setRegion(region, animated: false)
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(onCameraChange: onCameraChange, onTap: onTap)
    }

    final class Coordinator: NSObject, MKMapViewDelegate {
        var onCameraChange: (MKMapRect, MKCoordinateRegion) -> Void
        var onTap: (() -> Void)?
        var didApplyInitialRegion = false
        private var pendingRect = MKMapRect.null
        private var pendingRegion: MKCoordinateRegion?
        private var isDeliveryScheduled = false

        init(onCameraChange: @escaping (MKMapRect, MKCoordinateRegion) -> Void, onTap: (() -> Void)?) {
            self.onCameraChange = onCameraChange
            self.onTap = onTap
        }

        @objc func handleTap() {
            onTap?()
        }

        /// 连续缩放时每帧回调；攒到下一个 runloop 再回传，避开 updateUIView 里设状态
        func mapViewDidChangeVisibleRegion(_ mapView: MKMapView) {
            pendingRect = mapView.visibleMapRect
            pendingRegion = mapView.region
            guard !isDeliveryScheduled else { return }
            isDeliveryScheduled = true
            DispatchQueue.main.async { [weak self] in
                guard let self, let region = self.pendingRegion else { return }
                self.isDeliveryScheduled = false
                self.onCameraChange(self.pendingRect, region)
            }
        }
    }
}
