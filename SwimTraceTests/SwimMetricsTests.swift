import XCTest
@testable import SwimTrace

final class SwimMetricsTests: XCTestCase {
    func testStrokeRate() {
        // 600 次 / 20 分钟 = 30 次/分
        XCTAssertEqual(SwimMetrics.strokeRate(strokes: 600, durationSeconds: 1200), 30)
        // 900 / 28 分钟 = 32.14 → 32
        XCTAssertEqual(SwimMetrics.strokeRate(strokes: 900, durationSeconds: 1680), 32)
        XCTAssertNil(SwimMetrics.strokeRate(strokes: nil, durationSeconds: 1200))
        XCTAssertNil(SwimMetrics.strokeRate(strokes: 0, durationSeconds: 1200))
        XCTAssertNil(SwimMetrics.strokeRate(strokes: 600, durationSeconds: 0))
    }

    func testSwolf() {
        // 1500 米 / 25 米池 = 60 趟；1800 秒 ÷ 60 = 30 秒/趟，960 次 ÷ 60 = 16 次/趟 → 46
        XCTAssertEqual(
            SwimMetrics.swolf(strokes: 960, durationSeconds: 1800, distanceMeters: 1500, poolLengthMeters: 25),
            46
        )
        // 同距离 50 米池 = 30 趟 → 60 秒/趟 + 32 次/趟 = 92
        XCTAssertEqual(
            SwimMetrics.swolf(strokes: 960, durationSeconds: 1800, distanceMeters: 1500, poolLengthMeters: 50),
            92
        )
    }

    func testSwolfMissingOrInvalid() {
        // 公开水域没有泳池长度
        XCTAssertNil(SwimMetrics.swolf(strokes: 960, durationSeconds: 1800, distanceMeters: 1500, poolLengthMeters: 0))
        XCTAssertNil(SwimMetrics.swolf(strokes: nil, durationSeconds: 1800, distanceMeters: 1500, poolLengthMeters: 25))
        XCTAssertNil(SwimMetrics.swolf(strokes: 0, durationSeconds: 1800, distanceMeters: 1500, poolLengthMeters: 25))
        XCTAssertNil(SwimMetrics.swolf(strokes: 960, durationSeconds: 0, distanceMeters: 1500, poolLengthMeters: 25))
        // 不足一趟
        XCTAssertNil(SwimMetrics.swolf(strokes: 20, durationSeconds: 40, distanceMeters: 25, poolLengthMeters: 50))
    }
}
