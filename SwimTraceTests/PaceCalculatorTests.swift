import XCTest
@testable import SwimTrace

final class PaceCalculatorTests: XCTestCase {
    private func snap(distance: Int, duration: Double = 0, splits: [Double] = []) -> WorkoutSnapshot {
        WorkoutSnapshot(
            id: UUID(),
            date: Date(),
            distanceMeters: distance,
            durationSeconds: duration,
            splits: splits.map { SwimSplit(distanceMeters: 50, seconds: $0) }
        )
    }

    func testSplitsAverage() {
        let workout = snap(distance: 100, splits: [32, 32])
        XCTAssertEqual(PaceCalculator.avgPacePer50(workout)!, 32, accuracy: 0.0001)
        XCTAssertEqual(PaceCalculator.avgPacePer100(workout)!, 64, accuracy: 0.0001)
    }

    func testOddTailExcludedFromPer100() {
        let workout = snap(distance: 150, splits: [32, 32, 40])
        XCTAssertEqual(PaceCalculator.avgPacePer50(workout)!, 104.0 / 3, accuracy: 0.001)
        XCTAssertEqual(PaceCalculator.avgPacePer100(workout)!, 64, accuracy: 0.0001)
    }

    func testSingleSplitHasNoPer100() {
        let workout = snap(distance: 50, splits: [30])
        XCTAssertEqual(PaceCalculator.avgPacePer50(workout)!, 30, accuracy: 0.0001)
        XCTAssertNil(PaceCalculator.avgPacePer100(workout))
    }

    func testNoSplitsFallsBackToTotals() {
        let workout = snap(distance: 200, duration: 120)
        XCTAssertEqual(PaceCalculator.avgPacePer50(workout)!, 30, accuracy: 0.0001)
        XCTAssertEqual(PaceCalculator.avgPacePer100(workout)!, 60, accuracy: 0.0001)
    }

    func testTooShortReturnsNil() {
        XCTAssertNil(PaceCalculator.avgPacePer100(snap(distance: 50, duration: 40)))
        XCTAssertNil(PaceCalculator.avgPacePer50(snap(distance: 0, duration: 0)))
    }

    func test25mSplitsNormalizeToPer50AndPer100() {
        let splits = [16.0, 16, 16, 15].map { SwimSplit(distanceMeters: 25, seconds: $0) }
        let workout = WorkoutSnapshot(id: UUID(), date: Date(), distanceMeters: 100, durationSeconds: 63, splits: splits)
        XCTAssertEqual(PaceCalculator.avgPacePer50(workout)!, 31.5, accuracy: 0.0001)
        XCTAssertEqual(PaceCalculator.avgPacePer100(workout)!, 63, accuracy: 0.0001)
    }

    func test100mNativeSingleSplit() {
        let workout = WorkoutSnapshot(
            id: UUID(),
            date: Date(),
            distanceMeters: 100,
            durationSeconds: 64,
            splits: [SwimSplit(distanceMeters: 100, seconds: 64)]
        )
        XCTAssertEqual(PaceCalculator.avgPacePer100(workout)!, 64, accuracy: 0.0001)
        XCTAssertEqual(PaceCalculator.avgPacePer50(workout)!, 32, accuracy: 0.0001)
    }

    func testSwimFormat() {
        XCTAssertEqual(SwimFormat.pace(65), "1:05")
        XCTAssertEqual(SwimFormat.pace(59.6), "1:00")
        XCTAssertEqual(SwimFormat.raceTime(32.5), "32.50")
        XCTAssertEqual(SwimFormat.raceTime(92.5), "1:32.50")
        XCTAssertEqual(SwimFormat.raceTime(3932.5), "1:05:32.50")
        XCTAssertEqual(SwimFormat.raceTime(65.0), "1:05.00")
        XCTAssertEqual(SwimFormat.durationLong(45), "0:45")
        XCTAssertEqual(SwimFormat.durationLong(125), "2:05")
        XCTAssertEqual(SwimFormat.durationLong(5025), "1:23:45")
    }
}
