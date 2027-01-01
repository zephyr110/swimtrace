import XCTest
@testable import SwimTrace

final class PoolVenueTests: XCTestCase {
    func testVenueCodableRoundTrip() throws {
        let venue = PoolVenue(
            name: "杭州游泳馆",
            address: "杭州市拱墅区体育场路 169 号",
            latitude: 30.2742,
            longitude: 120.1675
        )
        let data = try JSONEncoder().encode(venue)
        let decoded = try JSONDecoder().decode(PoolVenue.self, from: data)
        XCTAssertEqual(decoded, venue)
        XCTAssertEqual(decoded.coordinate.latitude, 30.2742, accuracy: 1e-9)
        XCTAssertEqual(decoded.coordinate.longitude, 120.1675, accuracy: 1e-9)

        // 地址可省略
        let bare = PoolVenue(name: "泳池", latitude: 30, longitude: 120)
        XCTAssertEqual(bare.address, "")
    }

    func testWorkoutCarriesPoolVenue() {
        let venue = PoolVenue(name: "杭州游泳馆", address: "杭州市拱墅区体育场路 169 号", latitude: 30.2742, longitude: 120.1675)
        let pool = SwimWorkout(distanceMeters: 1000, durationSeconds: 1200, poolVenue: venue)
        XCTAssertEqual(pool.poolVenue, venue)

        let plain = SwimWorkout(distanceMeters: 1000, durationSeconds: 1200)
        XCTAssertNil(plain.poolVenue)
    }
}
