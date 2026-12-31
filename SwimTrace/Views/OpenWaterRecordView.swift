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
    @State private var camera: MapCameraPosition = .userLocation(fallback: .region(Self.fallbackRegion))
    @State private var stroke: SwimStroke = .freestyle
    @State private var showFinishDialog = false
    @State private var showTooShortDialog = false
    @State private var showDiscardDialog = false
    @State private var didAutoStart = false

    /// 定位不可用时的兜底取景（西湖）
    private static let fallbackRegion = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 30.246, longitude: 120.144),
        span: MKCoordinateSpan(latitudeDelta: 0.03, longitudeDelta: 0.03)
    )

    private var isActive: Bool {
        recorder.phase == .recording || recorder.phase == .paused
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                map
                controlPanel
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
            .onDisappear {
                recorder.cancel()
            }
            .onAppear {
                guard DebugLaunch.autoStartsOpenWaterRecording, !didAutoStart else { return }
                didAutoStart = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                    if recorder.phase == .idle { recorder.start() }
                }
            }
        }
    }

    // MARK: - 地图

    private var map: some View {
        Map(position: $camera) {
            UserAnnotation()
            if recorder.route.count > 1 {
                MapPolyline(coordinates: recorder.route.map(\.coordinate))
                    .stroke(Theme.accent, style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
            }
            if let start = recorder.route.first {
                Annotation("", coordinate: start.coordinate, anchor: .bottomTrailing) {
                    RoutePinLabel(text: "起", color: Theme.accent)
                        .accessibilityLabel("起点")
                }
            }
            if recorder.route.count > 1, let end = recorder.route.last {
                Annotation("", coordinate: end.coordinate, anchor: .topLeading) {
                    RoutePinLabel(text: "终", color: Theme.exerciseGreen)
                        .accessibilityLabel("终点")
                }
            }
        }
        .mapStyle(.standard(elevation: .flat, pointsOfInterest: .excludingAll))
        .ignoresSafeArea(edges: .bottom)
    }

    /// 轨迹变长时让相机跟住整个包围盒
    private func followRoute() {
        guard recorder.route.count > 1,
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
