import SwiftUI
import MapKit

/// 轨迹起终点的小圆标
struct RoutePinLabel: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(Theme.onAccent)
            .frame(width: 22, height: 22)
            .background(color, in: Circle())
            .overlay(Circle().strokeBorder(.white.opacity(0.9), lineWidth: 1.5))
            .shadow(color: color.opacity(0.8), radius: 4)
    }
}

/// 轨迹端点样式：公开水域用“起 / 终”字牌，横渡海峡用光点
enum RouteEndpointStyle {
    case pins
    case dots
}

/// 轨迹发光线条：三层描边叠出光晕（宽淡 → 中 → 亮核），横渡卡与公开水域地图共用
struct RouteGlow: View {
    let points: [CGPoint]
    var endpoint: RouteEndpointStyle = .dots
    /// 主描边线宽，光晕与端点按同比例缩放（卡片里比全屏地图细一号）
    var lineWidth: CGFloat = 2.5

    var body: some View {
        if let first = points.first, let last = points.last {
            let k = lineWidth / 2.5
            ZStack {
                if points.count >= 2 {
                    let path = Self.path(points)
                    path.stroke(Theme.accent.opacity(0.35), style: StrokeStyle(lineWidth: 10 * k, lineCap: .round, lineJoin: .round))
                        .blur(radius: 6 * k)
                    path.stroke(Theme.accent.opacity(0.55), style: StrokeStyle(lineWidth: 4.5 * k, lineCap: .round, lineJoin: .round))
                        .blur(radius: 2 * k)
                    path.stroke(Theme.accent, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
                }
                switch endpoint {
                case .dots:
                    endpointDot(scale: k).position(first)
                    if points.count > 1 { endpointDot(scale: k).position(last) }
                case .pins:
                    // 起点偏左上、终点偏右下（同原 Annotation 锚点）：闭环轨迹两点重合也不互相遮挡
                    RoutePinLabel(text: "起", color: Theme.accent)
                        .position(x: first.x - 11, y: first.y - 11)
                        .accessibilityLabel("起点")
                    if points.count > 1 {
                        RoutePinLabel(text: "终", color: Theme.exerciseGreen)
                            .position(x: last.x + 11, y: last.y + 11)
                            .accessibilityLabel("终点")
                    }
                }
            }
        }
    }

    private static func path(_ points: [CGPoint]) -> Path {
        var path = Path()
        path.move(to: points[0])
        for point in points.dropFirst() { path.addLine(to: point) }
        return path
    }

    private func endpointDot(scale: CGFloat) -> some View {
        Circle()
            .fill(Theme.accent)
            .frame(width: 9 * scale, height: 9 * scale)
            .overlay {
                Circle().stroke(.white.opacity(0.85), lineWidth: 1.5 * scale)
            }
            .shadow(color: Theme.accent.opacity(0.9), radius: 4 * scale)
    }
}

/// 地图投影：与 MapKit 取景一致（Web Mercator，区域完整放入、短边适配居中）
enum MapProjection {
    /// 固定区域的投影：坐标 → 视图坐标
    static func project(_ coordinate: CLLocationCoordinate2D, in region: MKCoordinateRegion, size: CGSize) -> CGPoint {
        let ySpan = mercatorY(region.center.latitude + region.span.latitudeDelta / 2)
            - mercatorY(region.center.latitude - region.span.latitudeDelta / 2)
        let scale = min(size.width / region.span.longitudeDelta, size.height / ySpan)
        return CGPoint(
            x: size.width / 2 + (coordinate.longitude - region.center.longitude) * scale,
            y: size.height / 2 - (mercatorY(coordinate.latitude) - mercatorY(region.center.latitude)) * scale
        )
    }

    /// 可拖动地图的投影：按当前可见地图矩形（onMapCameraChange 给出）线性映射
    static func viewPoint(for coordinate: CLLocationCoordinate2D, in rect: MKMapRect, size: CGSize) -> CGPoint {
        guard rect.size.width > 0, rect.size.height > 0 else { return .zero }
        let point = MKMapPoint(coordinate)
        return CGPoint(
            x: (point.x - rect.origin.x) / rect.size.width * size.width,
            y: (point.y - rect.origin.y) / rect.size.height * size.height
        )
    }

    /// viewPoint 的逆：视图坐标 → 坐标（拖拽落点用）
    static func coordinate(for viewPoint: CGPoint, in rect: MKMapRect, size: CGSize) -> CLLocationCoordinate2D {
        let point = MKMapPoint(
            x: rect.origin.x + viewPoint.x / size.width * rect.size.width,
            y: rect.origin.y + viewPoint.y / size.height * rect.size.height
        )
        return point.coordinate
    }

    static func mercatorY(_ latitude: Double) -> Double {
        log(tan(.pi / 4 + latitude * .pi / 360)) * 180 / .pi
    }

    /// 以轨迹包围盒取景：放大 multiplier 倍，最小跨度兜底
    static func region(around route: [SwimRoutePoint], multiplier: Double, minimumSpan: Double) -> MKCoordinateRegion {
        guard let box = RouteCalculator.boundingBox(of: route) else {
            return MKCoordinateRegion(
                center: CLLocationCoordinate2D(latitude: 0, longitude: 0),
                span: MKCoordinateSpan(latitudeDelta: 0.02, longitudeDelta: 0.02)
            )
        }
        return MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: box.centerLat, longitude: box.centerLon),
            span: MKCoordinateSpan(
                latitudeDelta: max(box.latDelta * multiplier, minimumSpan),
                longitudeDelta: max(box.lonDelta * multiplier, minimumSpan)
            )
        )
    }
}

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
