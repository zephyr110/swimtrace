import SwiftUI
import MapKit

/// 某一周期的横渡换算（横渡卡的数据单位）
struct PeriodCrossing: Identifiable {
    let period: GoalPeriod
    let meters: Int
    let crossing: StraitCrossing

    var id: String { period.id }
}

/// 摘要页「横渡海峡」卡：夜海地图做底，大号里程 + 「相当于横渡 XX N 次」
struct StraitCardView: View {
    /// 有横渡换算的周期，按周、月、年排序
    let crossings: [PeriodCrossing]
    @State private var selection: GoalPeriod = DebugLaunch.straitPeriod ?? .year
    @State private var expanded: PeriodCrossing?
    @State private var didAutoExpand = false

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
                HStack(alignment: .center) {
                    periodSwitch(current: item.period)
                    Spacer(minLength: 8)
                    ExpandMapButton { expanded = item }
                }
                Spacer(minLength: 0)
                hero(item)
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 14)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(height: 176)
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

    /// 本周 / 本月 / 今年：纯文字分段（对齐健身 App 的范围选择器）；未达最小海峡宽度的周期置灰不可选
    private func periodSwitch(current: GoalPeriod) -> some View {
        HStack(spacing: 16) {
            ForEach(GoalPeriod.allCases) { period in
                let available = crossings.contains { $0.period == period }
                Button {
                    selection = period
                } label: {
                    Text(period.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(period == current ? Color.white : Color.white.opacity(available ? 0.55 : 0.22))
                        .padding(.vertical, 5)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!available)
                .accessibilityLabel(available ? period.title : "\(period.title)，未达最小海峡宽度")
                .accessibilityAddTraits(period == current ? .isSelected : [])
            }
        }
    }

    /// 大号里程数字打头，其下一句「相当于横渡 XX 次」
    private func hero(_ item: PeriodCrossing) -> some View {
        let strait = item.crossing.strait
        return VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(SwimFormat.meters(item.meters))
                    .font(.system(size: 34, weight: .heavy))
                    .monospacedDigit()
                    .foregroundStyle(Theme.accent)
                    .contentTransition(.numericText())
                Text("米")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(Theme.accent)
            }
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text("相当于横渡 ")
                    .foregroundStyle(.white.opacity(0.65))
                Text(strait.name)
                    .foregroundStyle(.white)
                    .fontWeight(.semibold)
                Text(" \(item.crossing.countText) 次")
                    .monospacedDigit()
                    .foregroundStyle(.white.opacity(0.65))
            }
            .font(.subheadline)
        }
        .animation(.snappy, value: item.id)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(item.period.title) \(SwimFormat.meters(item.meters)) 米，相当于横渡\(strait.name) \(item.crossing.countText) 次")
    }

    private func map(for strait: Strait) -> some View {
        GeometryReader { geo in
            let region = region(for: strait, size: geo.size)
            let points = strait.route.map { MapProjection.project($0.coordinate, in: region, size: geo.size) }
            ZStack {
                // 与公开水域地图同一套标准彩色地图样式
                Map(initialPosition: .region(region), interactionModes: [])
                    .mapStyle(.standard(elevation: .flat, pointsOfInterest: .excludingAll))
                    // initialPosition 只在首次生效，换海峡要重建地图
                    .id(strait.id)
                    // 夜海色调 + 轻虚化：地图退成安静底纹，地名标签不再和文字抢视线
                    .saturation(0.55)
                    .colorMultiply(Color(red: 0.52, green: 0.60, blue: 0.78))
                    .blur(radius: 4)
                Color.black.opacity(0.18)
                LinearGradient(
                    stops: [
                        .init(color: .black.opacity(0.85), location: 0),
                        .init(color: .black.opacity(0.45), location: 0.35),
                        .init(color: .clear, location: 0.7),
                        .init(color: .clear, location: 1)
                    ],
                    startPoint: .bottom,
                    endPoint: .top
                )
                LinearGradient(
                    colors: [.black.opacity(0.45), .clear],
                    startPoint: .top,
                    endPoint: UnitPoint(x: 0.5, y: 0.4)
                )
                RouteGlow(points: points, endpoint: .dots, lineWidth: 2)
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
