import SwiftUI
import MapKit
import UIKit

// MARK: - 地图大窗

/// 公开水域轨迹大窗：可拖动缩放的地图 + 底部指标卡，可分享
struct WorkoutRouteMapSheet: View {
    let workout: SwimWorkout

    @Environment(\.dismiss) private var dismiss
    @State private var currentRegion: MKCoordinateRegion?
    @State private var sharePayload: SharePosterPayload?
    @State private var isPreparingShare = false
    @State private var shareFailed = false

    private var initialRegion: MKCoordinateRegion {
        MapProjection.region(around: workout.route, multiplier: 1.25, minimumSpan: 0.0012)
    }

    private var pace: Double? { PaceCalculator.avgPacePer100(workout.snapshot) }

    private var timeRange: String {
        let end = workout.date.addingTimeInterval(workout.durationSeconds)
        return "\(SwimFormat.timeOfDay(workout.date))–\(SwimFormat.timeOfDay(end))"
    }

    private var dateLine: String {
        "\(SwimFormat.monthDay(workout.date)) \(SwimFormat.weekday(workout.date))"
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            InteractiveRouteMap(route: workout.route, region: initialRegion, endpoint: .pins) { region in
                currentRegion = region
            }
            .ignoresSafeArea()

            infoPanel
                .padding(.horizontal, 16)
                .padding(.bottom, 10)
        }
        .background(Theme.background)
        .overlay(alignment: .top) {
            HStack {
                SheetGlassButton(label: "关闭") { dismiss() } content: {
                    Image(systemName: "xmark")
                }
                Spacer()
                shareButton
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .sheet(item: $sharePayload) { payload in
            SharePreviewSheet(image: payload.image, accessibilityLabel: "地图分享预览")
        }
        .alert("无法生成分享图", isPresented: $shareFailed) {
            Button("好", role: .cancel) {}
        } message: {
            Text("地图快照需要网络连接，请稍后重试。")
        }
    }

    private var infoPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(dateLine) · \(workout.stroke.displayName)")
                    .font(.subheadline.weight(.semibold))
                Spacer(minLength: 8)
                Text(timeRange)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            HStack(alignment: .top, spacing: 12) {
                metricCell("距离", value: SwimFormat.meters(workout.distanceMeters), unit: "米", color: Theme.metricDistance)
                metricCell("用时", value: SwimFormat.durationLong(workout.durationSeconds), color: Theme.metricTime)
                metricCell("平均配速", value: pace.map { SwimFormat.pace($0) } ?? "—", unit: pace == nil ? nil : "/100米", color: Theme.metricPace)
            }
        }
        .padding(16)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(.white.opacity(0.08), lineWidth: 0.5)
        }
    }

    private func metricCell(_ title: String, value: String, unit: String? = nil, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            MetricValue(
                value: value,
                unit: unit,
                font: .system(size: 24, weight: .regular),
                unitFont: .system(size: 14, weight: .regular),
                unitColor: color
            )
            .foregroundStyle(color)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var shareButton: some View {
        SheetGlassButton(label: "分享地图") {
            prepareShare()
        } content: {
            if isPreparingShare {
                ProgressView().tint(.white)
            } else {
                Image(systemName: "square.and.arrow.up")
            }
        }
        .disabled(isPreparingShare)
    }

    private func prepareShare() {
        guard !isPreparingShare else { return }
        isPreparingShare = true
        let region = currentRegion ?? initialRegion
        let subtitle = "用时 \(SwimFormat.durationLong(workout.durationSeconds))"
            + (pace.map { " · 平均配速 \(SwimFormat.pace($0))/100米" } ?? "")
        Task { @MainActor in
            let image = await RouteMapShareRenderer.render(
                region: region,
                route: workout.route,
                endpoint: .pins,
                eyebrow: "公开水域 · \(workout.stroke.displayName)",
                title: SwimFormat.meters(workout.distanceMeters),
                unit: "米",
                subtitle: subtitle,
                footnote: "\(dateLine) · \(timeRange)"
            )
            isPreparingShare = false
            if let image {
                sharePayload = SharePosterPayload(image: image)
            } else {
                shareFailed = true
            }
        }
    }
}

/// 横渡海峡大窗：海峡全貌地图 + 横渡换算，可分享
struct StraitMapSheet: View {
    let item: PeriodCrossing

    @Environment(\.dismiss) private var dismiss
    @State private var currentRegion: MKCoordinateRegion?
    @State private var sharePayload: SharePosterPayload?
    @State private var isPreparingShare = false
    @State private var shareFailed = false

    private var strait: Strait { item.crossing.strait }

