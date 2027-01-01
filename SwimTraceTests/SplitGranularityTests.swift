import XCTest
@testable import SwimTrace

final class SplitGranularityTests: XCTestCase {
    private func splits(_ meters: Int, _ seconds: [Double], rests: [Double?] = []) -> [SwimSplit] {
        seconds.enumerated().map { index, value in
            SwimSplit(distanceMeters: meters, seconds: value, restSecondsBefore: index < rests.count ? rests[index] : nil)
        }
    }

    func test50To100MergesPairsAndKeepsTail() {
        let merged = SplitGranularity.aggregated(splits(50, [32, 31, 33, 34]), to: 100)
        XCTAssertEqual(merged?.map(\.distanceMeters), [100, 100])
        XCTAssertEqual(merged?.map(\.seconds), [63, 67])

        let tail = SplitGranularity.aggregated(splits(50, [32, 31, 33]), to: 100)
        XCTAssertEqual(tail?.map(\.distanceMeters), [100, 50])
        XCTAssertEqual(tail?.map(\.seconds), [63, 33])
    }

    func test25To50And100() {
        let s25 = splits(25, [15, 15, 16, 16, 15, 15, 16, 16])
        XCTAssertEqual(SplitGranularity.aggregated(s25, to: 50)?.map(\.seconds), [30, 32, 30, 32])
        XCTAssertEqual(SplitGranularity.aggregated(s25, to: 100)?.map(\.seconds), [62, 62])
    }

    func testFinerGranularitySplitsEvenly() {
        let to50 = SplitGranularity.aggregated(splits(100, [60, 64]), to: 50)
        XCTAssertEqual(to50?.map(\.distanceMeters), [50, 50, 50, 50])
        XCTAssertEqual(to50?.map(\.seconds), [30, 30, 32, 32])

        let to25 = SplitGranularity.aggregated(splits(100, [60]), to: 25)
        XCTAssertEqual(to25?.map(\.distanceMeters), [25, 25, 25, 25])
        XCTAssertEqual(to25?.map(\.seconds), [15, 15, 15, 15])
        XCTAssertEqual(SplitGranularity.aggregated(splits(50, [30]), to: 25)?.map(\.seconds), [15, 15])

        // 段前休息只跟拆出的第一块
        let rested = SplitGranularity.aggregated(splits(100, [60, 64], rests: [nil, 20]), to: 50)
        XCTAssertEqual(rested?.map(\.restSecondsBefore), [nil, nil, 20, nil])

        // 混合段长：细的照常合并，粗的拆细
        let mixed = [SwimSplit(distanceMeters: 25, seconds: 15), SwimSplit(distanceMeters: 25, seconds: 16), SwimSplit(distanceMeters: 100, seconds: 62)]
        XCTAssertEqual(SplitGranularity.aggregated(mixed, to: 50)?.map(\.distanceMeters), [50, 50, 50])
        XCTAssertEqual(SplitGranularity.aggregated(mixed, to: 50)?.map(\.seconds), [31, 31, 31])
    }

    func testAvailability() {
        XCTAssertTrue(SplitGranularity.isAvailable(splits(50, [30]), for: 100))
        XCTAssertTrue(SplitGranularity.isAvailable(splits(50, [30]), for: 50))
        XCTAssertTrue(SplitGranularity.isAvailable(splits(50, [30]), for: 25))

        XCTAssertTrue(SplitGranularity.isAvailable(splits(100, [60]), for: 100))
        XCTAssertTrue(SplitGranularity.isAvailable(splits(100, [60]), for: 50))
        XCTAssertTrue(SplitGranularity.isAvailable(splits(100, [60]), for: 25))

        XCTAssertTrue(SplitGranularity.isAvailable(splits(25, [15]), for: 100))
        // 30 米段拆不出 25 米，但能原样保留在 50 / 100 米视图里
        XCTAssertFalse(SplitGranularity.isAvailable(splits(30, [20]), for: 25))
        XCTAssertTrue(SplitGranularity.isAvailable(splits(30, [20]), for: 50))
        XCTAssertNil(SplitGranularity.aggregated(splits(30, [20]), to: 25))
        XCTAssertFalse(SplitGranularity.isAvailable([], for: 25))
        XCTAssertEqual(SplitGranularity.aggregated([], to: 100), [])
    }

