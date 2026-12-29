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
    }
}

/// 训练详情里的轨迹地图：按轨迹包围盒取景，标出起终点
struct RouteMapView: View {
    let route: [SwimRoutePoint]

    private var region: MKCoordinateRegion {
        guard let box = RouteCalculator.boundingBox(of: route) else {
            return MKCoordinateRegion(
                center: CLLocationCoordinate2D(latitude: 0, longitude: 0),
                span: MKCoordinateSpan(latitudeDelta: 0.01, longitudeDelta: 0.01)
            )
        }
        return MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: box.centerLat, longitude: box.centerLon),
            span: MKCoordinateSpan(
                latitudeDelta: max(box.latDelta * 1.6, 0.0015),
                longitudeDelta: max(box.lonDelta * 1.6, 0.0015)
            )
        )
    }

    var body: some View {
        Map(initialPosition: .region(region), interactionModes: [.pan, .zoom]) {
            MapPolyline(coordinates: route.map(\.coordinate))
                .stroke(Theme.accent, style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
            // 起终点锚点错开：闭环轨迹两点重合时也不互相遮挡
            if let start = route.first {
                Annotation("", coordinate: start.coordinate, anchor: .bottomTrailing) {
                    RoutePinLabel(text: "起", color: Theme.accent)
                        .accessibilityLabel("起点")
                }
            }
            if route.count > 1, let end = route.last {
                Annotation("", coordinate: end.coordinate, anchor: .topLeading) {
                    RoutePinLabel(text: "终", color: Theme.exerciseGreen)
                        .accessibilityLabel("终点")
                }
            }
        }
        .mapStyle(.standard(elevation: .flat, pointsOfInterest: .excludingAll))
        .frame(height: 240)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}
