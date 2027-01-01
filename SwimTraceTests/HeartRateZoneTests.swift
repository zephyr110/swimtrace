import XCTest
@testable import SwimTrace

final class HeartRateZoneTests: XCTestCase {
    func testTitles() {
        XCTAssertEqual(HeartRateZone.allCases.map(\.title), ["区间 1", "区间 2", "区间 3", "区间 4", "区间 5"])
    }

    func testThresholdsAtSixtyToNinetyPercentOfObservedRange() {
        let samples = [
            HeartRateSample(elapsedSeconds: 0, bpm: 101),
            HeartRateSample(elapsedSeconds: 20, bpm: 147)
        ]
        let stats = HeartRateZoneStats(samples: samples, durationSeconds: 40)
        XCTAssertEqual(stats?.low, 101)
        XCTAssertEqual(stats?.high, 147)
        XCTAssertEqual(stats?.thresholds.map { ($0 * 10).rounded() / 10 }, [128.6, 133.2, 137.8, 142.4])
    }

    func testZoneBoundariesUseCeiledIntegerCuts() {
        let samples = [
            HeartRateSample(elapsedSeconds: 0, bpm: 101),
            HeartRateSample(elapsedSeconds: 20, bpm: 147)
        ]
        let stats = HeartRateZoneStats(samples: samples, durationSeconds: 40)!
        XCTAssertEqual(stats.zone(for: 128), .zone1)
        XCTAssertEqual(stats.zone(for: 129), .zone2)
        XCTAssertEqual(stats.zone(for: 133), .zone2)
        XCTAssertEqual(stats.zone(for: 134), .zone3)
        XCTAssertEqual(stats.zone(for: 137), .zone3)
        XCTAssertEqual(stats.zone(for: 138), .zone4)
        XCTAssertEqual(stats.zone(for: 142), .zone4)
        XCTAssertEqual(stats.zone(for: 143), .zone5)
        XCTAssertEqual(stats.zone(for: 147), .zone5)
    }

    func testRangeTexts() {
        let samples = [
            HeartRateSample(elapsedSeconds: 0, bpm: 101),
            HeartRateSample(elapsedSeconds: 20, bpm: 147)
        ]
        let stats = HeartRateZoneStats(samples: samples, durationSeconds: 40)!
        XCTAssertEqual(stats.rangeText(for: .zone1), "<129 次/分")
        XCTAssertEqual(stats.rangeText(for: .zone2), "129–133 次/分")
        XCTAssertEqual(stats.rangeText(for: .zone3), "134–137 次/分")
        XCTAssertEqual(stats.rangeText(for: .zone4), "138–142 次/分")
        XCTAssertEqual(stats.rangeText(for: .zone5), "143+ 次/分")
    }

    func testDurationsHoldEachSampleUntilNextAndToWorkoutEnd() {
        // 110/120 在区间 1（<128），140 在区间 5（≥137）
        let samples = [
            HeartRateSample(elapsedSeconds: 0, bpm: 110),
            HeartRateSample(elapsedSeconds: 10, bpm: 120),
            HeartRateSample(elapsedSeconds: 25, bpm: 140)
        ]
        let stats = HeartRateZoneStats(samples: samples, durationSeconds: 30)!
        XCTAssertEqual(stats.duration(for: .zone1), 25, accuracy: 0.001)
        XCTAssertEqual(stats.duration(for: .zone2), 0)
        XCTAssertEqual(stats.duration(for: .zone3), 0)
        XCTAssertEqual(stats.duration(for: .zone4), 0)
        XCTAssertEqual(stats.duration(for: .zone5), 5, accuracy: 0.001)
        XCTAssertEqual(stats.maxDuration, 25, accuracy: 0.001)
    }

    func testFlatSeriesKeepsSingleZoneAndMarksCollapsedRanges() {
        let stats = HeartRateZoneStats(samples: [HeartRateSample(elapsedSeconds: 0, bpm: 100)], durationSeconds: 45)!
        XCTAssertEqual(stats.zone(for: 100), .zone5)
        XCTAssertEqual(stats.duration(for: .zone5), 45, accuracy: 0.001)
        XCTAssertEqual(stats.rangeText(for: .zone1), "<100 次/分")
        XCTAssertEqual(stats.rangeText(for: .zone2), "—")
        XCTAssertEqual(stats.rangeText(for: .zone5), "100+ 次/分")
    }

    func testNoSamplesReturnsNil() {
        XCTAssertNil(HeartRateZoneStats(samples: [], durationSeconds: 100))
    }
}
