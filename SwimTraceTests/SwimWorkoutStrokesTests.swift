import XCTest
@testable import SwimTrace

final class SwimWorkoutStrokesTests: XCTestCase {
    private func workout(stroke: SwimStroke = .freestyle, strokes: [SwimStroke] = []) -> SwimWorkout {
        SwimWorkout(distanceMeters: 1000, durationSeconds: 1200, stroke: stroke, strokes: strokes)
    }

    func testLegacySingleStrokeFallsBackToStrokeRaw() {
        let single = workout(stroke: .breaststroke)
        XCTAssertEqual(single.strokes, [.breaststroke])
        XCTAssertEqual(single.strokeSummary, "蛙泳")

        let unknown = workout(stroke: .unknown)
        XCTAssertTrue(unknown.strokes.isEmpty)
        XCTAssertEqual(unknown.strokeSummary, "未知")
    }

    func testStrokesNormalizeToPickerOrderAndDropDuplicates() {
        let multi = workout(stroke: .medley, strokes: [.medley, .freestyle, .kickboard, .freestyle])
        XCTAssertEqual(multi.strokes, [.freestyle, .kickboard, .medley])
        XCTAssertEqual(multi.strokeSummary, "自由泳等 3 种")
        // 主泳姿取规范化后的第一个
        XCTAssertEqual(multi.stroke, .freestyle)
    }

    func testSettingStrokesKeepsPrimaryStrokeInSync() {
        let w = workout(stroke: .freestyle)
        w.strokes = [.backstroke, .butterfly]
        XCTAssertEqual(w.strokes, [.backstroke, .butterfly])
        XCTAssertEqual(w.stroke, .backstroke)
        XCTAssertEqual(w.strokeSummary, "仰泳等 2 种")

        // 收窄回单泳姿后摘要回到单个名称
        w.strokes = [.butterfly]
        XCTAssertEqual(w.stroke, .butterfly)
        XCTAssertEqual(w.strokeSummary, "蝶泳")
    }

    func testSnapshotCarriesAllStrokes() {
        let multi = workout(stroke: .freestyle, strokes: [.freestyle, .breaststroke])
        XCTAssertEqual(multi.snapshot.strokes, [.freestyle, .breaststroke])
        XCTAssertEqual(multi.snapshot.allStrokes, [.freestyle, .breaststroke])

        // 没有多泳姿列表的旧快照退回单泳姿
        let legacy = WorkoutSnapshot(id: UUID(), date: Date(), distanceMeters: 1000, durationSeconds: 1200, splits: [], stroke: .breaststroke)
        XCTAssertEqual(legacy.allStrokes, [.breaststroke])
        let unknown = WorkoutSnapshot(id: UUID(), date: Date(), distanceMeters: 1000, durationSeconds: 1200, splits: [])
        XCTAssertTrue(unknown.allStrokes.isEmpty)
    }

    func testStrokeMetersOnlyKeptForSelectedMultiStrokes() {
        let multi = SwimWorkout(
            distanceMeters: 900,
            durationSeconds: 1200,
            stroke: .freestyle,
            strokes: [.freestyle, .breaststroke],
            strokeMeters: [.freestyle: 600, .breaststroke: 300, .butterfly: 100]
        )
        XCTAssertEqual(multi.strokeMeters, [.freestyle: 600, .breaststroke: 300])

        // 收窄回单泳姿后不再保留分泳姿米数
        multi.strokes = [.freestyle]
        XCTAssertTrue(multi.strokeMeters.isEmpty)

        // 单泳姿传了各泳姿米数也不存：单泳姿的米数就是总距离
        let single = SwimWorkout(
            distanceMeters: 900,
            durationSeconds: 1200,
            stroke: .freestyle,
            strokes: [.freestyle],
            strokeMeters: [.freestyle: 900]
        )
        XCTAssertTrue(single.strokeMeters.isEmpty)
    }

    func testSettingStrokeMetersDropsUnselectedStrokes() {
        let multi = workout(stroke: .freestyle, strokes: [.freestyle, .backstroke])
        multi.strokeMeters = [.freestyle: 400, .backstroke: 400, .medley: 200]
        XCTAssertEqual(multi.strokeMeters, [.freestyle: 400, .backstroke: 400])
    }
}
