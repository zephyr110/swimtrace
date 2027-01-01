import SwiftUI
import MapKit
import UIKit

/// 泳池训练的游泳馆定位卡片：地图可双指缩放，轻触地图或场馆名在系统地图中打开；底部带训练时段天气
struct PoolVenueCard: View {
    let venue: PoolVenue
    /// 训练时段天气（气温 / 湿度 / 空气质量），取不到就不显示
    var weather: WorkoutWeather? = nil

    private var region: MKCoordinateRegion {
        MKCoordinateRegion(center: venue.coordinate, latitudinalMeters: 700, longitudinalMeters: 700)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            map
            Button {
                openInMaps()
            } label: {
                infoRow
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.pressableCard)
            .accessibilityLabel(addressLabel)
            .accessibilityHint("在系统地图中打开")
            if let weather {
                WeatherStrip(weather: weather)
            }
        }
        .cardStyle()
    }

    private var addressLabel: String {
        venue.address.isEmpty ? venue.name : "\(venue.name)，\(venue.address)"
    }

    private var map: some View {
        VenueMapCanvas(region: region, venue: venue, onTap: { openInMaps() })
            .frame(height: 150)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .accessibilityLabel("\(venue.name) 地图")
            .accessibilityHint("在系统地图中打开")
            .accessibilityAddTraits(.isButton)
    }

    private var infoRow: some View {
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

/// UIKit 的 MKMapView：关掉 pan 只留双指缩放，单指拖动漏给外层页面滚动；
/// 轻触由 UIKit 手势回调（挂在包装外的 SwiftUI tap 会被地图吞掉）
private struct VenueMapCanvas: UIViewRepresentable {
    let region: MKCoordinateRegion
    let venue: PoolVenue
    let onTap: () -> Void

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView(frame: .zero)
        map.delegate = context.coordinator
        map.isRotateEnabled = false
        map.isPitchEnabled = false
        map.isZoomEnabled = true
        map.isScrollEnabled = false
        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTap))
        tap.cancelsTouchesInView = false
        map.addGestureRecognizer(tap)
        return map
    }

    func updateUIView(_ map: MKMapView, context: Context) {
        let coordinator = context.coordinator
        coordinator.onTap = onTap
        // 同一张卡片换了场馆：重新取景并换标注；首次要等拿到非零尺寸再设，之后不再重置免得吞掉用户的缩放
        guard coordinator.appliedVenue != venue else { return }
        if coordinator.appliedVenue == nil, map.bounds.width <= 0 { return }
        coordinator.appliedVenue = venue
        map.setRegion(region, animated: false)
        map.removeAnnotations(map.annotations.compactMap { $0 as? PoolVenueAnnotation })
        map.addAnnotation(PoolVenueAnnotation(coordinate: venue.coordinate))
    }

    func makeCoordinator() -> Coordinator { Coordinator(onTap: onTap) }

    final class Coordinator: NSObject, MKMapViewDelegate {
        var onTap: () -> Void
        /// 已应用取景与标注的场馆
        var appliedVenue: PoolVenue?

        init(onTap: @escaping () -> Void) {
            self.onTap = onTap
        }

        @objc func handleTap() {
            onTap()
        }

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            guard annotation is PoolVenueAnnotation else { return nil }
            return mapView.dequeueReusableAnnotationView(withIdentifier: PoolVenueAnnotationView.reuseID)
                as? PoolVenueAnnotationView
                ?? PoolVenueAnnotationView(annotation: annotation, reuseIdentifier: PoolVenueAnnotationView.reuseID)
        }
    }
}

/// 游泳馆坐标的注解（只要坐标，外观走 PoolVenueAnnotationView）
private final class PoolVenueAnnotation: NSObject, MKAnnotation {
    let coordinate: CLLocationCoordinate2D
    init(coordinate: CLLocationCoordinate2D) {
        self.coordinate = coordinate
    }
}

/// 游泳馆卡片的定位标：泳池蓝紫渐变的圆徽 + 白色描边，和详情头部徽标同一套色
final class PoolVenueAnnotationView: MKAnnotationView {
    static let reuseID = "poolVenue"

    override init(annotation: MKAnnotation?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        setup()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }

    private func setup() {
        let size: CGFloat = 34
        frame = CGRect(x: 0, y: 0, width: size, height: size)
        centerOffset = .zero
        backgroundColor = .clear
        layer.cornerRadius = size / 2
        layer.borderColor = UIColor.white.withAlphaComponent(0.9).cgColor
        layer.borderWidth = 2
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.45
        layer.shadowRadius = 5
        layer.shadowOffset = CGSize(width: 0, height: 2)

        let gradient = CAGradientLayer()
        gradient.frame = bounds
        gradient.cornerRadius = size / 2
        gradient.colors = [UIColor(Theme.metricDistance).cgColor, UIColor(Theme.metricPool).cgColor]
        gradient.startPoint = CGPoint(x: 0, y: 0)
        gradient.endPoint = CGPoint(x: 1, y: 1)
        layer.insertSublayer(gradient, at: 0)

        let config = UIImage.SymbolConfiguration(pointSize: 15, weight: .bold)
        let imageView = UIImageView(image: UIImage(systemName: "figure.pool.swim", withConfiguration: config))
        imageView.tintColor = .white
        imageView.frame = bounds
        imageView.contentMode = .center
        addSubview(imageView)
    }
}
