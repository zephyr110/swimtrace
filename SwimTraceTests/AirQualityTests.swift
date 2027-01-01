import XCTest
@testable import SwimTrace

final class AirQualityTests: XCTestCase {
    func testRatingBoundaries() {
        XCTAssertEqual(AirQualityRating(aqi: 0), .excellent)
        XCTAssertEqual(AirQualityRating(aqi: 50), .excellent)
        XCTAssertEqual(AirQualityRating(aqi: 51), .good)
        XCTAssertEqual(AirQualityRating(aqi: 100), .good)
        XCTAssertEqual(AirQualityRating(aqi: 101), .lightPollution)
        XCTAssertEqual(AirQualityRating(aqi: 150), .lightPollution)
        XCTAssertEqual(AirQualityRating(aqi: 151), .moderatePollution)
        XCTAssertEqual(AirQualityRating(aqi: 200), .moderatePollution)
        XCTAssertEqual(AirQualityRating(aqi: 201), .heavyPollution)
        XCTAssertEqual(AirQualityRating(aqi: 300), .heavyPollution)
        XCTAssertEqual(AirQualityRating(aqi: 301), .severePollution)
        XCTAssertEqual(AirQualityRating(aqi: 500), .severePollution)
    }

    func testTitles() {
        XCTAssertEqual(AirQualityRating.allCases.map(\.title), ["优", "良", "轻度污染", "中度污染", "重度污染", "严重污染"])
    }
}
