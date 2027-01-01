import SwiftUI
import MapKit
import UIKit

/// 泳池训练的游泳馆定位卡片：静态取景地图 + 场馆名与地址，轻触在系统地图中打开
struct PoolVenueCard: View {
    let venue: PoolVenue

    private var region: MKCoordinateRegion {
        MKCoordinateRegion(center: venue.coordinate, latitudinalMeters: 700, longitudinalMeters: 700)
    }

    var body: some View {
        Button {
            openInMaps()
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                map
                infoRow
            }
            .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(addressLabel)
        .accessibilityHint("在系统地图中打开")
        .cardStyle()
    }

    private var addressLabel: String {
        venue.address.isEmpty ? venue.name : "\(venue.name)，\(venue.address)"
    }

    private var map: some View {
        Map(initialPosition: .region(region), interactionModes: []) {
            Annotation("", coordinate: venue.coordinate) {
                PoolVenuePin()
            }
        }
        .mapStyle(.standard(elevation: .flat, pointsOfInterest: .excludingAll))
        .frame(height: 150)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .allowsHitTesting(false)
    }

    private var infoRow: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(venue.name)
                    .font(.headline)
                    .foregroundStyle(.primary)
                if !venue.address.isEmpty {
                    Text(venue.address)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
            }
            Spacer(minLength: 8)
            Image(systemName: "arrow.up.right.square")
                .font(.body.weight(.semibold))
                .foregroundStyle(Theme.accent)
        }
    }

    private func openInMaps() {
        if #available(iOS 26.0, *) {
            let item = MKMapItem(
                location: CLLocation(latitude: venue.latitude, longitude: venue.longitude),
                address: nil
            )
            item.name = venue.name
            item.openInMaps()
        } else if let url = mapsURL {
            // iOS 18–25：旧的 MKMapItem(placemark:) 构造在 26 起已弃用，走链接打开
            UIApplication.shared.open(url)
        }
    }

    private var mapsURL: URL? {
        var components = URLComponents(string: "https://maps.apple.com/")
        components?.queryItems = [
            URLQueryItem(name: "ll", value: "\(venue.latitude),\(venue.longitude)"),
            URLQueryItem(name: "q", value: venue.name)
        ]
        return components?.url
    }
}

/// 游泳馆卡片的定位标：泳池蓝紫渐变的圆徽 + 白色描边，和详情头部徽标同一套色
struct PoolVenuePin: View {
    var body: some View {
        ZStack {
            Circle()
                .fill(
                    LinearGradient(
                        colors: [Theme.metricDistance, Theme.metricPool],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            Image(systemName: "figure.pool.swim")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(.white)
        }
        .frame(width: 34, height: 34)
        .overlay(Circle().strokeBorder(.white.opacity(0.9), lineWidth: 2))
        .shadow(color: .black.opacity(0.45), radius: 5, y: 2)
        .accessibilityHidden(true)
    }
}
