import XCTest
import CoreLocation
@testable import SwimTrace

final class OpenWaterRecorderTests: XCTestCase {
    private func point(_ lat: Double, _ lon: Double, _ elapsed: Double = 0) -> SwimRoutePoint {
        SwimRoutePoint(latitude: lat, longitude: lon, elapsedSeconds: elapsed)
    }

    func testMoveStartRecalculatesDistance() {
        let recorder = OpenWaterRecorder()
        recorder.setRouteForTesting([point(0, 0), point(0, 0.001), point(0, 0.002, 10)])
        XCTAssertEqual(recorder.distanceMeters, 222)

        recorder.moveStart(to: CLLocationCoordinate2D(latitude: 0, longitude: 0.0005))
        XCTAssertEqual(recorder.route.first?.longitude ?? 0, 0.0005, accuracy: 1e-9)
        // 起点挪到第一段中间：0.0005° + 0.001° ≈ 166.8 米
        XCTAssertEqual(recorder.distanceMeters, 167)
    }

    func testMoveEndKeepsElapsedSeconds() {
        let recorder = OpenWaterRecorder()
        recorder.setRouteForTesting([point(0, 0), point(0, 0.001, 30)])

        recorder.moveEnd(to: CLLocationCoordinate2D(latitude: 0, longitude: 0.002))
        XCTAssertEqual(recorder.route.last?.longitude ?? 0, 0.002, accuracy: 1e-9)
        XCTAssertEqual(recorder.route.last?.elapsedSeconds, 30)
        XCTAssertEqual(recorder.distanceMeters, 222)
    }

    func testMoveGuardsShortRoutes() {
        let recorder = OpenWaterRecorder()
        recorder.moveStart(to: CLLocationCoordinate2D(latitude: 1, longitude: 1))
        XCTAssertTrue(recorder.route.isEmpty)

        recorder.setRouteForTesting([point(0, 0)])
        recorder.moveEnd(to: CLLocationCoordinate2D(latitude: 1, longitude: 1))
        XCTAssertEqual(recorder.route, [point(0, 0)])
    }
}