    func testLongRestBreaksMergedBlock() {
        // 休息达到阈值：不跨休息合并，休息后的段另起一块并带着休息值
        let merged = SplitGranularity.aggregated(splits(50, [30, 30, 31, 32], rests: [nil, 12, nil, nil]), to: 100)
        XCTAssertEqual(merged?.map(\.distanceMeters), [50, 100, 50])
        XCTAssertEqual(merged?.map(\.seconds), [30, 61, 32])
        XCTAssertEqual(merged?.map(\.restSecondsBefore), [nil, 12, nil])

        // 刚好等于阈值也算长休息
        XCTAssertEqual(
            SplitGranularity.aggregated(splits(50, [30, 30, 31, 32], rests: [nil, 10, nil, nil]), to: 100)?.map(\.distanceMeters),
            [50, 100, 50]
        )
        // 低于阈值照常合并
        XCTAssertEqual(
            SplitGranularity.aggregated(splits(50, [30, 30, 31, 32], rests: [nil, 9.5, nil, nil]), to: 100)?.map(\.seconds),
            [60, 63]
        )
        // 休息正好在块边界上，块值不变，休息值挂到后一块
        let boundary = SplitGranularity.aggregated(splits(50, [30, 30, 31, 32], rests: [nil, nil, 15, nil]), to: 100)
        XCTAssertEqual(boundary?.map(\.seconds), [60, 63])
        XCTAssertEqual(boundary?.map(\.restSecondsBefore), [nil, 15])
        // 不看休息时整段合并
        XCTAssertEqual(
            SplitGranularity.aggregated(splits(50, [30, 30, 31, 32], rests: [nil, 12, nil, nil]), to: 100, respectRest: false)?.map(\.seconds),
            [60, 63]
        )
    }

    func testNormalizedSeconds() {
        XCTAssertEqual(SwimSplit(distanceMeters: 50, seconds: 30).normalizedSeconds(per: 100), 60, accuracy: 0.0001)
        XCTAssertEqual(SwimSplit(distanceMeters: 25, seconds: 15).normalizedSeconds(per: 100), 60, accuracy: 0.0001)
        XCTAssertEqual(SwimSplit(distanceMeters: 100, seconds: 64).normalizedSeconds(per: 50), 32, accuracy: 0.0001)
    }

    func testAverageAndFastest() {
        XCTAssertEqual(SplitGranularity.averageSeconds(splits(50, [30, 30, 40]), per: 50)!, 100.0 / 3, accuracy: 0.0001)
        XCTAssertEqual(SplitGranularity.averageSeconds(splits(50, [30, 30, 40]), per: 100)!, 200.0 / 3, accuracy: 0.0001)
        XCTAssertNil(SplitGranularity.averageSeconds([], per: 50))

        XCTAssertEqual(SplitGranularity.fastestIndex(splits(50, [30, 25, 32]), per: 50), 1)
        // 跨段长按每 100 米折算后再比
        let mixed = [SwimSplit(distanceMeters: 100, seconds: 60), SwimSplit(distanceMeters: 50, seconds: 25)]
        XCTAssertEqual(SplitGranularity.fastestIndex(mixed, per: 100), 1)
        XCTAssertNil(SplitGranularity.fastestIndex([], per: 50))
    }

    func testDefaultGranularityFollowsRecordedLength() {
        XCTAssertEqual(SplitGranularity.defaultGranularity(for: []), 50)
        XCTAssertEqual(SplitGranularity.defaultGranularity(for: splits(25, [15])), 25)
        XCTAssertEqual(SplitGranularity.defaultGranularity(for: splits(50, [30])), 50)
        XCTAssertEqual(SplitGranularity.defaultGranularity(for: splits(100, [60])), 100)
        XCTAssertNil(SplitGranularity.nativeLength(of: splits(30, [20])))
        XCTAssertEqual(SplitGranularity.defaultGranularity(for: splits(30, [20])), 50)
    }
}
