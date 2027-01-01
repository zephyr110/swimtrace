import XCTest
@testable import SwimTrace

final class PostWorkoutHeartRateTests: XCTestCase {
    private func makeWorkout(samples: [HeartRateSample]) -> SwimWorkout {
        SwimWorkout(
            date: Date(timeIntervalSince1970: 1_000),
            distanceMeters: 1_500,
            durationSeconds: 600,
            heartRateSamples: [HeartRateSample(elapsedSeconds: 0, bpm: 140)],
            postWorkoutHeartRateSamples: samples
        )
    }

    func testWindowStartsAtWorkoutEnd() {
        let post = PostWorkoutHeartRate(workout: makeWorkout(samples: [
            HeartRateSample(elapsedSeconds: 0, bpm: 141),
            HeartRateSample(elapsedSeconds: 60, bpm: 135)
        ]))
        XCTAssertEqual(post?.start, Date(timeIntervalSince1970: 1_600))
        XCTAssertEqual(post?.end, Date(timeIntervalSince1970: 1_780))
        XCTAssertEqual(post?.points.map(\.date), [
            Date(timeIntervalSince1970: 1_600),
            Date(timeIntervalSince1970: 1_660)
        ])
        XCTAssertEqual(post?.points.map(\.bpm), [141, 135])
    }

    func testSamplesOutsideWindowAreDroppedAndSorted() {
        let post = PostWorkoutHeartRate(workout: makeWorkout(samples: [
            HeartRateSample(elapsedSeconds: 180, bpm: 90),  // 窗口右开，排除
            HeartRateSample(elapsedSeconds: 30, bpm: 130),
            HeartRateSample(elapsedSeconds: -5, bpm: 150),  // 训练还没结束，排除
            HeartRateSample(elapsedSeconds: 0, bpm: 141)
        ]))
        XCTAssertEqual(post?.points.map(\.seconds), [0, 30])
        XCTAssertEqual(post?.points.map(\.bpm), [141, 130])
    }

    func testNoSamplesReturnsNil() {
        XCTAssertNil(PostWorkoutHeartRate(workout: makeWorkout(samples: [])))
    }

    func testRecoveryPicksNearestSampleWithinTolerance() {
        let post = PostWorkoutHeartRate(workout: makeWorkout(samples: [
            HeartRateSample(elapsedSeconds: 5, bpm: 141),
            HeartRateSample(elapsedSeconds: 50, bpm: 135),
            HeartRateSample(elapsedSeconds: 175, bpm: 115)
        ]))!
        XCTAssertEqual(post.recovery(at: 0), 141)
        XCTAssertEqual(post.recovery(at: 60), 135)
        XCTAssertNil(post.recovery(at: 120))  // 最近的样本差 55 秒，超过 30 秒容忍
    }

    func testRecoveryToleranceIsInclusive() {
        let post = PostWorkoutHeartRate(workout: makeWorkout(samples: [
            HeartRateSample(elapsedSeconds: 90, bpm: 128)
        ]))!
        XCTAssertEqual(post.recovery(at: 60), 128)
        XCTAssertNil(post.recovery(at: 59))
    }
}
