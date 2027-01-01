import SwiftUI
import SwiftData
import UIKit

// MARK: - 渲染器

/// 把训练渲染成与屏幕同尺寸的全屏分享海报
enum SharePosterRenderer {
    @MainActor
    private static var screen: (size: CGSize, scale: CGFloat) {
        if let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first {
            return (scene.screen.bounds.size, scene.screen.scale)
        }
        return (CGSize(width: 393, height: 852), 3)
    }

    @MainActor
    static func render(workout: SwimWorkout, freshBests: [PersonalBest]) -> UIImage? {
        let (size, scale) = screen
        let poster = WorkoutSharePoster(workout: workout, freshBests: freshBests)
            .frame(width: size.width, height: size.height)
            .environment(\.colorScheme, .dark)
        let renderer = ImageRenderer(content: poster)
        renderer.scale = scale
        renderer.proposedSize = ProposedViewSize(size)
        return renderer.uiImage
    }
}

// MARK: - 海报

/// 海报固定深色，不随系统动态色解析（ImageRenderer 离屏渲染更稳定）
private enum PosterPalette {
    static let background = Color.black
    static let card = Color(red: 28 / 255, green: 28 / 255, blue: 30 / 255)
}

struct WorkoutSharePoster: View {
    let workout: SwimWorkout
    let freshBests: [PersonalBest]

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

    var body: some View {
        VStack(spacing: 14) {
            headerCard
            statsGrid
            if workout.isOpenWater, !workout.route.isEmpty {
                routeCard
            }
            if !workout.splits.isEmpty {
                splitsCard
            }
            Spacer(minLength: 0)
            footer
        }
        .padding(.horizontal, 20)
        .padding(.top, 28)
        .padding(.bottom, 22)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(PosterPalette.background)
    }

    private var headerCard: some View {
        VStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(strokeColor.opacity(0.22))
                    .frame(width: 60, height: 60)
                Image(systemName: workout.isOpenWater ? "figure.open.water.swim" : "figure.pool.swim")
                    .font(.system(size: 25, weight: .semibold))
                    .foregroundStyle(strokeColor)
            }
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(SwimFormat.meters(workout.distanceMeters))
                    .font(.metric(44))
                Text("米")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(.secondary)
            }
            Text("\(SwimFormat.fullDate(workout.date)) \(SwimFormat.weekday(workout.date))")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if !freshBests.isEmpty {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Image(systemName: "trophy.fill")
                        .font(.caption)
                    Text("刷新个人最速：\(freshBests.map { "\($0.distanceMeters) 米" }.joined(separator: " · "))")
                        .font(.caption.weight(.semibold))
                }
                .foregroundStyle(Theme.accent)
                .padding(.horizontal, 8)
            }
        }
        .frame(maxWidth: .infinity)
        .posterCard()
    }

    private var statsGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            posterStat("用时", SwimFormat.duration(workout.durationSeconds))
            posterStat(
                "平均配速",
                PaceCalculator.avgPacePer100(workout.snapshot).map { "\(SwimFormat.pace($0))/100米" } ?? "—"
            )
            posterStat("泳姿", workout.strokeSummary)
            posterStat(
                workout.isOpenWater ? "类型" : "泳池长度",
                workout.isOpenWater ? "公开水域" : "\(workout.poolLengthMeters) 米"
            )
        }
    }

    private func posterStat(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title3.weight(.bold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(PosterPalette.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    // MARK: - 公开水域轨迹

    private var routeCard: some View {
        // 离线海报用不了 MapKit，只画轨迹本身的形状
        Canvas { context, size in
            let points = Self.normalizedTrace(workout.route, in: size)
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
        .frame(height: 200)
        .posterCard()
    }

    /// 经纬度按等距投影归一化进画布（北朝上、保持长宽比）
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

    private var splitsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("每 \(splitGranularity) 米分段")
                    .font(.title3.weight(.bold))
                Spacer()
                if let average = averageSplitSeconds, splitBlocks.count > 1 {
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
            SplitsBarChart(splits: splitBlocks, granularity: splitGranularity)
                .frame(height: 180)
        }
        .posterCard()
    }

    private var footer: some View {
        HStack(spacing: 6) {
            Image(systemName: "figure.pool.swim")
            Text("泳迹 SwimTrace")
        }
        .font(.footnote.weight(.semibold))
        .foregroundStyle(.tertiary)
        .padding(.top, 2)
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
