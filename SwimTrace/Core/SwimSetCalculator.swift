import Foundation

/// 自动组合里的一组：两次长休息之间连续游的部分
struct SwimSet: Identifiable, Hashable {
    /// 从 1 开始的组号
    var index: Int
    var distanceMeters: Int
    var seconds: Double
    /// 组后休息（下一组开始前，或收尾休息）；不足阈值时为 nil
    var restAfterSeconds: Double?
    /// 组内的原始分段
    var splits: [SwimSplit]

    var id: Int { index }
}

/// 自动组合：池边休息达到阈值就切组（对齐 Apple 健身 Auto Sets 的口径）
enum SwimSetCalculator {
    static func sets(from splits: [SwimSplit], durationSeconds: Double) -> [SwimSet] {
        guard !splits.isEmpty else { return [] }
        var groups: [[SwimSplit]] = []
        for (offset, split) in splits.enumerated() {
            let rested = offset > 0 && (split.restSecondsBefore ?? 0) >= SplitGranularity.restThresholdSeconds
            if rested || groups.isEmpty {
                groups.append([])
            }
            groups[groups.count - 1].append(split)
        }

        let swim = splits.reduce(0) { $0 + $1.seconds }
        let rests = splits.reduce(0) { $0 + ($1.restSecondsBefore ?? 0) }
        let tailRest = durationSeconds - swim - rests
        return groups.enumerated().map { offset, group in
            let restAfter: Double?
            if offset + 1 < groups.count {
                restAfter = groups[offset + 1].first?.restSecondsBefore
            } else {
                restAfter = tailRest >= SplitGranularity.restThresholdSeconds ? tailRest : nil
            }
            return SwimSet(
                index: offset + 1,
                distanceMeters: group.reduce(0) { $0 + $1.distanceMeters },
                seconds: group.reduce(0) { $0 + $1.seconds },
                restAfterSeconds: restAfter,
                splits: group
            )
        }
    }
}
