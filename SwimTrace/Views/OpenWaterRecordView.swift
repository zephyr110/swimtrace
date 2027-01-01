import SwiftUI
import SwiftData
import MapKit
import UIKit

/// 公开水域 GPS 实时记录页
struct OpenWaterRecordView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var recorder = OpenWaterRecorder()
    @State private var camera: MapCameraPosition = .region(Self.fallbackRegion)
    /// 当前可见地图矩形（相机变化时更新），端点牌按它投影
    @State private var visibleRect: MKMapRect?
    @State private var stroke: SwimStroke = .freestyle
    @State private var showFinishDialog = false
    @State private var showTooShortDialog = false
    @State private var showDiscardDialog = false
    @State private var didAutoStart = false
    /// 相机跟随当前位置（点定位按钮开启，手动拖地图即解除）
    @State private var followsUser = false
    @State private var didInitialCenter = false

    /// 定位不可用时的兜底取景（西湖）
    private static let fallbackRegion = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 30.246, longitude: 120.144),
        span: MKCoordinateSpan(latitudeDelta: 0.03, longitudeDelta: 0.03)
    )

    /// 定位到当前位置的取景跨度（约 550 米）
    private static let locateSpan = MKCoordinateSpan(latitudeDelta: 0.005, longitudeDelta: 0.005)

    private var isActive: Bool {
        recorder.phase == .recording || recorder.phase == .paused
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                map
                VStack(alignment: .trailing, spacing: 12) {
                    if recorder.phase != .denied {
                        locateButton
                    }
                    controlPanel
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
            }
            .background(Theme.background)
            .navigationTitle("公开水域记录")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("关闭") {
                        if isActive {
                            showDiscardDialog = true
                        } else {
                            dismiss()
                        }
                    }
                }
            }
            .confirmationDialog("结束并保存？", isPresented: $showFinishDialog, titleVisibility: .visible) {
                Button("结束并保存") { finish() }
                Button("继续记录", role: .cancel) {}
            } message: {
                Text("公开水域 \(recorder.distanceMeters) 米 · \(SwimFormat.duration(recorder.elapsedSeconds))")
            }
            .confirmationDialog("有效轨迹不足 50 米", isPresented: $showTooShortDialog, titleVisibility: .visible) {
                Button("放弃并关闭", role: .destructive) { discard() }
                Button("继续记录", role: .cancel) {}
            }
            .confirmationDialog("放弃本次记录？", isPresented: $showDiscardDialog, titleVisibility: .visible) {
                Button("放弃记录", role: .destructive) { discard() }
                Button("继续记录", role: .cancel) {}
            }
            .onChange(of: recorder.route.count) { _, _ in
                followRoute()
            }
            .onChange(of: recorder.locationUpdateCount) { _, _ in
                handleLocationUpdate()
            }
            .onDisappear {
                recorder.cancel()
            }
            .onAppear {
                recorder.previewLocation()
                guard DebugLaunch.autoStartsOpenWaterRecording, !didAutoStart else { return }
                didAutoStart = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                    if recorder.phase == .idle { recorder.start() }
                }
            }
        }
    }

    // MARK: - 地图

    /// 地图 + 起/终牌覆盖层：Annotation 内容收不到拖动手势，端点牌改画在覆盖层上，
    /// 位置按 onMapCameraChange 的可见矩形投影（同 InteractiveRouteMap）
    private var map: some View {
        GeometryReader { geo in
            ZStack {
                Map(position: $camera, interactionModes: [.pan, .zoom]) {
                    UserAnnotation()
                    if recorder.route.count > 1 {
                        MapPolyline(coordinates: recorder.route.map(\.coordinate))
                            .stroke(Theme.accent, style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
                    }
                }
                .mapStyle(.standard(elevation: .flat, pointsOfInterest: .excludingAll))
                .onMapCameraChange(frequency: .continuous) { context in
                    visibleRect = context.rect
                }

                // 起点偏左上、终点偏右下：闭环轨迹两点重合也不互相遮挡
                if let startPoint = projectedPoint(recorder.route.first?.coordinate, in: geo.size) {
                    DraggableRoutePin(text: "起", color: Theme.accent, title: "起点") { drop in
                        // 落点是牌子中心，锚点在牌子右下 11pt，松手后牌子才不跳
                        let anchor = CGPoint(x: drop.x + 11, y: drop.y + 11)
                        if let coordinate = mapCoordinate(anchor, in: geo.size) {
                            recorder.moveStart(to: coordinate)
                        }
                    }
                    .position(x: startPoint.x - 11, y: startPoint.y - 11)
                }
                if recorder.route.count > 1,
                   let endPoint = projectedPoint(recorder.route.last?.coordinate, in: geo.size) {
                    DraggableRoutePin(text: "终", color: Theme.exerciseGreen, title: "终点") { drop in
                        let anchor = CGPoint(x: drop.x - 11, y: drop.y - 11)
                        if let coordinate = mapCoordinate(anchor, in: geo.size) {
                            recorder.moveEnd(to: coordinate)
                        }
                    }
                    .position(x: endPoint.x + 11, y: endPoint.y + 11)
                }
            }
            .coordinateSpace(.named("recordMap"))
        }
        .ignoresSafeArea(edges: .bottom)
    }

    private func projectedPoint(_ coordinate: CLLocationCoordinate2D?, in size: CGSize) -> CGPoint? {
        guard let coordinate, let rect = visibleRect, rect.size.width > 0, rect.size.height > 0 else { return nil }
        return MapProjection.viewPoint(for: coordinate, in: rect, size: size)
    }

    private func mapCoordinate(_ point: CGPoint, in size: CGSize) -> CLLocationCoordinate2D? {
        guard let rect = visibleRect, rect.size.width > 0, size.width > 0, size.height > 0 else { return nil }
        return MapProjection.coordinate(for: point, in: rect, size: size)
    }

    private var locateButton: some View {
        Button {
            locateUser()
        } label: {
            Image(systemName: "location.fill")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.accent)
                .frame(width: 40, height: 40)
                .background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().strokeBorder(.white.opacity(0.12), lineWidth: 0.5))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("回到当前位置")
    }

    /// 轨迹变长时让相机跟住整个包围盒；手动定位跟随时不抢
    private func followRoute() {
        guard !followsUser,
              recorder.route.count > 1,
              let box = RouteCalculator.boundingBox(of: recorder.route) else { return }
        let region = MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: box.centerLat, longitude: box.centerLon),
            span: MKCoordinateSpan(
                latitudeDelta: max(box.latDelta * 1.8, 0.002),
                longitudeDelta: max(box.lonDelta * 1.8, 0.002)
            )
        )
        if reduceMotion {
            camera = .region(region)
        } else {
            withAnimation(.easeInOut(duration: 0.4)) {
                camera = .region(region)
            }
        }
    }

    /// 定位更新：待机时首次定位自动居中；跟随模式下持续跟住当前位置
    private func handleLocationUpdate() {
        guard let coordinate = recorder.currentCoordinate else { return }
        if followsUser {
            if camera.positionedByUser {
                // 用户自己拖了地图，就别再拉回当前位置
                followsUser = false
            } else {
                centerCamera(on: coordinate)
            }
            return
        }
        if !isActive, !didInitialCenter {
            didInitialCenter = true
            if !camera.positionedByUser { centerCamera(on: coordinate) }
        }
    }

    private func centerCamera(on coordinate: CLLocationCoordinate2D) {
        let region = MKCoordinateRegion(center: coordinate, span: Self.locateSpan)
        if reduceMotion {
            camera = .region(region)
        } else {
            withAnimation(.easeInOut(duration: 0.3)) {
                camera = .region(region)
            }
        }
    }

    /// 定位按钮：重新取一次定位，把相机拉回当前位置并跟随
    private func locateUser() {
        UISelectionFeedbackGenerator().selectionChanged()
        followsUser = true
        if recorder.phase == .idle { recorder.previewLocation() }
        if let coordinate = recorder.currentCoordinate {
            centerCamera(on: coordinate)
        }
    }

    // MARK: - 底部面板

    @ViewBuilder
    private var controlPanel: some View {
        VStack(spacing: 14) {
            if isActive {
                activePanel
            } else {
                idlePanel
            }
        }
        .padding(16)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private var idlePanel: some View {
        VStack(spacing: 14) {
            if recorder.phase == .denied {
                Label("需要定位权限才能记录轨迹", systemImage: "location.slash")
                    .font(.subheadline.weight(.semibold))
                Button {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                } label: {
                    Text("去设置")
                        .font(.headline)
                        .foregroundStyle(Theme.onAccent)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
            } else {
                HStack {
                    Text("泳姿")
                        .foregroundStyle(.secondary)
                    Spacer()
                    Picker("泳姿", selection: $stroke) {
                        ForEach(SwimStroke.pickerCases) { style in
                            Text(style.displayName).tag(style)
                        }
                    }
                    .pickerStyle(.menu)
                    .tint(Theme.accent)
                }
                Button {
                    recorder.start()
                } label: {
                    Label("开始记录", systemImage: "figure.open.water.swim")
                        .font(.headline)
                        .foregroundStyle(Theme.onAccent)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
            }
        }
    }

    private var activePanel: some View {
        VStack(spacing: 16) {
            HStack(spacing: 0) {
                metric(title: "距离", value: "\(recorder.distanceMeters)", unit: "米")
                metricDivider
                metric(title: "用时", value: SwimFormat.duration(recorder.elapsedSeconds), unit: nil)
                metricDivider
                metric(title: "配速", value: paceText, unit: "/100米")
            }
            HStack(spacing: 48) {
                roundButton(
                    title: recorder.phase == .paused ? "继续" : "暂停",
                    icon: recorder.phase == .paused ? "play.fill" : "pause.fill",
                    color: Theme.accent
                ) {
                    UISelectionFeedbackGenerator().selectionChanged()
                    if recorder.phase == .paused {
                        recorder.resume()
                    } else {
                        recorder.pause()
                    }
                }
                roundButton(title: "结束", icon: "stop.fill", color: Theme.movePink) {
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    if recorder.distanceMeters < 50 {
                        showTooShortDialog = true
                    } else {
                        showFinishDialog = true
                    }
                }
            }
        }
    }

    private var paceText: String {
        guard recorder.distanceMeters >= 50, recorder.elapsedSeconds > 0 else { return "—" }
        let per100 = recorder.elapsedSeconds / (Double(recorder.distanceMeters) / 100)
        return SwimFormat.pace(per100)
    }

    private func metric(title: String, value: String, unit: String?) -> some View {
        VStack(spacing: 2) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(value)
                    .font(.metric(26))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                if let unit {
                    Text(unit)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var metricDivider: some View {
        Rectangle()
            .fill(Color.primary.opacity(0.12))
            .frame(width: 1, height: 36)
    }

    private func roundButton(title: String, icon: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.title2.weight(.bold))
                    .foregroundStyle(color)
                    .frame(width: 62, height: 62)
                    .background(color.opacity(0.22), in: Circle())
                    .overlay(Circle().strokeBorder(color.opacity(0.35), lineWidth: 1))
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(color)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }

    // MARK: - 保存 / 放弃

    private func finish() {
        let result = recorder.stop()
        let startedAt = recorder.startedAt ?? Date()
        let workout = SwimWorkout(
            date: startedAt,
            distanceMeters: result.distanceMeters,
            durationSeconds: result.durationSeconds.rounded(),
            poolLengthMeters: 0,
            stroke: stroke,
            splits: [],
            isOpenWater: true,
            route: result.route
        )
        context.insert(workout)
        try? context.save()
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        dismiss()
        attachWeather(to: workout, route: result.route, startedAt: startedAt, durationSeconds: result.durationSeconds)
    }

    /// 训练已保存，异步补当时当地气温 / 海表温度，取到再写回；失败静默
    private func attachWeather(to workout: SwimWorkout, route: [SwimRoutePoint], startedAt: Date, durationSeconds: Double) {
        guard let spot = WeatherClient.spot(route: route, startedAt: startedAt, durationSeconds: durationSeconds) else { return }
        let modelContext = context
        Task { @MainActor in
            let snapshot = await WeatherClient.fetch(spot)
            guard snapshot.airTemperatureCelsius != nil || snapshot.waterTemperatureCelsius != nil else { return }
            if let air = snapshot.airTemperatureCelsius { workout.airTemperatureCelsius = air }
            if let water = snapshot.waterTemperatureCelsius { workout.waterTemperatureCelsius = water }
            try? modelContext.save()
        }
    }

    private func discard() {
        recorder.cancel()
        dismiss()
    }
}

/// 可拖动的起 / 终标记：拖动中标记跟手，松手才把落点（recordMap 空间）交回
private struct DraggableRoutePin: View {
    let text: String
    let color: Color
    let title: String
    let onDrop: (CGPoint) -> Void

    @State private var isDragging = false
    @State private var dragOffset: CGSize = .zero

    var body: some View {
        RoutePinLabel(text: text, color: color)
            .scaleEffect(isDragging ? 1.25 : 1)
            .animation(.spring(duration: 0.2), value: isDragging)
            .offset(dragOffset)
            .contentShape(Circle().inset(by: -11))
            .gesture(
                DragGesture(minimumDistance: 2, coordinateSpace: .named("recordMap"))
                    .onChanged { value in
                        if !isDragging {
                            isDragging = true
                            UISelectionFeedbackGenerator().selectionChanged()
                        }
                        dragOffset = value.translation
                    }
                    .onEnded { value in
                        isDragging = false
                        dragOffset = .zero
                        onDrop(value.location)
                    }
            )
            .accessibilityLabel(title)
            .accessibilityHint("拖动调整位置")
    }
}
