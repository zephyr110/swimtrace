import SwiftUI
import MapKit

/// 成就页的横渡海峡面板：已解锁的海峡用暗灰海图缩略卡展示，未解锁的给出里程进度
struct StraitUnlockSection: View {
    let unlocks: [StraitUnlock]

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8, alignment: .top), count: 2)

    var body: some View {
        let unlockedCount = unlocks.filter(\.isUnlocked).count
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("横渡海峡")
                    .font(.title3.weight(.bold))
                Spacer(minLength: 8)
                Text("已解锁 \(unlockedCount) / \(unlocks.count)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            .padding(.horizontal, 4)
            VStack(alignment: .trailing, spacing: 6) {
                LazyVGrid(columns: columns, spacing: 8) {
                    ForEach(unlocks) { unlock in
                        StraitUnlockCell(unlock: unlock)
                    }
                }
                if unlockedCount > 0 {
                    BasemapCredit()
                }
            }
            .cardStyle()
        }
    }
}

/// 单座海峡：已解锁 = 暗灰海图 + 发光横渡线，底部压暗托名称与解锁日期；未解锁 = 锁 + 累计进度
private struct StraitUnlockCell: View {
    let unlock: StraitUnlock

    private var strait: Strait { unlock.strait }

    private static let height: CGFloat = 112
    private static let cornerRadius: CGFloat = 16

    var body: some View {
        Group {
            if let date = unlock.unlockedDate {
                unlockedMap(date)
            } else {
                lockedPlaceholder
            }
        }
        .frame(height: Self.height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private func unlockedMap(_ date: Date) -> some View {
        GeometryReader { geo in
            let region = Self.region(for: strait, size: geo.size)
            let points = strait.route.map { MapProjection.project($0.coordinate, in: region, size: geo.size) }
            ZStack {
                StraitBasemap(region: region)
                    // 换海峡要重建地图（region 只在首次布局时生效）
                    .id(strait.id)
                RouteGlow(points: points, endpoint: .dots, lineWidth: 2)
            }
            // 地图比卡片放大一圈：MKMapView 的法律信息角标随放大溢出裁剪区
            .scaleEffect(Self.overscale)
            .compositingGroup()
        }
        .overlay(alignment: .bottom) {
            // 底沿接近实黑：既托住文字，也遮掉窄卡裁不干净的 MapKit 法律信息角标
            LinearGradient(
                stops: [
                    .init(color: .black.opacity(0), location: 0),
                    .init(color: .black.opacity(0.6), location: 0.5),
                    .init(color: .black.opacity(0.94), location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 64)
        }
        .overlay(alignment: .bottomLeading) {
            VStack(alignment: .leading, spacing: 1) {
                Text(strait.name)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text("最窄处 \(strait.widthKilometersText) 公里 · \(SwimFormat.shortMonthDay(date)) 解锁")
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.7))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .padding(.horizontal, 10)
            .padding(.bottom, 8)
        }
        .clipShape(RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous))
        .overlay {
            // 与横渡卡同款上亮下暗的玻璃切边
            RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [.white.opacity(0.18), .white.opacity(0.04)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 0.5
                )
        }
    }

    private var lockedPlaceholder: some View {
        ZStack {
            RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous)
                .fill(Color.white.opacity(0.05))
            VStack(spacing: 4) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.tertiaryLabel)
                Text(strait.name)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text("\(SwimFormat.meters(unlock.totalMeters)) / \(SwimFormat.meters(strait.widthMeters)) 米")
                    .font(.caption2)
                    .foregroundStyle(Theme.tertiaryLabel)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Capsule()
                    .fill(Color.white.opacity(0.08))
                    .frame(width: 64, height: 3)
                    .overlay(alignment: .leading) {
                        Capsule()
                            .fill(Color.white.opacity(0.35))
                            .frame(width: 64 * progress)
                    }
                    .padding(.top, 3)
            }
            .padding(.horizontal, 8)
        }
        .overlay {
            RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous)
                .strokeBorder(Theme.hairline, lineWidth: 0.5)
        }
    }

    /// 离解锁还差多少（封顶 1）
    private var progress: Double {
        min(max(Double(unlock.totalMeters) / Double(strait.widthMeters), 0), 1)
    }

    private var accessibilityText: String {
        if let date = unlock.unlockedDate {
            return "\(strait.name)，最窄处 \(strait.widthKilometersText) 公里，\(SwimFormat.fullDate(date)) 解锁"
        }
        return "\(strait.name)，未解锁，已累计 \(unlock.totalMeters) 米，需要 \(strait.widthMeters) 米"
    }

    /// 底图比卡片放大一圈（同横渡卡），裁掉 MapKit 四角的法律信息角标
    private static let overscale = StraitCardView.overscale

    /// 取景：横渡线水平居中、中心上移 8% 高度避开底部文字，四周留白约 1.2 倍
    private static func region(for strait: Strait, size: CGSize) -> MKCoordinateRegion {
        guard let box = RouteCalculator.boundingBox(of: strait.route), size.width > 0, size.height > 0 else {
            return MKCoordinateRegion(
                center: CLLocationCoordinate2D(latitude: 0, longitude: 0),
                span: MKCoordinateSpan(latitudeDelta: 0.02, longitudeDelta: 0.02)
            )
        }
        let latDelta = max(box.latDelta * 2.2, 0.002)
        let lonDelta = max(box.lonDelta * 2.2, 0.002)
        let ySpan = MapProjection.mercatorY(box.centerLat + latDelta / 2) - MapProjection.mercatorY(box.centerLat - latDelta / 2)
        let scale = min(size.width / lonDelta, size.height / ySpan)
        let centerY = MapProjection.mercatorY(box.centerLat) - size.height * 0.08 / scale
        let centerLat = asin(tanh(centerY * .pi / 180)) * 180 / .pi
        // 乘上 overscale 让放大后的可见取景与放大前一致
        return MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: centerLat, longitude: box.centerLon),
            span: MKCoordinateSpan(latitudeDelta: latDelta * overscale, longitudeDelta: lonDelta * overscale)
        )
    }
}
