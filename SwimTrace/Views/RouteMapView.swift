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

/// 地图右上角的玻璃圆钮：展开大窗（公开水域轨迹地图用）
struct ExpandMapButton: View {
    /// 展开箭头的斜向：默认“左上-右下”，横渡卡用“右上-左下”
    var symbol: String = "arrow.up.left.and.arrow.down.right"
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 28, height: 28)
                .background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().strokeBorder(.white.opacity(0.12), lineWidth: 0.5))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("展开地图")
    }
}

/// 训练详情里的公开水域轨迹地图：静态取景 + 发光轨迹，点按弹出可拖动的大图
struct RouteMapView: View {
    let workout: SwimWorkout
    @State private var showExpanded = false
    @State private var didAutoExpand = false

    private var region: MKCoordinateRegion {
        MapProjection.region(around: workout.route, multiplier: 1.6, minimumSpan: 0.0015)
    }

    var body: some View {
        GeometryReader { geo in
            let points = workout.route.map { MapProjection.project($0.coordinate, in: region, size: geo.size) }
            ZStack {
                Map(initialPosition: .region(region), interactionModes: [])
                    .mapStyle(.standard(elevation: .flat, pointsOfInterest: .excludingAll))
                RouteGlow(points: points, endpoint: .pins)
            }
        }
        .frame(height: 240)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(alignment: .topTrailing) {
            ExpandMapButton { showExpanded = true }
                .padding(10)
        }
        .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .onTapGesture { showExpanded = true }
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

/// 大窗里的可拖动 / 缩放地图：发光轨迹覆盖层按 onMapCameraChange 的可见矩形同步
struct InteractiveRouteMap: View {
    let route: [SwimRoutePoint]
    let region: MKCoordinateRegion
    var endpoint: RouteEndpointStyle = .pins
    /// 相机变化时回报当前可见区域（分享时按当前取景渲染）
    var onRegionChange: ((MKCoordinateRegion) -> Void)? = nil

    @State private var camera: MapCameraPosition
    @State private var visibleRect: MKMapRect?

    init(route: [SwimRoutePoint], region: MKCoordinateRegion, endpoint: RouteEndpointStyle = .pins, onRegionChange: ((MKCoordinateRegion) -> Void)? = nil) {
        self.route = route
        self.region = region
        self.endpoint = endpoint
        self.onRegionChange = onRegionChange
        _camera = State(initialValue: .region(region))
    }

    var body: some View {
        GeometryReader { geo in
            Map(position: $camera, interactionModes: [.pan, .zoom])
                .mapStyle(.standard(elevation: .flat, pointsOfInterest: .excludingAll))
                .onMapCameraChange(frequency: .continuous) { context in
                    visibleRect = context.rect
                    onRegionChange?(context.region)
                }
                .overlay {
                    let points = projectedPoints(in: geo.size)
                    RouteGlow(points: points, endpoint: endpoint)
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