    private var initialRegion: MKCoordinateRegion {
        MapProjection.region(around: strait.route, multiplier: 1.25, minimumSpan: 0.002)
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            InteractiveRouteMap(route: strait.route, region: initialRegion, endpoint: .dots) { region in
                currentRegion = region
            }
            .ignoresSafeArea()

            infoPanel
                .padding(.horizontal, 16)
                .padding(.bottom, 10)
        }
        .background(Theme.background)
        .overlay(alignment: .top) {
            HStack {
                SheetGlassButton(label: "关闭") { dismiss() } content: {
                    Image(systemName: "xmark")
                }
                Spacer()
                shareButton
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .sheet(item: $sharePayload) { payload in
            SharePreviewSheet(image: payload.image, accessibilityLabel: "地图分享预览")
        }
        .alert("无法生成分享图", isPresented: $shareFailed) {
            Button("好", role: .cancel) {}
        } message: {
            Text("地图快照需要网络连接，请稍后重试。")
        }
    }

    private var infoPanel: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(strait.name)
                    .font(.title3.weight(.bold))
                Spacer(minLength: 8)
                Text("最窄处 \(strait.widthKilometersText) 公里")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(item.crossing.countText)
                    .font(.system(size: 34, weight: .heavy))
                    .monospacedDigit()
                    .foregroundStyle(Theme.accent)
                Text("次")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(Theme.accent)
                Spacer(minLength: 8)
                Text("\(item.period.title) \(SwimFormat.meters(item.meters)) 米")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        }
        .padding(16)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(.white.opacity(0.08), lineWidth: 0.5)
        }
    }

    private var shareButton: some View {
        SheetGlassButton(label: "分享地图") {
            prepareShare()
        } content: {
            if isPreparingShare {
                ProgressView().tint(.white)
            } else {
                Image(systemName: "square.and.arrow.up")
            }
        }
        .disabled(isPreparingShare)
    }

    private func prepareShare() {
        guard !isPreparingShare else { return }
        isPreparingShare = true
        let region = currentRegion ?? initialRegion
        Task { @MainActor in
            let image = await RouteMapShareRenderer.render(
                region: region,
                route: strait.route,
                endpoint: .dots,
                eyebrow: "横渡海峡",
                title: strait.name,
                unit: nil,
                subtitle: "相当于横渡 \(item.crossing.countText) 次 · 最窄处 \(strait.widthKilometersText) 公里",
                footnote: "\(item.period.title) \(SwimFormat.meters(item.meters)) 米"
            )
            isPreparingShare = false
            if let image {
                sharePayload = SharePosterPayload(image: image)
            } else {
                shareFailed = true
            }
        }
    }
}

/// 大窗顶部的玻璃圆钮（关闭 / 分享共用）
private struct SheetGlassButton<Content: View>: View {
    let label: String
    let action: () -> Void
    @ViewBuilder let content: Content

    var body: some View {
        Button(action: action) {
            content
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().strokeBorder(.white.opacity(0.12), lineWidth: 0.5))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

// MARK: - 地图分享

/// 地图分享图：地图快照铺满、发光轨迹叠在上面，顶部压暗放标题与数字
struct RouteMapSharePoster: View {
    static let size = CGSize(width: 390, height: 520)

    let snapshot: UIImage
    /// 轨迹点在快照里的坐标（snapshot.point(for:)）
    let points: [CGPoint]
    let endpoint: RouteEndpointStyle
    let eyebrow: String
    let title: String
    let unit: String?
    let subtitle: String
    let footnote: String

    var body: some View {
        ZStack(alignment: .topLeading) {
            Image(uiImage: snapshot)
                .resizable()
                .scaledToFill()
                .frame(width: Self.size.width, height: Self.size.height)
                .clipped()
                .overlay {
                    RouteGlow(points: points, endpoint: endpoint)
                }
            // 顶部压暗让白字可读；底部留给快照自带的 Apple 地图角标，不盖住
            LinearGradient(
                colors: [.black.opacity(0.78), .black.opacity(0.5), .clear],
                startPoint: .top,
                endPoint: UnitPoint(x: 0.5, y: 0.62)
            )
            VStack(alignment: .leading, spacing: 4) {
                Text(eyebrow)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.78))
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(title)
                        .font(.system(size: 40, weight: .heavy))
                        .monospacedDigit()
                    if let unit {
                        Text(unit)
                            .font(.title3.weight(.bold))
                            .foregroundStyle(.white.opacity(0.85))
                    }
                }
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.85))
                    .monospacedDigit()
                Text(footnote)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.65))
                    .monospacedDigit()
            }
            .padding(22)
        }
        .frame(width: Self.size.width, height: Self.size.height)
    }
}

/// 地图分享图渲染：SwiftUI 的 Map 不能被 ImageRenderer 画出来，
/// 得用 MKMapSnapshotter 重新出一张同取景的静态图，再把发光轨迹叠上去
@MainActor
enum RouteMapShareRenderer {
    static func render(
        region: MKCoordinateRegion,
        route: [SwimRoutePoint],
        endpoint: RouteEndpointStyle,
        eyebrow: String,
        title: String,
        unit: String?,
        subtitle: String,
        footnote: String
    ) async -> UIImage? {
        let size = RouteMapSharePoster.size
        let options = MKMapSnapshotter.Options()
        options.region = region
        options.size = size
        options.scale = 3
        options.pointOfInterestFilter = .excludingAll
        options.traitCollection = UITraitCollection(userInterfaceStyle: .dark)
        guard let snapshot = try? await MKMapSnapshotter(options: options).start() else { return nil }
        let poster = RouteMapSharePoster(
            snapshot: snapshot.image,
            points: route.map { snapshot.point(for: $0.coordinate) },
            endpoint: endpoint,
            eyebrow: eyebrow,
            title: title,
            unit: unit,
            subtitle: subtitle,
            footnote: footnote
        )
        .environment(\.colorScheme, .dark)
        .fontDesign(.monospaced)  // ImageRenderer 离屏渲染不继承界面的等宽字体
        let renderer = ImageRenderer(content: poster)
        renderer.scale = 3
        renderer.proposedSize = ProposedViewSize(size)
        return renderer.uiImage
    }
}
