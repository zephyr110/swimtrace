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
            LinearGradient(
                stops: [
                    .init(color: .black.opacity(0), location: 0.25),
                    .init(color: .black.opacity(0.86), location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .center, spacing: 8) {
                    periodSwitch(current: item.period)
                    Spacer(minLength: 0)
                    metersChip(meters: item.meters)
                }
                Spacer(minLength: 0)
                caption(item)
            }
            .padding(14)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(height: 172)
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

    private func metersChip(meters: Int) -> some View {
        Text("\(SwimFormat.meters(meters)) 米")
            .font(.caption.weight(.semibold))
            .monospacedDigit()
            .foregroundStyle(.primary.opacity(0.85))
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(.ultraThinMaterial, in: Capsule())
            .accessibilityHidden(true)
    }

    private func caption(_ item: PeriodCrossing) -> some View {
        let strait = item.crossing.strait
        return VStack(alignment: .leading, spacing: 2) {
            Text("相当于横渡")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white.opacity(0.72))
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(strait.name)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.white)
                Text("\(item.crossing.countText) 次")
                    .font(.title3.weight(.heavy))
                    .monospacedDigit()
                    .foregroundStyle(Theme.accent)
            }
            Text("海峡最窄处约 \(strait.widthKilometersText) 公里")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.6))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(item.period.title) \(SwimFormat.meters(item.meters)) 米，相当于横渡\(strait.name) \(item.crossing.countText) 次，海峡最窄处约 \(strait.widthKilometersText) 公里")
    }

    private func map(for strait: Strait) -> some View {
        Map(initialPosition: .region(region(for: strait)), interactionModes: []) {
            MapPolyline(coordinates: strait.route.map(\.coordinate))
                .stroke(Theme.accent, style: StrokeStyle(lineWidth: 3.5, lineCap: .round, lineJoin: .round))
        }
        .mapStyle(.standard(elevation: .flat, pointsOfInterest: .excludingAll))
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        // initialPosition 只在首次生效，换海峡要重建地图
        .id(strait.id)
    }

    /// 取景略偏南，让横渡线落在卡片上半部、不被文字压住
    private func region(for strait: Strait) -> MKCoordinateRegion {
        guard let box = RouteCalculator.boundingBox(of: strait.route) else {
            return MKCoordinateRegion(
                center: CLLocationCoordinate2D(latitude: 0, longitude: 0),
                span: MKCoordinateSpan(latitudeDelta: 0.02, longitudeDelta: 0.02)
            )
        }
        let latDelta = max(box.latDelta * 2.0, 0.002)
        let lonDelta = max(box.lonDelta * 2.0, 0.002)
        return MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: box.centerLat - latDelta * 0.12, longitude: box.centerLon),
            span: MKCoordinateSpan(latitudeDelta: latDelta, longitudeDelta: lonDelta)
        )
    }
}
