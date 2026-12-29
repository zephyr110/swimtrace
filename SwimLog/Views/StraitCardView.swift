import SwiftUI
import MapKit

/// 摘要页「横渡海峡」卡：真实海峡地图做背景，叠加周期里程换算出的横渡次数
struct StraitCardView: View {
    let period: GoalPeriod
    let meters: Int
    let crossing: StraitCrossing

    private var strait: Strait { crossing.strait }

    /// 取景略偏南，让横渡线落在卡片上半部、不被文字压住
    private var region: MKCoordinateRegion {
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

    var body: some View {
        ZStack {
            map
            LinearGradient(
                stops: [
                    .init(color: .black.opacity(0), location: 0.25),
                    .init(color: .black.opacity(0.86), location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            VStack(alignment: .leading, spacing: 0) {
                chip
                Spacer(minLength: 0)
                caption
            }
            .padding(14)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(height: 172)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(period.title) \(SwimFormat.meters(meters)) 米，相当于横渡\(strait.name) \(crossing.count) 次，海峡最窄处约 \(strait.widthKilometersText) 公里")
    }

    private var map: some View {
        Map(initialPosition: .region(region), interactionModes: []) {
            MapPolyline(coordinates: strait.route.map(\.coordinate))
                .stroke(Theme.accent, style: StrokeStyle(lineWidth: 3.5, lineCap: .round, lineJoin: .round))
            if let start = strait.route.first {
                Annotation("", coordinate: start.coordinate, anchor: .bottomTrailing) {
                    RoutePinLabel(text: "起", color: Theme.accent)
                }
            }
            if strait.route.count > 1, let end = strait.route.last {
                Annotation("", coordinate: end.coordinate, anchor: .topLeading) {
                    RoutePinLabel(text: "终", color: Theme.exerciseGreen)
                }
            }
        }
        .mapStyle(.standard(elevation: .flat, pointsOfInterest: .excludingAll))
        .allowsHitTesting(false)
    }

    private var chip: some View {
        Text("\(period.title) · \(SwimFormat.meters(meters)) 米")
            .font(.caption.weight(.semibold))
            .monospacedDigit()
            .foregroundStyle(.white.opacity(0.82))
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(.ultraThinMaterial, in: Capsule())
    }

    private var caption: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("相当于横渡")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white.opacity(0.72))
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(strait.name)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.white)
                Text("\(crossing.count) 次")
                    .font(.title3.weight(.heavy))
                    .monospacedDigit()
                    .foregroundStyle(Theme.accent)
            }
            Text("海峡最窄处约 \(strait.widthKilometersText) 公里")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.6))
        }
    }
}
