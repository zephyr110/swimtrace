import Foundation
import CoreLocation
import Observation

/// 公开水域 GPS 记录器：位置过滤、计时、暂停/继续。
/// 距离不单独累加，始终由 route 现算，保证实时显示与保存后的轨迹一致。
@Observable
final class OpenWaterRecorder: NSObject, CLLocationManagerDelegate {
    enum Phase: Equatable {
        case idle
        case recording
        case paused
        case denied
    }

    private(set) var phase: Phase = .idle
    private(set) var route: [SwimRoutePoint] = []
    private(set) var elapsedSeconds: Double = 0
    private(set) var currentCoordinate: CLLocationCoordinate2D?
    /// 每收到一次定位 +1：坐标不是 Equatable，视图靠它感知定位更新
    private(set) var locationUpdateCount = 0
    private(set) var startedAt: Date?

    var distanceMeters: Int { RouteCalculator.distanceMeters(of: route) }

    @ObservationIgnored private let manager = CLLocationManager()
    @ObservationIgnored private var elapsedBase: TimeInterval = 0
    @ObservationIgnored private var segmentStart: Date?
    @ObservationIgnored private var lastAccepted: CLLocation?
    @ObservationIgnored private var tickTask: Task<Void, Never>?
    @ObservationIgnored private var pendingStart = false
    @ObservationIgnored private var pendingPreview = false

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.distanceFilter = 5
        manager.activityType = .fitness
        // 锁屏后继续记录（依赖 Info.plist 的 location 后台模式）
        manager.allowsBackgroundLocationUpdates = true
        manager.pausesLocationUpdatesAutomatically = false
    }

    /// 请求授权并开始记录；已拒绝则进入 denied
    func start() {
        guard phase == .idle else { return }
        switch manager.authorizationStatus {
        case .notDetermined:
            pendingStart = true
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            begin()
        default:
            phase = .denied
        }
    }

    /// 待机时取一次当前位置给地图自动取景（不开始计时）；未决定授权时顺手弹授权
    func previewLocation() {
        guard phase == .idle else { return }
        switch manager.authorizationStatus {
        case .notDetermined:
            pendingPreview = true
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            manager.requestLocation()
        default:
            phase = .denied
        }
    }

    /// 手动挪起点（修正起点 GPS 漂移），距离随之重算
    func moveStart(to coordinate: CLLocationCoordinate2D) {
        guard !route.isEmpty else { return }
        route[0].latitude = coordinate.latitude
        route[0].longitude = coordinate.longitude
    }

    /// 手动挪终点；记录中下一个定位点会从实际位置接着续写
    func moveEnd(to coordinate: CLLocationCoordinate2D) {
        guard route.count > 1 else { return }
        route[route.count - 1].latitude = coordinate.latitude
        route[route.count - 1].longitude = coordinate.longitude
    }

    #if DEBUG
    /// 单测用：不经过定位直接注入轨迹
    func setRouteForTesting(_ points: [SwimRoutePoint]) {
        route = points
    }
    #endif

    func pause() {
        guard phase == .recording else { return }
        refreshElapsed()
        elapsedBase = elapsedSeconds
        segmentStart = nil
        phase = .paused
    }

    func resume() {
        guard phase == .paused else { return }
        // 暂停期间的位移不计入里程：恢复后重新取锚点
        lastAccepted = nil
        segmentStart = Date()
        phase = .recording
    }

    /// 结束记录，返回最终轨迹与用时
    @discardableResult
    func stop() -> (route: [SwimRoutePoint], distanceMeters: Int, durationSeconds: Double) {
        refreshElapsed()
        teardown()
        return (route, distanceMeters, elapsedSeconds)
    }

    /// 放弃记录：只停定位与计时，不产出结果
    func cancel() {
        teardown()
    }

    private func teardown() {
        tickTask?.cancel()
        tickTask = nil
        manager.stopUpdatingLocation()
        segmentStart = nil
        if phase == .recording || phase == .paused { phase = .idle }
    }

    private func begin() {
        route = []
        elapsedBase = 0
        elapsedSeconds = 0
        lastAccepted = nil
        pendingPreview = false
        let now = Date()
        segmentStart = now
        startedAt = now
        phase = .recording
        manager.startUpdatingLocation()
        startTicker()
    }

    private func startTicker() {
        tickTask?.cancel()
        tickTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(500))
                self?.refreshElapsed()
            }
        }
    }

    private func refreshElapsed() {
        guard phase == .recording, let segmentStart else { return }
        elapsedSeconds = elapsedBase + Date().timeIntervalSince(segmentStart)
    }

    // MARK: - CLLocationManagerDelegate

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        switch manager.authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways:
            if pendingStart, phase == .idle {
                pendingStart = false
                begin()
            } else if pendingPreview, phase == .idle {
                pendingPreview = false
                manager.requestLocation()
            }
        case .denied, .restricted:
            pendingStart = false
            pendingPreview = false
            if phase == .idle { phase = .denied }
        default:
            break
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let latest = locations.last else { return }
        currentCoordinate = latest.coordinate
        locationUpdateCount += 1
        guard phase == .recording else { return }
        for location in locations {
            // 水平精度差的点直接丢弃，避免轨迹里出现锯齿
            guard location.horizontalAccuracy >= 0, location.horizontalAccuracy <= 30 else { continue }
            if let last = lastAccepted {
                guard location.distance(from: last) >= 3 else { continue }  // 原地漂移
            }
            lastAccepted = location
            route.append(
                SwimRoutePoint(
                    latitude: location.coordinate.latitude,
                    longitude: location.coordinate.longitude,
                    elapsedSeconds: elapsedSeconds
                )
            )
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // requestLocation 要求 delegate 实现此方法；单次定位失败静默忽略，后续更新自然恢复
    }
}
