import XCTest
@testable import SwimTrace

final class SwimSetCalculatorTests: XCTestCase {
    private func splits(_ meters: Int, _ seconds: [Double], rests: [Double?] = []) -> [SwimSplit] {
        seconds.enumerated().map { index, value in
            SwimSplit(distanceMeters: meters, seconds: value, restSecondsBefore: index < rests.count ? rests[index] : nil)
        }
    }

    func testEmptySplitsYieldsNoSets() {
        XCTAssertTrue(SwimSetCalculator.sets(from: [], durationSeconds: 100).isEmpty)
    }

    func testNoRestYieldsSingleSet() {
        let sets = SwimSetCalculator.sets(from: splits(50, [30, 31, 29, 30]), durationSeconds: 120)
        XCTAssertEqual(sets.count, 1)
        XCTAssertEqual(sets[0].index, 1)
        XCTAssertEqual(sets[0].distanceMeters, 200)
        XCTAssertEqual(sets[0].seconds, 120)
        XCTAssertNil(sets[0].restAfterSeconds)
        XCTAssertEqual(sets[0].splits.count, 4)
    }

    func testLongRestSplitsSetsAndTailRest() {
        let s = splits(50, [30, 30, 31, 32, 33, 34], rests: [nil, nil, 20, nil, 15, nil])
        // 用时 = 分段合计 190 + 组间休息 35 + 收尾休息 10
        let sets = SwimSetCalculator.sets(from: s, durationSeconds: 235)
        XCTAssertEqual(sets.map(\.index), [1, 2, 3])
        XCTAssertEqual(sets.map(\.distanceMeters), [100, 100, 100])
        XCTAssertEqual(sets.map(\.seconds), [60, 63, 67])
        XCTAssertEqual(sets.map(\.restAfterSeconds), [20, 15, 10])
        XCTAssertEqual(sets[1].splits.count, 2)
    }

    func testShortRestDoesNotSplit() {
        let sets = SwimSetCalculator.sets(from: splits(50, [30, 30, 31, 32], rests: [nil, nil, 9.5, nil]), durationSeconds: 132.5)
        XCTAssertEqual(sets.count, 1)
        XCTAssertEqual(sets[0].distanceMeters, 200)
        XCTAssertNil(sets[0].restAfterSeconds)
    }

    func testTailRestBelowThresholdIsNil() {
        let s = splits(50, [30, 30, 31, 32, 33, 34], rests: [nil, nil, 20, nil, 15, nil])
        // 收尾休息只剩 4 秒，不算组后休息
        let sets = SwimSetCalculator.sets(from: s, durationSeconds: 229)
        XCTAssertNil(sets.last?.restAfterSeconds)
        XCTAssertEqual(sets.map(\.restAfterSeconds), [20, 15, nil])

        // 用时比分段与休息之和还短（记录里没收尾休息）同样为 nil
        XCTAssertNil(SwimSetCalculator.sets(from: s, durationSeconds: 200).last?.restAfterSeconds)
    }

    func test25mSplitsEvery8FormsOneSet() {
        let s = splits(25, Array(repeating: 10, count: 16), rests: [nil, nil, nil, nil, nil, nil, nil, nil, 12, nil, nil, nil, nil, nil, nil, nil])
        // 160 + 组间 12 + 收尾 20
        let sets = SwimSetCalculator.sets(from: s, durationSeconds: 192)
        XCTAssertEqual(sets.count, 2)
        XCTAssertEqual(sets.map(\.distanceMeters), [200, 200])
        XCTAssertEqual(sets.map(\.seconds), [80, 80])
        XCTAssertEqual(sets.map(\.restAfterSeconds), [12, 20])
        XCTAssertEqual(sets[1].splits.count, 8)
    }
}
