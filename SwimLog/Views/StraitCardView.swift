import SwiftUI
import MapKit

/// 某一周期的横渡换算（横渡卡的数据单位）
struct PeriodCrossing: Identifiable {
    let period: GoalPeriod
    let meters: Int
    let crossing: StraitCrossing

    var id: String { period.id }
}

/// 摘要页「横渡海峡」卡：真实海峡地图做背景，顶部在本周 / 本月 / 今年之间切换
struct StraitCardView: View {
    /// 有横渡换算的周期，按周、月、年排序
    let crossings: [PeriodCrossing]
    @State private var selection: GoalPeriod = DebugLaunch.straitPeriod ?? .year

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
        }
    }

    private func card(_ item: PeriodCrossing) -> some View {
        ZStack {
            map(for: item.crossing.strait)
            VStack(alignment: .leading, spacing: 0) {
                periodSwitch(current: item.period)
                Spacer(minLength: 0)
                hero(item)
            }
            .padding(14)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(height: 176)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(Theme.hairline, lineWidth: 0.5)
        }
    }

    /// 本周 / 本月 / 今年三段切换；未达最小海峡宽度的周期置灰不可选
    private func periodSwitch(current: GoalPeriod) -> some View {
        HStack(spacing: 0) {
            ForEach(GoalPeriod.allCases) { period in
                let available = crossings.contains { $0.period == period }
                Button {
                    selection = period
                } label: {
                    Text(period.title)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(period == current ? Theme.onAccent : .white.opacity(available ? 0.9 : 0.35))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background {
                            if period == current {
                                Capsule().fill(Theme.accent)
                            }
                        }
                }
                .buttonStyle(.plain)
                .disabled(!available)
                .accessibilityLabel(available ? period.title : "\(period.title)，未达最小海峡宽度")
                .accessibilityAddTraits(period == current ? .isSelected : [])
            }
        }
        .padding(2)
        .background(.ultraThinMaterial, in: Capsule())
    }

    /// 大号里程数字打头，其下一句「相当于横渡 XX 次」
    private func hero(_ item: PeriodCrossing) -> some View {
        let strait = item.crossing.strait
        return VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(SwimFormat.meters(item.meters))
                    .font(.system(size: 34, weight: .heavy))
                    .monospacedDigit()
                    .foregroundStyle(Theme.accent)
                Text("米")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(Theme.accent)
            }
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text("相当于横渡 ")
                    .foregroundStyle(.white.opacity(0.7))
                Text(strait.name)
                    .foregroundStyle(.white)
                    .fontWeight(.semibold)
                Text(" \(item.crossing.countText) 次")
                    .monospacedDigit()
                    .foregroundStyle(.white.opacity(0.7))
            }
            .font(.subheadline)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(item.period.title) \(SwimFormat.meters(item.meters)) 米，相当于横渡\(strait.name) \(item.crossing.countText) 次")
    }

    private func map(for strait: Strait) -> some View {
        GeometryReader { geo in
            let region = region(for: strait, size: geo.size)
            ZStack {
                // 路线在 SwiftUI 层画：Map 自身要去饱和，polyline 放里面会一起变灰
                Map(initialPosition: .region(region), interactionModes: [])
                    .mapStyle(.standard(elevation: .flat, emphasis: .muted, pointsOfInterest: .excludingAll))
                    .saturation(0)
                    // 压平到哑光深灰带：海面 ~43、陆地 ~51、道路 / 地名 ~56-70（对齐参考图 base 43–51）
                    .contrast(0.285)
                    .brightness(-0.22)
                    // initialPosition 只在首次生效，换海峡要重建地图
                    .id(strait.id)

                routeOverlay(strait.route, in: region, size: geo.size)
            }
            // 地图四角的标签与「法律信息 / 高德地图」角标随放大溢出裁剪区
            .scaleEffect(Self.overscale)
            .compositingGroup()
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// 地图比卡片放大一圈，让 Map 视图四角的角标（法律信息、高德地图）被裁剪掉
    private static let overscale: CGFloat = 1.4

    @ViewBuilder
    private func routeOverlay(_ route: [SwimRoutePoint], in region: MKCoordinateRegion, size: CGSize) -> some View {
        let points = route.map { project($0.coordinate, in: region, size: size) }
        if points.count >= 2, let first = points.first, let last = points.last {
            let path = routePath(points)
            ZStack {
                path.stroke(Theme.accent.opacity(0.35), style: StrokeStyle(lineWidth: 10, lineCap: .round, lineJoin: .round))
                    .blur(radius: 6)
                path.stroke(Theme.accent.opacity(0.55), style: StrokeStyle(lineWidth: 4.5, lineCap: .round, lineJoin: .round))
                    .blur(radius: 2)
                path.stroke(Theme.accent, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                endpointDot.position(first)
                endpointDot.position(last)
            }
        }
    }

    private func routePath(_ points: [CGPoint]) -> Path {
        var path = Path()
        path.move(to: points[0])
        for point in points.dropFirst() { path.addLine(to: point) }
        return path
    }

    /// Web Mercator 投影到卡片坐标：与 MapKit 取景一致（区域完整放入，短边适配居中）
    private func project(_ coordinate: CLLocationCoordinate2D, in region: MKCoordinateRegion, size: CGSize) -> CGPoint {
        let ySpan = mercatorY(region.center.latitude + region.span.latitudeDelta / 2)
            - mercatorY(region.center.latitude - region.span.latitudeDelta / 2)
        let scale = min(size.width / region.span.longitudeDelta, size.height / ySpan)
        return CGPoint(
            x: size.width / 2 + (coordinate.longitude - region.center.longitude) * scale,
            y: size.height / 2 - (mercatorY(coordinate.latitude) - mercatorY(region.center.latitude)) * scale
        )
    }

    private func mercatorY(_ latitude: Double) -> Double {
        log(tan(.pi / 4 + latitude * .pi / 360)) * 180 / .pi
    }

    private var endpointDot: some View {
        Circle()
            .fill(Theme.accent)
            .frame(width: 9, height: 9)
            .overlay {
                Circle().stroke(.white.opacity(0.85), lineWidth: 1.5)
            }
            .shadow(color: Theme.accent.opacity(0.9), radius: 4)
    }

    /// 取景：横渡线包围盒中心落在卡片宽 78% 处（右侧空区中心）、高度居中
    private func region(for strait: Strait, size: CGSize) -> MKCoordinateRegion {
        guard let box = RouteCalculator.boundingBox(of: strait.route), size.width > 0, size.height > 0 else {
            return MKCoordinateRegion(
                center: CLLocationCoordinate2D(latitude: 0, longitude: 0),
                span: MKCoordinateSpan(latitudeDelta: 0.02, longitudeDelta: 0.02)
            )
        }
        let latDelta = max(box.latDelta * 4.0, 0.002)
        let lonDelta = max(box.lonDelta * 4.0, 0.002)
        let ySpan = mercatorY(box.centerLat + latDelta / 2) - mercatorY(box.centerLat - latDelta / 2)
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
