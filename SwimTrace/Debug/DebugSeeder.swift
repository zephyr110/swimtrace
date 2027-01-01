#if DEBUG
import Foundation
import SwiftData

/// 确定性伪随机（LCG），保证每次种子数据一致
struct SeededRandom {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> Double {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return Double(state >> 11) / Double(1 << 53)
    }

    mutating func int(_ range: ClosedRange<Int>) -> Int {
        let value = next()
        return range.lowerBound + Int(value * Double(range.count))
    }

    mutating func double(_ range: ClosedRange<Double>) -> Double {
        range.lowerBound + next() * (range.upperBound - range.lowerBound)
    }
}

enum DebugSeeder {
    static func runIfNeeded(container: ModelContainer) {
        let args = ProcessInfo.processInfo.arguments
        let wantsSeed = args.contains("-seedDemoData")
        let wantsErase = args.contains("-eraseAllData")
        guard wantsSeed || wantsErase else { return }

        let context = ModelContext(container)
        if wantsErase || wantsSeed {
            try? context.delete(model: SwimWorkout.self)
            try? context.delete(model: SwimGoals.self)
        }
        if wantsSeed {
            seedDemo(into: context)
        }
        try? context.save()
    }

    private static func seedDemo(into context: ModelContext) {
        context.insert(SwimGoals(weeklyMeters: 5000, monthlyMeters: 20000, yearlyMeters: 120000))

        var rng = SeededRandom(seed: 20261229)
        let strokeCycle: [SwimStroke] = [.freestyle, .freestyle, .breaststroke, .freestyle, .medley, .freestyle, .breaststroke]
        let calendar = Calendar.current
        let now = Date()
        let startOfToday = calendar.startOfDay(for: now)

        func date(daysAgo: Int, hour: Int) -> Date {
            let day = calendar.date(byAdding: .day, value: -daysAgo, to: startOfToday) ?? startOfToday
            return calendar.date(byAdding: .hour, value: hour, to: day) ?? day
        }

        func strokesPerLength(_ stroke: SwimStroke, poolLength: Int) -> Double {
            let per25: Double
            switch stroke {
            case .freestyle: per25 = 17
            case .breaststroke: per25 = 11
            case .backstroke: per25 = 16
            case .butterfly: per25 = 13
            case .kickboard: per25 = 12
            case .medley, .unknown: per25 = 15
            }
            // 长池转身少，折算到每 25 米略降
            return per25 * Double(poolLength) / 25.0 * (poolLength > 25 ? 0.92 : 1.0)
        }

        func baseHeartRate(_ stroke: SwimStroke) -> Int {
            switch stroke {
            case .freestyle: 138
            case .breaststroke: 128
            case .backstroke: 132
            case .butterfly: 146
            case .kickboard: 130
            case .medley, .unknown: 136
            }
        }

        /// 合成心率曲线：每 20 秒一点，开场 1/8 从均值七成爬升，之后在均值附近抖动；
        /// 整体平移让均值等于记录的 averageHeartRate，跟指标网格对得上
        func heartRateSeries(average: Int, duration: Double) -> [HeartRateSample] {
            guard duration > 0 else { return [] }
            var samples: [HeartRateSample] = []
            var drift = 0.0
            var t = 0.0
            while t < duration {
                let ramp = min(1.0, t / (duration * 0.125))
                drift = drift * 0.7 + rng.double(-3...3)
                let raw = Double(average) * (0.72 + 0.28 * ramp) + drift
                samples.append(HeartRateSample(elapsedSeconds: t, bpm: max(40, Int(raw.rounded()))))
                t += 20
            }
            let mean = Double(samples.reduce(0) { $0 + $1.bpm }) / Double(samples.count)
            let shift = Int((Double(average) - mean).rounded())
            return samples.map { HeartRateSample(elapsedSeconds: $0.elapsedSeconds, bpm: $0.bpm + shift) }
        }

        // 天气单独用一个随机流，不打乱配速、心率一直用的那条随机序列
        var weatherRng = SeededRandom(seed: 20261231)
        // 训练后回落同理单独一条，避免改动既有种子的配速与心率
        var recoveryRng = SeededRandom(seed: 20270101)

        /// 合成训练后心率回落：3 分钟窗口内每 12 秒一点，从结束时心率按指数衰减向六成多回落
        func postWorkoutSeries(endingAt endBpm: Int) -> [HeartRateSample] {
            let rest = Double(endBpm) * 0.62
            var samples: [HeartRateSample] = []
            var t = 0.0
            while t < PostWorkoutHeartRate.window {
                let decay = (Double(endBpm) - rest) * exp(-t / 150) + rest
                let bpm = decay + recoveryRng.double(-2.5...2.5)
                samples.append(HeartRateSample(elapsedSeconds: t, bpm: max(40, Int(bpm.rounded()))))
                t += 12
            }
            return samples
        }

        func makeWorkout(
            daysAgo: Int,
            distance: Int,
            stroke: SwimStroke,
            strokes: [SwimStroke] = [],
            strokeMeters: [SwimStroke: Int] = [:],
            poolLength: Int,
            id: UUID? = nil,
            venue: PoolVenue? = nil,
            withSplits: Bool = true,
            splitLength: Int? = nil,
            notes: String = ""
        ) -> SwimWorkout {
            var splits: [SwimSplit] = []
            var restTotal = 0.0
            let basePace = max(35, 59 - Double(70 - daysAgo) * 0.13 + rng.double(-0.8...0.8))
            if withSplits {
                let unit = splitLength ?? (poolLength == 25 ? 25 : 50)
                let count = distance / unit
                // 每组取 1–4 个 100 米块，休息落在 100 米边界上，任意粒度聚合都不出碎片
                let candidates = [1, 2, 3, 4].filter { $0 * 100 <= distance / 2 }
                let blocksPerSet = candidates.isEmpty ? nil : candidates[rng.int(0...(candidates.count - 1))]
                let setSplits = (blocksPerSet ?? 0) * (100 / unit)
                var restAfterIndex: [Int: Double] = [:]
                if setSplits > 0 {
                    for index in stride(from: setSplits, to: count, by: setSplits) {
                        restAfterIndex[index] = Double(rng.int(15...40))
                    }
                }
                splits = (0..<count).map { index in
                    let per50 = max(20, basePace + rng.double(-0.6...0.6))
                    let seconds = ((per50 * Double(unit) / 50) * 10).rounded() / 10
                    return SwimSplit(distanceMeters: unit, seconds: seconds, restSecondsBefore: restAfterIndex[index])
                }
                restTotal = restAfterIndex.values.reduce(0, +)
                if restTotal > 0 { restTotal += Double(rng.int(15...45)) }
            }
            let duration = withSplits
                ? splits.reduce(0) { $0 + $1.seconds } + restTotal
                : Double(distance) / 50.0 * basePace
            let strokeCount = Int(
                (Double(distance) / Double(poolLength) * strokesPerLength(stroke, poolLength: poolLength) + rng.double(-4...4)).rounded()
            )
            let startDate = date(daysAgo: daysAgo, hour: rng.int(7...19))
            let heartRate = baseHeartRate(stroke) + rng.int(-5...5)
            let kcal = Int((duration / 60 * rng.double(8.5...11.5)).rounded())
            let heartRatePoints = heartRateSeries(average: heartRate, duration: duration)
            return SwimWorkout(
                id: id ?? UUID(),
                date: startDate,
                distanceMeters: distance,
                durationSeconds: duration,
                poolLengthMeters: poolLength,
                stroke: stroke,
                strokes: strokes,
                strokeMeters: strokeMeters,
                splits: splits,
                poolVenue: venue,
                heartRateSamples: heartRatePoints,
                postWorkoutHeartRateSamples: postWorkoutSeries(endingAt: heartRatePoints.last?.bpm ?? heartRate),
                strokeCount: strokeCount,
                averageHeartRate: heartRate,
                activeEnergyKcal: kcal,
                waterTemperatureCelsius: poolLength == 25 ? 27.0 : 26.5,
                airTemperatureCelsius: (weatherRng.double(6...24) * 10).rounded() / 10,
                humidityPercent: weatherRng.int(45...88),
                airQualityIndex: weatherRng.int(28...118),
                notes: notes
            )
        }

        // 杭州的三家游泳馆，轮流挂到泳池训练上
        let venues = [
            PoolVenue(name: "杭州游泳馆", address: "杭州市拱墅区体育场路 169 号", latitude: 30.2742, longitude: 120.1675),
            PoolVenue(name: "包玉刚游泳馆", address: "杭州市西湖区曙光路 154 号", latitude: 30.2605, longitude: 120.1408),
            PoolVenue(name: "黄龙体育中心游泳馆", address: "杭州市西湖区黄龙路 1 号", latitude: 30.2709, longitude: 120.1364)
        ]

        // 里程碑训练：覆盖个人最速全部距离（由近到远逐渐变慢，保证刷新时间线单调）
        let milestones = PersonalBestCalculator.distances
        for (i, distance) in milestones.enumerated() {
            let daysAgo = 66 - i * 6
            let id = UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", i + 1))
            let stroke = strokeCycle[i % strokeCycle.count]
            let pool = stroke == .breaststroke ? 25 : 50
            // 最后一条（3800 米）演示多泳姿：六种泳姿全选，各自米数
            let strokes: [SwimStroke] = i == milestones.count - 1 ? SwimStroke.pickerCases : []
            let strokeMeters: [SwimStroke: Int] = i == milestones.count - 1
                ? [.freestyle: 1200, .breaststroke: 600, .backstroke: 600, .butterfly: 400, .kickboard: 400, .medley: 600]
                : [:]
            let workout = makeWorkout(
                daysAgo: daysAgo,
                distance: distance,
                stroke: stroke,
                strokes: strokes,
                strokeMeters: strokeMeters,
                poolLength: pool,
                id: id,
                venue: venues[i % venues.count]
            )
            context.insert(workout)
        }

        // 常规训练
        let regularDistances = [1500, 1000, 2000, 800, 1500, 500, 2000, 1000, 1500, 3000, 800, 1500, 1000, 2000, 1500, 600, 1200, 1800]
        for (i, distance) in regularDistances.enumerated() {
            let daysAgo = 69 - i * 3
            let stroke = strokeCycle[(i + 2) % strokeCycle.count]
            let pool = stroke == .breaststroke ? 25 : 50
            context.insert(
                makeWorkout(daysAgo: daysAgo, distance: distance, stroke: stroke, poolLength: pool, venue: venues[(i + 1) % venues.count])
            )
        }

        // 本周两条：凑成 3,500 / 5,000；一条 50 米粒度，一条 100 米原生粒度
        context.insert(
            makeWorkout(
                daysAgo: 1,
                distance: 1500,
                stroke: .freestyle,
                poolLength: 50,
                id: UUID(uuidString: "00000000-0000-0000-0000-000000000096"),
                venue: venues[0]
            )
        )
        context.insert(
            makeWorkout(
                daysAgo: 0,
                distance: 2000,
                stroke: .freestyle,
                poolLength: 50,
                id: UUID(uuidString: "00000000-0000-0000-0000-000000000097"),
                venue: venues[0],
                splitLength: 100
            )
        )

        // 一条无分段的旧训练
        context.insert(
            makeWorkout(
                daysAgo: 3,
                distance: 600,
                stroke: .freestyle,
                poolLength: 50,
                venue: venues[1],
                withSplits: false,
                notes: "未分段，按总用时记录"
            )
        )

        // 一条六种泳姿全选的训练：演示多泳姿胶囊换行与分泳姿米数
        context.insert(
            makeWorkout(
                daysAgo: 2,
                distance: 900,
                stroke: .freestyle,
                strokes: SwimStroke.pickerCases,
                strokeMeters: [.freestyle: 300, .breaststroke: 150, .backstroke: 150, .butterfly: 100, .kickboard: 100, .medley: 100],
                poolLength: 50,
                id: UUID(uuidString: "00000000-0000-0000-0000-000000000098"),
                venue: venues[2]
            )
        )

        // 公开水域：西湖环湖合成轨迹（约 2.2 公里，无分段）
        let lakeCenterLat = 30.2460
        let lakeCenterLon = 120.1440
        let routeCount = 72
        let lakeRoute: [SwimRoutePoint] = (0...routeCount).map { i in
            let angle = Double(i) / Double(routeCount) * 2 * .pi
            return SwimRoutePoint(
                latitude: lakeCenterLat + sin(angle) * 0.00315,  // 约 350 米半径
                longitude: lakeCenterLon + cos(angle) * 0.00364  // 30°N 处经度收缩的补偿
            )
        }
        let lakeDistance = RouteCalculator.distanceMeters(of: lakeRoute)
        let lakeDuration = (Double(lakeDistance) / 100 * 115).rounded()  // 约 1:55/100米
        let lakeRouteTimed = lakeRoute.enumerated().map { index, point in
            SwimRoutePoint(
                latitude: point.latitude,
                longitude: point.longitude,
                elapsedSeconds: lakeDuration * Double(index) / Double(routeCount)
            )
        }
        let lakeHeartRate = heartRateSeries(average: 142, duration: lakeDuration)
        context.insert(
            SwimWorkout(
                id: UUID(uuidString: "00000000-0000-0000-0000-000000000099") ?? UUID(),
                date: date(daysAgo: 5, hour: 8),
                distanceMeters: lakeDistance,
                durationSeconds: lakeDuration,
                poolLengthMeters: 0,
                stroke: .freestyle,
                splits: [],
                isOpenWater: true,
                route: lakeRouteTimed,
                heartRateSamples: lakeHeartRate,
                postWorkoutHeartRateSamples: postWorkoutSeries(endingAt: lakeHeartRate.last?.bpm ?? 142),
                strokeCount: Int((Double(lakeDistance) / 25 * 17 * 0.95).rounded()),
                averageHeartRate: 142,
                activeEnergyKcal: Int((lakeDuration / 60 * 10.5).rounded()),
                waterTemperatureCelsius: 12.0,
                airTemperatureCelsius: 7.0,
                humidityPercent: 58,
                airQualityIndex: 72,
                notes: "西湖公开水域 · GPS 轨迹"
            )
        )
    }
}
#endif
