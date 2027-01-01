import XCTest
@testable import SwimTrace

final class HealthWorkoutMapperTests: XCTestCase {
    func testStrokeMapping() {
        XCTAssertEqual(HealthWorkoutMapper.stroke(fromHealthRaw: nil), .unknown)
        XCTAssertEqual(HealthWorkoutMapper.stroke(fromHealthRaw: 0), .unknown)
        XCTAssertEqual(HealthWorkoutMapper.stroke(fromHealthRaw: 1), .medley)
        XCTAssertEqual(HealthWorkoutMapper.stroke(fromHealthRaw: 2), .freestyle)
        XCTAssertEqual(HealthWorkoutMapper.stroke(fromHealthRaw: 3), .backstroke)
        XCTAssertEqual(HealthWorkoutMapper.stroke(fromHealthRaw: 4), .breaststroke)
        XCTAssertEqual(HealthWorkoutMapper.stroke(fromHealthRaw: 5), .butterfly)
        XCTAssertEqual(HealthWorkoutMapper.stroke(fromHealthRaw: 6), .kickboard)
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

    func testMetricsMapping() {
        let metrics = HealthWorkoutMapper.metrics(strokeSum: 1234.4, heartRateAverage: 138.6, activeEnergySum: 412.7)
        XCTAssertEqual(metrics, HealthWorkoutMetrics(strokeCount: 1234, averageHeartRate: 139, activeEnergyKcal: 413))
    }

    func testMetricsMissingOrNonPositive() {
        let empty = HealthWorkoutMapper.metrics(strokeSum: nil, heartRateAverage: nil, activeEnergySum: nil)
        XCTAssertEqual(empty, HealthWorkoutMetrics(strokeCount: nil, averageHeartRate: nil, activeEnergyKcal: nil))

        let zeros = HealthWorkoutMapper.metrics(strokeSum: 0, heartRateAverage: 0, activeEnergySum: -5)
        XCTAssertEqual(zeros, HealthWorkoutMetrics(strokeCount: nil, averageHeartRate: nil, activeEnergyKcal: nil))

        // 舍入后为 0 的也算缺失
        let tiny = HealthWorkoutMapper.metrics(strokeSum: 0.3, heartRateAverage: 0.4, activeEnergySum: 0.49)
        XCTAssertEqual(tiny, HealthWorkoutMetrics(strokeCount: nil, averageHeartRate: nil, activeEnergyKcal: nil))
    }

    func testMetricsWaterTemperature() {
        let metrics = HealthWorkoutMapper.metrics(strokeSum: nil, heartRateAverage: nil, activeEnergySum: nil, waterTemperature: 26.46)
        XCTAssertEqual(metrics.waterTemperatureCelsius, 26.5)
        // 越界视为无效
        XCTAssertNil(HealthWorkoutMapper.metrics(strokeSum: nil, heartRateAverage: nil, activeEnergySum: nil, waterTemperature: 80).waterTemperatureCelsius)
        XCTAssertNil(HealthWorkoutMapper.metrics(strokeSum: nil, heartRateAverage: nil, activeEnergySum: nil, waterTemperature: .nan).waterTemperatureCelsius)
    }

    func testAverageWaterTemperatureInWorkoutWindow() {
        let start = Date(timeIntervalSince1970: 1_000)
        let end = Date(timeIntervalSince1970: 4_600)
        let samples = [
            TemperatureSample(start: Date(timeIntervalSince1970: 900), value: 20),   // 训练前，排除
            TemperatureSample(start: Date(timeIntervalSince1970: 1_000), value: 26), // 左闭，计入
            TemperatureSample(start: Date(timeIntervalSince1970: 2_500), value: 27),
            TemperatureSample(start: Date(timeIntervalSince1970: 4_600), value: 30), // 右开，排除
            TemperatureSample(start: Date(timeIntervalSince1970: 2_000), value: 90)  // 越界值，剔除
        ]
        XCTAssertEqual(HealthWorkoutMapper.averageWaterTemperature(of: samples, from: start, to: end), 26.5)
        XCTAssertNil(HealthWorkoutMapper.averageWaterTemperature(of: [], from: start, to: end))
        XCTAssertNil(HealthWorkoutMapper.averageWaterTemperature(of: [samples[0]], from: start, to: end))
    }

    func testHeartRateSeriesFiltersAndConvertsToElapsed() {
        let start = Date(timeIntervalSince1970: 1_000)
        let end = Date(timeIntervalSince1970: 4_600)
        let samples = [
            HeartRateRawSample(start: Date(timeIntervalSince1970: 900), bpm: 150),   // 训练前，排除
            HeartRateRawSample(start: Date(timeIntervalSince1970: 1_000), bpm: 120), // 左闭，计入
            HeartRateRawSample(start: Date(timeIntervalSince1970: 2_500), bpm: 148.6),
            HeartRateRawSample(start: Date(timeIntervalSince1970: 4_600), bpm: 160), // 右开，排除
            HeartRateRawSample(start: Date(timeIntervalSince1970: 2_000), bpm: 20),  // 越界值，剔除
            HeartRateRawSample(start: Date(timeIntervalSince1970: 2_100), bpm: .nan)
        ]
        let series = HealthWorkoutMapper.heartRateSeries(of: samples, from: start, to: end)
        XCTAssertEqual(series, [
            HeartRateSample(elapsedSeconds: 0, bpm: 120),
            HeartRateSample(elapsedSeconds: 1_500, bpm: 149)
        ])
        XCTAssertTrue(HealthWorkoutMapper.heartRateSeries(of: [], from: start, to: end).isEmpty)
    }

    func testHeartRateSeriesSortsAndDownsamples() {
        let start = Date(timeIntervalSince1970: 0)
        let end = Date(timeIntervalSince1970: 1_000)
        // 600 个逆序样本 → 升序输出，按 3 个一桶取均值降到 200 点
        let reversed = (0..<600).reversed().map {
            HeartRateRawSample(start: Date(timeIntervalSince1970: Double($0)), bpm: 100 + Double($0 % 2))
        }
        let series = HealthWorkoutMapper.heartRateSeries(of: reversed, from: start, to: end)
        XCTAssertEqual(series.count, 200)
        XCTAssertEqual(series.first, HeartRateSample(elapsedSeconds: 1, bpm: 100))
        XCTAssertEqual(series.last, HeartRateSample(elapsedSeconds: 598, bpm: 100))
        XCTAssertEqual(series.map(\.elapsedSeconds), series.map(\.elapsedSeconds).sorted())

        // 不超过上限时不降采样
        let few = (0..<5).map { HeartRateRawSample(start: Date(timeIntervalSince1970: Double($0)), bpm: 130) }
        XCTAssertEqual(HealthWorkoutMapper.heartRateSeries(of: few, from: start, to: end, maxCount: 5).count, 5)
    }
}
