import Foundation

/// 某个距离的个人最速
struct PersonalBest: Identifiable, Hashable {
    var distanceMeters: Int
    var timeSeconds: Double
    var date: Date
    var workoutID: UUID

    var id: Int { distanceMeters }

    /// 折算每 100 米配速
    var pacePer100: Double { timeSeconds / Double(distanceMeters) * 100 }
}

/// 一次纪录刷新
struct PBImprovement: Identifiable, Hashable {
    var date: Date
    var timeSeconds: Double
    var workoutID: UUID

    var id: UUID { workoutID }
}

/// 某距离的一次成绩（不论是否刷新纪录），散点图用
struct PBAttempt: Identifiable, Hashable {
    var date: Date
    var timeSeconds: Double
    var workoutID: UUID

    var id: UUID { workoutID }
}

/// 个人最速：从每次训练的 50 米分段里滚动窗口取「连续覆盖 D 米的最快窗口」。
enum PersonalBestCalculator {
    /// 对齐奥运会 / 铁三常见项目里程
    static let distances: [Int] = [50, 100, 200, 400, 800, 1000, 1500, 2000, 3000, 3800]

    /// 单次训练在某个距离上的最好成绩（best effort）。
    /// - 有分段：滚动窗口找「累计距离 ≥ 目标距离」的最快连续窗口
    /// - 无分段：仅当总距离恰好等于目标距离时计入（取总用时）
    static func bestEffort(for distance: Int, in workout: WorkoutSnapshot) -> Double? {
        // 公开水域受水流、波浪影响且无分段，不参与泳池最速
        guard distance > 0, !workout.isOpenWater else { return nil }
        if !workout.splits.isEmpty {
            return bestWindow(in: workout.splits, covering: distance)
        }
        if workout.distanceMeters == distance, workout.durationSeconds > 0 {
            return workout.durationSeconds
        }
        return nil
    }

    private static func bestWindow(in splits: [SwimSplit], covering distance: Int) -> Double? {
        var best: Double?
        var lower = 0
        var windowDistance = 0
        var windowSeconds = 0.0
        for upper in splits.indices {
            windowDistance += splits[upper].distanceMeters
            windowSeconds += splits[upper].seconds
            while lower < upper, windowDistance - splits[lower].distanceMeters >= distance {
                windowDistance -= splits[lower].distanceMeters
                windowSeconds -= splits[lower].seconds
                lower += 1
            }
            if windowDistance >= distance {
                if let b = best {
                    best = min(b, windowSeconds)
                } else {
                    best = windowSeconds
                }
            }
        }
        return best
    }

    /// 每个距离的最快一次（同成绩保留先遇到的）
    static func personalBests(from workouts: [WorkoutSnapshot]) -> [PersonalBest] {
        var bests: [Int: PersonalBest] = [:]
        for w in workouts {
            for d in distances {
                guard let t = bestEffort(for: d, in: w) else { continue }
                if let existing = bests[d], existing.timeSeconds <= t { continue }
                bests[d] = PersonalBest(distanceMeters: d, timeSeconds: t, date: w.date, workoutID: w.id)
            }
        }
        return distances.compactMap { bests[$0] }
    }

    /// 某距离的全部有效成绩（按时间升序），含未刷新纪录的尝试
    static func attempts(for distance: Int, in workouts: [WorkoutSnapshot]) -> [PBAttempt] {
        workouts
            .compactMap { w in
                bestEffort(for: distance, in: w).map {
                    PBAttempt(date: w.date, timeSeconds: $0, workoutID: w.id)
                }
            }
            .sorted { $0.date < $1.date }
    }

    /// 某距离的纪录刷新时间线（按时间升序，只保留刷新到更快成绩的节点）
    static func progression(for distance: Int, in workouts: [WorkoutSnapshot]) -> [PBImprovement] {
        let sorted = workouts.sorted { $0.date < $1.date }
        var result: [PBImprovement] = []
        var runningBest = Double.greatestFiniteMagnitude
        for w in sorted {
            guard let t = bestEffort(for: distance, in: w) else { continue }
            if t < runningBest {
                runningBest = t
                result.append(PBImprovement(date: w.date, timeSeconds: t, workoutID: w.id))
            }
        }
        return result
    }
}
