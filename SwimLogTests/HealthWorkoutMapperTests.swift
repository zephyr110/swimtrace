import XCTest
@testable import SwimLog

final class HealthWorkoutMapperTests: XCTestCase {
    func testStrokeMapping() {
        XCTAssertEqual(HealthWorkoutMapper.stroke(fromHealthRaw: nil), .unknown)
        XCTAssertEqual(HealthWorkoutMapper.stroke(fromHealthRaw: 0), .unknown)
        XCTAssertEqual(HealthWorkoutMapper.stroke(fromHealthRaw: 1), .medley)
        XCTAssertEqual(HealthWorkoutMapper.stroke(fromHealthRaw: 2), .freestyle)
        XCTAssertEqual(HealthWorkoutMapper.stroke(fromHealthRaw: 3), .backstroke)
        XCTAssertEqual(HealthWorkoutMapper.stroke(fromHealthRaw: 4), .breaststroke)
        XCTAssertEqual(HealthWorkoutMapper.stroke(fromHealthRaw: 5), .butterfly)
        XCTAssertEqual(HealthWorkoutMapper.stroke(fromHealthRaw: 99), .unknown)
    }

    func test25mPoolMergesLapsIntoPairs() {
        // 25 米池 60 趟 × 40 秒 = 1500 米 → 30 段、每段 80 秒
        let splits = HealthWorkoutMapper.splits(fromLapDurations: Array(repeating: 40, count: 60), totalDistance: 1500)
        XCTAssertEqual(splits.count, 30)
        XCTAssertTrue(splits.allSatisfy { $0.distanceMeters == 50 && abs($0.seconds - 80) < 0.0001 })
    }

    func test50mPoolOneLapPerSplit() {
        let splits = HealthWorkoutMapper.splits(fromLapDurations: [50, 49, 51], totalDistance: 150)
        XCTAssertEqual(splits.map(\.seconds), [50, 49, 51])
        XCTAssertTrue(splits.allSatisfy { $0.distanceMeters == 50 })
    }

    func test100mLapsSplitPerHalf() {
        // 100 米池 15 趟 × 100 秒 = 1500 米 → 30 段、每段 50 秒
        let splits = HealthWorkoutMapper.splits(fromLapDurations: Array(repeating: 100, count: 15), totalDistance: 1500)
        XCTAssertEqual(splits.count, 30)
        XCTAssertTrue(splits.allSatisfy { $0.distanceMeters == 50 && abs($0.seconds - 50) < 0.0001 })
    }

    func testLapLengthNotDivisibleReturnsEmpty() {
        // 1500 / 41 ≈ 36.59 米/趟，无法折算为 50 米分段
        let splits = HealthWorkoutMapper.splits(fromLapDurations: Array(repeating: 35, count: 41), totalDistance: 1500)
        XCTAssertTrue(splits.isEmpty)
    }

    func testEmptyLapsOrTooShortReturnsEmpty() {
        XCTAssertTrue(HealthWorkoutMapper.splits(fromLapDurations: [], totalDistance: 1500).isEmpty)
        XCTAssertTrue(HealthWorkoutMapper.splits(fromLapDurations: [20], totalDistance: 25).isEmpty)
    }

    func testOpenWaterLocationMapping() {
        XCTAssertTrue(HealthWorkoutMapper.isOpenWater(fromLocationRaw: 2))
        XCTAssertFalse(HealthWorkoutMapper.isOpenWater(fromLocationRaw: 1))
        XCTAssertFalse(HealthWorkoutMapper.isOpenWater(fromLocationRaw: 0))
        XCTAssertFalse(HealthWorkoutMapper.isOpenWater(fromLocationRaw: nil))
    }
}
