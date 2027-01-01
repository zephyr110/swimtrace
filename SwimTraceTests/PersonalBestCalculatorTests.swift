import XCTest
@testable import SwimTrace

final class PersonalBestCalculatorTests: XCTestCase {
    private func snap(_ date: Date = Date(), distance: Int, duration: Double = 0, splits: [SwimSplit] = []) -> WorkoutSnapshot {
        WorkoutSnapshot(id: UUID(), date: date, distanceMeters: distance, durationSeconds: duration, splits: splits)
    }

    private func splits(_ seconds: [Double]) -> [SwimSplit] {
        seconds.map { SwimSplit(distanceMeters: 50, seconds: $0) }
    }

    private func date(_ day: Int) -> Date {
        Date(timeIntervalSince1970: TimeInterval(day) * 86400)
    }

    func testDistancesList() {
        XCTAssertEqual(PersonalBestCalculator.distances, [50, 100, 200, 400, 800, 1000, 1500, 2000, 3000, 3800])
    }

    func testSlidingWindowBestEffort() {
        let workout = snap(distance: 150, splits: splits([45, 44, 46]))
        XCTAssertEqual(PersonalBestCalculator.bestEffort(for: 50, in: workout), 44)
        XCTAssertEqual(PersonalBestCalculator.bestEffort(for: 100, in: workout), 89)
        XCTAssertEqual(PersonalBestCalculator.bestEffort(for: 150, in: workout), 135)
        XCTAssertNil(PersonalBestCalculator.bestEffort(for: 200, in: workout))
    }

    func testNoSplitsOnlyExactDistance() {
        let workout = snap(distance: 200, duration: 180)
        XCTAssertEqual(PersonalBestCalculator.bestEffort(for: 200, in: workout), 180)
        XCTAssertNil(PersonalBestCalculator.bestEffort(for: 100, in: workout))
        XCTAssertNil(PersonalBestCalculator.bestEffort(for: 50, in: workout))
    }

    func test100mNativeSplitsHaveNo50mBest() {
        // 原生 100 米分段凑不出 50 米窗口，不能把 100 米用时当成 50 米成绩
        let workout = snap(distance: 400, splits: [61, 60, 62, 63].map { SwimSplit(distanceMeters: 100, seconds: $0) })
        XCTAssertNil(PersonalBestCalculator.bestEffort(for: 50, in: workout))
        XCTAssertEqual(PersonalBestCalculator.bestEffort(for: 100, in: workout), 60)
        XCTAssertEqual(PersonalBestCalculator.bestEffort(for: 200, in: workout), 121)
        XCTAssertEqual(PersonalBestCalculator.bestEffort(for: 400, in: workout), 246)
    }

    func testPersonalBestsAcrossWorkouts() {
        // a：200 米分段 4×25 秒；b：200 米无分段 90 秒
        let a = snap(distance: 200, splits: splits([25, 25, 25, 25]))
        let b = snap(distance: 200, duration: 90)
        let bests = PersonalBestCalculator.personalBests(from: [a, b])
        let byDistance = Dictionary(uniqueKeysWithValues: bests.map { ($0.distanceMeters, $0) })

        XCTAssertEqual(byDistance[50]?.timeSeconds, 25)
        XCTAssertEqual(byDistance[100]?.timeSeconds, 50)
        XCTAssertEqual(byDistance[200]?.timeSeconds, 90)
        XCTAssertEqual(byDistance[200]?.workoutID, b.id)
        XCTAssertNil(byDistance[400])
    }

    func testTieKeepsFirstEncountered() {
        let first = snap(distance: 50, splits: splits([30]))
        let second = snap(distance: 50, splits: splits([30]))
        let bests = PersonalBestCalculator.personalBests(from: [first, second])
        XCTAssertEqual(bests.first?.workoutID, first.id)
    }

    func testProgressionIgnoresUnorderedInputAndNonImprovements() {
        let w1 = snap(date(1), distance: 50, splits: splits([70]))
        let w2 = snap(date(2), distance: 50, splits: splits([68]))
        let w3 = snap(date(3), distance: 50, splits: splits([69]))
        let w4 = snap(date(4), distance: 50, splits: splits([66]))
        let progression = PersonalBestCalculator.progression(for: 50, in: [w3, w1, w4, w2])

        XCTAssertEqual(progression.map(\.timeSeconds), [70, 68, 66])
        XCTAssertEqual(progression.map(\.workoutID), [w1.id, w2.id, w4.id])
    }

    func testAttemptsIncludeNonImprovementsSortedByDate() {
        let w1 = snap(date(1), distance: 50, splits: splits([70]))
        let w2 = snap(date(2), distance: 50, splits: splits([68]))
        let w3 = snap(date(3), distance: 50, splits: splits([69]))  // 未刷新纪录也计入
        let openWater = WorkoutSnapshot(
            id: UUID(),
            date: date(4),
            distanceMeters: 50,
            durationSeconds: 30,
            splits: [],
            isOpenWater: true
        )
        let attempts = PersonalBestCalculator.attempts(for: 50, in: [w3, w1, w2, openWater])
        XCTAssertEqual(attempts.map(\.workoutID), [w1.id, w2.id, w3.id])
        XCTAssertEqual(attempts.map(\.timeSeconds), [70, 68, 69])
        XCTAssertTrue(PersonalBestCalculator.attempts(for: 400, in: [w1, w2]).isEmpty)
    }

    func testOpenWaterIgnored() {
        // 公开水域即使成绩更快也不计入泳池最速
        let pool = snap(distance: 50, splits: splits([40]))
        let openWater = WorkoutSnapshot(
            id: UUID(),
            date: Date(),
            distanceMeters: 1500,
            durationSeconds: 600,
            splits: splits([20, 20]),
            isOpenWater: true
        )
        let bests = PersonalBestCalculator.personalBests(from: [pool, openWater])
        XCTAssertEqual(bests.first { $0.distanceMeters == 50 }?.timeSeconds, 40)
        XCTAssertNil(bests.first { $0.distanceMeters == 1500 })
        XCTAssertNil(bests.first { $0.distanceMeters == 100 })
        XCTAssertTrue(PersonalBestCalculator.progression(for: 50, in: [openWater]).isEmpty)
    }
}
