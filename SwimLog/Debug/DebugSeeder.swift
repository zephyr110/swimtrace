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
            case .medley, .unknown: 136
            }
        }

        func makeWorkout(
            daysAgo: Int,
            distance: Int,
            stroke: SwimStroke,
            poolLength: Int,
            id: UUID? = nil,
            withSplits: Bool = true,
            notes: String = ""
        ) -> SwimWorkout {
            var splits: [SwimSplit] = []
            let basePace = max(35, 59 - Double(70 - daysAgo) * 0.13 + rng.double(-0.8...0.8))
            if withSplits {
                let count = distance / 50
                splits = (0..<count).map { _ in
                    let seconds = ((max(20, basePace + rng.double(-0.6...0.6))) * 10).rounded() / 10
                    return SwimSplit(distanceMeters: 50, seconds: seconds)
                }
            }
            let duration = withSplits
                ? splits.reduce(0) { $0 + $1.seconds }
                : Double(distance) / 50.0 * basePace
            let strokeCount = Int(
                (Double(distance) / Double(poolLength) * strokesPerLength(stroke, poolLength: poolLength) + rng.double(-4...4)).rounded()
            )
            return SwimWorkout(
                id: id ?? UUID(),
                date: date(daysAgo: daysAgo, hour: rng.int(7...19)),
                distanceMeters: distance,
                durationSeconds: duration,
                poolLengthMeters: poolLength,
                stroke: stroke,
                splits: splits,
                strokeCount: strokeCount,
                averageHeartRate: baseHeartRate(stroke) + rng.int(-5...5),
                activeEnergyKcal: Int((duration / 60 * rng.double(8.5...11.5)).rounded()),
                waterTemperatureCelsius: poolLength == 25 ? 27.0 : 26.5,
                notes: notes
            )
        }

        // 里程碑训练：覆盖个人最速全部距离（由近到远逐渐变慢，保证刷新时间线单调）
        let milestones = PersonalBestCalculator.distances
        for (i, distance) in milestones.enumerated() {
            let daysAgo = 66 - i * 6
            let id = UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", i + 1))
            let stroke = strokeCycle[i % strokeCycle.count]
            let pool = stroke == .breaststroke ? 25 : 50
            let workout = makeWorkout(daysAgo: daysAgo, distance: distance, stroke: stroke, poolLength: pool, id: id)
            context.insert(workout)
        }

        // 常规训练
        let regularDistances = [1500, 1000, 2000, 800, 1500, 500, 2000, 1000, 1500, 3000, 800, 1500, 1000, 2000, 1500, 600, 1200, 1800]
        for (i, distance) in regularDistances.enumerated() {
            let daysAgo = 69 - i * 3
            let stroke = strokeCycle[(i + 2) % strokeCycle.count]
            let pool = stroke == .breaststroke ? 25 : 50
            context.insert(makeWorkout(daysAgo: daysAgo, distance: distance, stroke: stroke, poolLength: pool))
        }

        // 本周两条：凑成 3,500 / 5,000
        context.insert(makeWorkout(daysAgo: 1, distance: 1500, stroke: .freestyle, poolLength: 50))
        context.insert(makeWorkout(daysAgo: 0, distance: 2000, stroke: .freestyle, poolLength: 50))

        // 一条无分段的旧训练
        context.insert(makeWorkout(daysAgo: 3, distance: 600, stroke: .freestyle, poolLength: 50, withSplits: false, notes: "未分段，按总用时记录"))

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
                strokeCount: Int((Double(lakeDistance) / 25 * 17 * 0.95).rounded()),
                averageHeartRate: 142,
                activeEnergyKcal: Int((lakeDuration / 60 * 10.5).rounded()),
                waterTemperatureCelsius: 12.0,
                airTemperatureCelsius: 7.0,
                notes: "西湖公开水域 · GPS 轨迹"
            )
        )
    }
}
#endif
