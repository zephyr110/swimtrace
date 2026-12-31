import XCTest
@testable import SwimTrace

final class RouteCalculatorTests: XCTestCase {
    private func point(_ lat: Double, _ lon: Double) -> SwimRoutePoint {
        SwimRoutePoint(latitude: lat, longitude: lon)
    }

    func testHaversineOneDegreeLatitude() {
        // 纬度方向 1° ≈ 111.2 公里
        let d = RouteCalculator.haversineMeters(point(30, 120), point(31, 120))
        XCTAssertEqual(d, 111_195, accuracy: 100)
    }

    func testDistanceAccumulatesSegments() {
        // 沿赤道向东 0.001° ≈ 111.19 米，两段合计取整
        let route = [point(0, 0), point(0, 0.001), point(0, 0.002)]
        XCTAssertEqual(RouteCalculator.distanceMeters(of: route), 222)
        XCTAssertEqual(RouteCalculator.distanceMeters(of: [point(0, 0)]), 0)
        XCTAssertEqual(RouteCalculator.distanceMeters(of: []), 0)
    }

    func testBoundingBox() {
        let route = [point(30.0, 120.0), point(30.004, 120.006), point(30.002, 120.002)]
        let box = RouteCalculator.boundingBox(of: route)
        XCTAssertEqual(box?.centerLat ?? 0, 30.002, accuracy: 0.000001)
        XCTAssertEqual(box?.centerLon ?? 0, 120.003, accuracy: 0.000001)
        XCTAssertEqual(box?.latDelta ?? 0, 0.004, accuracy: 0.000001)
        XCTAssertEqual(box?.lonDelta ?? 0, 0.006, accuracy: 0.000001)
        XCTAssertNil(RouteCalculator.boundingBox(of: []))
    }

    func testSinglePointBoundingBoxHasMinSpan() {
        let box = RouteCalculator.boundingBox(of: [point(30, 120)])
        XCTAssertEqual(box?.centerLat ?? 0, 30, accuracy: 0.000001)
        XCTAssertEqual(box?.latDelta ?? 0, 0.0008, accuracy: 0.000001)
        XCTAssertEqual(box?.lonDelta ?? 0, 0.0008, accuracy: 0.000001)
    }
}
